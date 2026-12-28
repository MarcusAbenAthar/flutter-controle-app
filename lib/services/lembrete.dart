import 'package:flutter/services.dart';

/// Lembrete diário de encerramento via canal nativo
/// (AlarmManager + notificação local, sem plugin novo — o build
/// manual auditado não ganha dependência). O alarme é inexato
/// (janela do sistema, sem permissão de alarme exato): pode
/// atrasar alguns minutos, o que basta para "fecha o dia".
class ServicoLembrete {
  static const _channel =
      MethodChannel('br.com.marcusaben.controle/lembrete');

  /// Pede a permissão de notificação (Android 13+) de forma
  /// amigável; devolve se está permitida.
  Future<bool> pedirPermissaoNotificacao() async {
    try {
      return await _channel.invokeMethod<bool>('pedirPermissao') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Agenda (ou cancela) o lembrete diário no horário dado.
  Future<void> agendar(
      {required bool ativo, required int hora, required int minuto}) async {
    try {
      await _channel.invokeMethod('agendar',
          {'ativo': ativo, 'hora': hora, 'minuto': minuto});
    } catch (_) {
      // Sem canal nativo (teste), o lembrete simplesmente não agenda.
    }
  }
}
