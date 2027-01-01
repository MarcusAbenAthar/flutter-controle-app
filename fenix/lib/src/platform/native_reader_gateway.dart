Warning: Package resolution error when reading "analysis_options.yaml" file for "lib/src/platform/native_reader_gateway.dart":
Failed to resolve package URI "package:flutter_lints/flutter.yaml" in include at "/home/runner/work/flutter-controle-app/flutter-controle-app/fenix/analysis_options.yaml".
import 'dart:convert';

import 'package:flutter/services.dart';

/// Sanitized-at-source event envelope from the Android accessibility queue.
///
/// Text lines remain in memory only for local classification. They must never
/// be written to logs, analytics, or Firestore.
class NativeReaderEvent {
  const NativeReaderEvent({
    required this.id,
    required this.occurredAtUtcMs,
    required this.packageName,
    required this.textLines,
    this.captureId,
    String? appearanceId,
    this.identityOrigin,
    this.offerType,
    this.captureOrigin,
    this.phase,
  }) : rawAppearanceId = appearanceId;

  final String id;
  final int occurredAtUtcMs;
  final String packageName;
  final List<String> textLines;
  final String? captureId;
  final String? rawAppearanceId;
  final String? identityOrigin;
  final String? offerType;
  final String? captureOrigin;
  final String? phase;

  /// A card appearance is independent from the capture operation ID.
  /// Intentional-acceptance and no-card identities are not card appearances.
  String? get appearanceId => identityOrigin == 'card' ? rawAppearanceId : null;

  factory NativeReaderEvent.fromJson(Object? value) {
    if (value is! Map) {
      throw const FormatException('Native reader event must be an object.');
    }

    final id = value['id'];
    final timestamp = value['quando'];
    final packageName = value['pacote'];
    final rawLines = value['textos'];

    if (id is! String ||
        id.trim().isEmpty ||
        id.length > 128 ||
        timestamp is! int ||
        timestamp <= 0 ||
        packageName is! String ||
        packageName.trim().isEmpty ||
        packageName.length > 255 ||
        rawLines is! List ||
        rawLines.length > 300 ||
        rawLines.any((line) => line is! String || line.length > 2000)) {
      throw const FormatException('Invalid native reader event envelope.');
    }

    String? optionalString(String key, {int maxLength = 128}) {
      final raw = value[key];
      if (raw == null) return null;
      if (raw is! String || raw.length > maxLength) {
        throw FormatException('Invalid native reader field: $key.');
      }
      return raw.isEmpty ? null : raw;
    }

    return NativeReaderEvent(
      id: id,
      occurredAtUtcMs: timestamp,
      packageName: packageName,
      textLines: List.unmodifiable(rawLines.cast<String>()),
      captureId: optionalString('captureId'),
      appearanceId: optionalString('appearanceId'),
      identityOrigin: optionalString('origemIdentidade'),
      offerType: optionalString('tipoOferta'),
      captureOrigin: optionalString('origemCaptura'),
      phase: optionalString('fase', maxLength: 32),
    );
  }
}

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
Formatted 1 file (1 changed) in 0.00 seconds.
