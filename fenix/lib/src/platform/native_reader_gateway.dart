import 'dart:convert';

import 'package:flutter/services.dart';

import 'native_reader_event.dart';

export 'native_reader_event.dart';

/// Queue boundary used by the application processor and deterministic tests.
abstract interface class NativeReaderQueuePort {
  Future<List<NativeReaderEvent>> peek();

  Future<void> confirmProcessed(Iterable<String> eventIds);
}

/// Read-only queue adapter. Queue items are acknowledged by stable native ID
/// only after the application has durably persisted their consequences.
class NativeReaderGateway implements NativeReaderQueuePort {
  const NativeReaderGateway({
    MethodChannel channel = const MethodChannel(
      'br.com.marcusaben.controle/leitura_corrida',
    ),
  }) : _channel = channel;

  final MethodChannel _channel;

  @override
  Future<List<NativeReaderEvent>> peek() async {
    final payload = await _channel.invokeMethod<String>('espiarFila');
    if (payload == null || payload.isEmpty) {
      throw const FormatException('Native reader returned no queue payload.');
    }
    final decoded = jsonDecode(payload);
    if (decoded is! List || decoded.length > 300) {
      throw const FormatException('Invalid native reader queue payload.');
    }
    return List.unmodifiable(decoded.map(NativeReaderEvent.fromJson));
  }

  @override
  Future<void> confirmProcessed(Iterable<String> eventIds) async {
    final ids = eventIds.toSet().toList(growable: false);
    if (ids.isEmpty) return;
    if (ids.any((id) => id.trim().isEmpty || id.length > 128)) {
      throw ArgumentError.value(eventIds, 'eventIds');
    }

    await _channel.invokeMethod<void>('confirmarFila', {
      'eventos': jsonEncode([
        for (final id in ids) {'id': id},
      ]),
    });
  }
}
