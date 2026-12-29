import 'package:flutter/services.dart';

import 'preferencias.dart';

/// Bolinha flutuante opcional (desligada por padrão): um botão
/// redondo por cima dos outros apps; toque abre o Controle,
/// arrastar muda de lugar. Nunca bloqueia toque fora dela.
///
/// A permissão "aparecer por cima de outros apps"
/// (SYSTEM_ALERT_WINDOW) só é pedida quando o motorista liga
/// o interruptor na Conta — nunca na abertura do app.
class ServicoBolinha {
  static const _channel =
      MethodChannel('br.com.marcusaben.controle/bolinha');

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

  /// Aplica a preferência salva: ligada + permissão = mostra;
  /// qualquer outro caso = esconde. Chamado na abertura do app
  /// e ao voltar das configurações do Android.
  Future<void> sincronizar() async {
    final ligada = await Preferencias().bolinhaFlutuante();
    if (ligada && await temPermissao()) {
      await mostrar();
    } else {
      await esconder();
    }
  }
}
