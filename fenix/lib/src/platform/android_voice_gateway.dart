import 'package:flutter/services.dart';

/// Narrow adapter for the native Android speech recognizer and text-to-speech.
class AndroidVoiceGateway {
  const AndroidVoiceGateway({
    MethodChannel channel = const MethodChannel(
      'br.com.marcusaben.controle/voz',
    ),
  }) : _channel = channel;

  final MethodChannel _channel;

  Future<bool> requestMicrophonePermission() async =>
      await _channel.invokeMethod<bool>('permissaoMicrofone') ?? false;

  Future<String?> listen() => _channel.invokeMethod<String>('ouvir');

  Future<void> stopListening() async {
    await _channel.invokeMethod<void>('pararDeOuvir');
  }

  Future<void> speak(String text) async {
    await _channel.invokeMethod<void>('falar', {'texto': text});
  }

  Future<void> stopSpeaking() async {
    await _channel.invokeMethod<void>('pararDeFalar');
  }
}
