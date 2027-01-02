import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle_fenix/src/platform/android_voice_gateway.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('test/controle-voice');
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return switch (call.method) {
            'permissaoMicrofone' => true,
            'ouvir' => 'anotar observação',
            _ => null,
          };
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('uses the native voice channel contract', () async {
    final gateway = AndroidVoiceGateway(channel: channel);

    expect(await gateway.requestMicrophonePermission(), isTrue);
    expect(await gateway.listen(), 'anotar observação');
    await gateway.speak('teste');

    expect(calls.map((call) => call.method).toList(), [
      'permissaoMicrofone',
      'ouvir',
      'falar',
    ]);
    expect(calls.last.arguments, {'texto': 'teste'});
  });
}
