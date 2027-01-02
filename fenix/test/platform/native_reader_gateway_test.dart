import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle_fenix/src/platform/native_reader_gateway.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('test/fenix-native-reader');
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return switch (call.method) {
            'espiarFila' => jsonEncode([
              {
                'id': 'event-1',
                'quando': 1798837200000,
                'pacote': 'com.ubercab.driver',
                'textos': ['R\$ 32,50', '8,2 km'],
                'captureId': 'capture-1',
                'appearanceId': 'appearance-1',
                'origemIdentidade': 'card',
                'tipoOferta': 'radar',
                'origemCaptura': 'arvore',
                'fase': 'oferta',
              },
            ]),
            _ => null,
          };
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('decodes queue without acknowledging', () async {
    final gateway = NativeReaderGateway(channel: channel);

    final events = await gateway.peek();

    expect(events, hasLength(1));
    expect(events.single.id, 'event-1');
    expect(events.single.occurredAtUtcMs, 1798837200000);
    expect(events.single.packageName, 'com.ubercab.driver');
    expect(events.single.textLines, ['R\$ 32,50', '8,2 km']);
    expect(events.single.captureId, 'capture-1');
    expect(events.single.identityOrigin, 'card');
    expect(events.single.appearanceId, 'appearance-1');
    expect(events.single.offerType, 'radar');
    expect(events.single.captureOrigin, 'arvore');
    expect(events.single.phase, 'oferta');
    expect(calls.map((call) => call.method), ['espiarFila']);
  });

  test('non-card native identities cannot become appearance identities', () {
    const event = NativeReaderEvent(
      id: 'event-intention',
      occurredAtUtcMs: 1798837200000,
      packageName: 'com.ubercab.driver',
      textLines: [],
      captureId: 'intent-1',
      appearanceId: 'appearance-intent',
      identityOrigin: 'intencao-aceite',
    );
    expect(event.appearanceId, isNull);
  });

  test('acknowledges only supplied stable event IDs', () async {
    final gateway = NativeReaderGateway(channel: channel);

    await gateway.confirmProcessed(['event-1', 'event-2', 'event-1']);

    expect(calls.single.method, 'confirmarFila');
    expect(calls.single.arguments, {
      'eventos': jsonEncode([
        {'id': 'event-1'},
        {'id': 'event-2'},
      ]),
    });
  });

  test('rejects malformed queue payload', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => 'not-json');

    final gateway = NativeReaderGateway(channel: channel);

    await expectLater(gateway.peek(), throwsFormatException);
  });

  test('does not acknowledge an empty batch', () async {
    final gateway = NativeReaderGateway(channel: channel);

    await gateway.confirmProcessed([]);

    expect(calls, isEmpty);
  });
}
