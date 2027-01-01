import 'package:flutter/services.dart';

import 'preferencias.dart';

/// Bolinha flutuante opcional (desligada por padrão): um botão
/// redondo por cima dos outros apps; toque abre o Controle,
/// arrastar muda de lugar. Nunca bloqueia toque fora dela.
///
/// A permissão "aparecer por cima de outros apps"
/// (SYSTEM_ALERT_WINDOW) só é pedida quando o motorista liga
/// o interruptor na Conta — nunca na abertura do app.
///
/// Monitoramento desligado (30/12/2026) = bolinha some e não
/// volta, mesmo com a preferência dela ligada. A preferência
/// fica guardada: religar o monitoramento traz a bolinha de
/// volta como estava, sem conceder permissão de novo.
class ServicoBolinha {
  static const _channel = MethodChannel('br.com.marcusaben.controle/bolinha');

  /// O Android já liberou aparecer por cima de outros apps?
  Future<bool> temPermissao() async {
    try {
      return await _channel.invokeMethod<bool>('permissao') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Abre a tela do Android onde o motorista libera a bolinha.
  /// Volta sem resposta: quem chama confere [temPermissao] ao
  /// retornar ao app.
  Future<void> pedirPermissao() async {
    try {
      await _channel.invokeMethod('pedirPermissao');
    } catch (_) {
      // Sem a tela do Android, a bolinha só não aparece.
    }
  }

  /// Portão único do ligado/desligado (nativo).
  Future<bool> monitoramentoLigado() async {
    try {
      return await _channel.invokeMethod<bool>('monitoramentoLigado') ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<void> mostrar() async {
    try {
      await _channel.invokeMethod('mostrar');
    } catch (_) {}
  }

  Future<void> esconder() async {
    try {
      await _channel.invokeMethod('esconder');
    } catch (_) {}
  }

  /// Aplica a preferência salva: monitoramento ligado +
  /// bolinha ligada + permissão = mostra; qualquer outro caso
  /// = esconde (preferência intacta). Chamado na abertura do
  /// app e ao voltar das configurações do Android.
  Future<void> sincronizar() async {
    final ligada = await Preferencias().bolinhaFlutuante();
    if (ligada && await monitoramentoLigado() && await temPermissao()) {
      await mostrar();
    } else {
      await esconder();
    }
  }
}
