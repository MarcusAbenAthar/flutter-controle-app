import 'package:flutter/services.dart';

/// Erro do canal de voz nativo. Códigos vindos do Android:
/// `sem_permissao`, `nao_entendi`, `indisponivel`, `cancelado`,
/// `erro_tts`. A tela trata todos caindo para digitação manual.
class VozException implements Exception {
  final String codigo;
  const VozException(this.codigo);
  @override
  String toString() => 'VozException($codigo)';
}

/// Ponte com o reconhecimento de voz e o TTS nativos do Android
/// (android.speech.SpeechRecognizer + android.speech.tts.TextToSpeech,
/// pt-BR), via platform channel próprio — equivalente aos plugins
/// speech_to_text/flutter_tts, sem dependências novas no build manual.
class VozNativa {
  static const _channel = MethodChannel('br.com.marcusaben.controle/voz');

  /// Build.VERSION.SDK_INT do aparelho (Android 15 = 35, 16 = 36).
  Future<int> sdkInt() async {
    try {
      return await _channel.invokeMethod<int>('sdkInt') ?? 0;
    } on PlatformException {
      return 0;
    } on MissingPluginException {
      return 0;
    }
  }

  /// O caminho do Gemini (AppFunctions) está de fato disponível:
  /// Android 16+ e serviço AppFunctions do app registrado no sistema.
  Future<bool> appFunctionsDisponivel() async {
    try {
      return await _channel.invokeMethod<bool>('appFunctionsDisponivel') ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Pede a permissão de microfone (só na hora do uso).
  /// Devolve true se concedida.
  Future<bool> pedirPermissaoMicrofone() async {
    try {
      return await _channel.invokeMethod<bool>('permissaoMicrofone') ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Ouve uma frase em pt-BR e devolve o texto reconhecido.
  /// Lança [VozException] se não entender, sem permissão ou cancelado.
  Future<String> ouvir() async {
    try {
      final texto = await _channel.invokeMethod<String>('ouvir');
      if (texto == null || texto.trim().isEmpty) {
        throw const VozException('nao_entendi');
      }
      return texto;
    } on PlatformException catch (e) {
      throw VozException(e.code);
    } on MissingPluginException {
      throw const VozException('indisponivel');
    }
  }

  /// Cancela a escuta em andamento (o Future de [ouvir] termina com
  /// VozException('cancelado')).
  Future<void> pararDeOuvir() async {
    try {
      await _channel.invokeMethod('pararDeOuvir');
    } on PlatformException {
      // Ignora: cancelar é sempre seguro.
    } on MissingPluginException {
      // Ignora.
    }
  }

  /// Fala o texto em pt-BR e só completa quando terminar de falar.
  /// Falha de TTS não é fatal: completa mesmo assim (a tela mostra).
  Future<void> falar(String texto) async {
    try {
      await _channel.invokeMethod('falar', {'texto': texto});
    } on PlatformException {
      // Sem voz, a tela continua mostrando a mensagem.
    } on MissingPluginException {
      // Idem.
    }
  }

  Future<void> pararDeFalar() async {
    try {
      await _channel.invokeMethod('pararDeFalar');
    } on PlatformException {
      // Ignora.
    } on MissingPluginException {
      // Ignora.
    }
  }
}
