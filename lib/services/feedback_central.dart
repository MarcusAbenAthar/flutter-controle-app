import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

/// v78 (Marcus 28/12): feedback multiusuário com caixa central
/// no Supabase. Outros motoristas (Harley e o irmão dele
/// primeiro) entram com Google — só nome e e-mail, sem foto —
/// e enviam de um toque, carimbado com conta, versão do app,
/// modelo do aparelho, Android e o relato opcional "o que
/// aconteceu". Nada sai sem o toque de quem manda; o pacote é
/// o mesmo diagnóstico mascarado de sempre, sem nome de
/// passageiro nem endereço completo. Dados e cálculo de cada
/// motorista seguem separados por conta (uid), como já eram.
///
/// Estrutura pensando em escala global, operação simples para
/// três pessoas: cada envio é uma linha na tabela `feedbacks`
/// com `grupo_chave` (assinatura do relato normalizado +
/// versão) para agrupar repetidos e contar ocorrências na
/// view `feedbacks_agrupados`. Anti-abuso só quando a escala
/// pedir — hoje a porta é só INSERT via RLS, sem leitura.
///
/// Configuração externa (só o Marcus destrava, uma vez):
/// 1. Supabase → SQL Editor → colar o SQL entregue com a v78
///    (tabela + RLS insert-only + view de agrupamento).
/// 2. Supabase → Settings → API → copiar a chave pública
///    (anon/publishable; é pública por desenho, a RLS é quem
///    protege — nunca a service_role).
/// 3. Firestore → documento `configuracao/feedback` com os
///    campos `supabaseUrl`, `supabaseAnonKey` e `tabela`
///    (feedbacks). Sem segredo no código: o app lê a config
///    da nuvem; sem ela, o envio diz que falta configurar e
///    oferece o compartilhamento antigo.
class FeedbackCentralException implements Exception {
  final String mensagem;
  const FeedbackCentralException(this.mensagem);
  @override
  String toString() => mensagem;
}

/// Assinatura estável do relato para agrupar repetidos:
/// normaliza caixa/espaço/pontuação e resume em FNV-1a.
/// Relato vazio agrupa pela versão (diagnóstico puro).
String grupoChaveFeedback(String relato, int versaoCodigo) {
  final normalizado = relato
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9à-ÿ ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final base = normalizado.isEmpty ? 'sem-relato' : normalizado;
  var hash = 0x811c9dc5;
  for (final c in '$base|v$versaoCodigo'.codeUnits) {
    hash = ((hash ^ c) * 0x01000193) & 0xffffffff;
  }
  return 'v$versaoCodigo-${hash.toRadixString(16).padLeft(8, '0')}';
}

/// Linha da caixa central. Puro e testável: nenhum campo de
/// passageiro, endereço ou foto existe aqui por construção.
Map<String, Object?> montarLinhaFeedback({
  required String contaNome,
  required String contaEmail,
  required String contaUid,
  required String versaoApp,
  required int versaoCodigo,
  required String aparelhoModelo,
  required String android,
  required String relato,
  required String pacote,
}) => {
  'conta_nome': contaNome.trim(),
  'conta_email': contaEmail.trim().toLowerCase(),
  'conta_uid': contaUid,
  'versao_app': versaoApp,
  'versao_codigo': versaoCodigo,
  'aparelho_modelo': aparelhoModelo,
  'android': android,
  'relato': relato.trim(),
  'grupo_chave': grupoChaveFeedback(relato, versaoCodigo),
  'pacote': pacote,
};

/// A2: limites locais espelham firestore.rules. O contrato não
/// aceita pacote nem campos de passageiro/endereço.
const int limiteAvisoUid = 128;
const int limiteAvisoNome = 120;
const int limiteAvisoEmail = 200;
const int limiteAvisoRelato = 2000;
const int limiteAvisoVersao = 999999;

String _textoAviso(String valor, int limite) {
  final semControles = String.fromCharCodes(
    valor.runes.map((runa) => runa < 32 || runa == 127 ? 32 : runa),
  );
  final limpo = semControles.replaceAll(RegExp(r'\s+'), ' ').trim();
  return limpo.length > limite ? limpo.substring(0, limite) : limpo;
}

Map<String, Object?> montarAvisoFeedback({
  required String uid,
  required String nome,
  required String email,
  required int versaoCodigo,
  required String relato,
  required DateTime agora,
}) {
  final uidLimpo = uid.trim();
  final nomeLimpo = _textoAviso(nome, limiteAvisoNome);
  final emailLimpo = email.trim().toLowerCase();
  final relatoLimpo = _textoAviso(relato, limiteAvisoRelato);

  if (uidLimpo.isEmpty || uidLimpo.length > limiteAvisoUid) {
    throw ArgumentError.value(uid, 'uid', 'UID vazio ou acima de 128 caracteres.');
  }
  if (versaoCodigo < 1 || versaoCodigo > limiteAvisoVersao) {
    throw ArgumentError.value(
      versaoCodigo,
      'versaoCodigo',
      'Versão fora do intervalo permitido.',
    );
  }
  if (emailLimpo.length > limiteAvisoEmail ||
      (emailLimpo.isNotEmpty &&
          !RegExp(r'^[^@ ]+@[^@ ]+[.][^@ ]+$').hasMatch(emailLimpo))) {
    throw ArgumentError.value(
      email,
      'email',
      'E-mail inválido ou acima de 200 caracteres.',
    );
  }

  return {
    'uid': uidLimpo,
    'nome': nomeLimpo,
    'email': emailLimpo,
    'versaoCodigo': versaoCodigo,
    'relato': relatoLimpo,
    'grupoChave': grupoChaveFeedback(relatoLimpo, versaoCodigo),
    'criadoEm': agora.toUtc().toIso8601String(),
  };
}

class ServicoFeedbackCentral {
  /// Lê a configuração da caixa central do Firestore. Devolve
  /// null quando ainda não foi configurada (passo do Marcus).
  Future<({String url, String chave, String tabela})?> _config() async {
    try {
      if (Firebase.apps.isEmpty) return null;
      final doc = await FirebaseFirestore.instance
          .collection('configuracao')
          .doc('feedback')
          .get()
          .timeout(const Duration(seconds: 10));
      final dados = doc.data();
      if (dados == null) return null;
      final url = (dados['supabaseUrl'] as String? ?? '').trim();
      final chave = (dados['supabaseAnonKey'] as String? ?? '').trim();
      final tabela = (dados['tabela'] as String? ?? 'feedbacks').trim();
      if (url.isEmpty || chave.isEmpty || tabela.isEmpty) return null;
      // v81 auditoria: destino validado — doc errado/comprometido
      // não faz o app postar dados para host arbitrário.
      final uri = Uri.tryParse(url);
      if (uri == null ||
          uri.scheme != 'https' ||
          !uri.host.endsWith('.supabase.co') ||
          tabela != 'feedbacks') {
        return null;
      }
      return (url: url, chave: chave, tabela: tabela);
    } catch (_) {
      return null;
    }
  }

  /// Envia uma linha para a caixa central. Só é chamado no
  /// toque do motorista. Erro nunca é silencioso nem finge
  /// sucesso: sem config, sem rede ou recusado, diz qual foi.
  /// Devolve true se o aviso leve também gravou. Feedback na
  /// caixa central é o principal; aviso falho não finge erro
  /// de envio, mas quem chama pode declarar.
  Future<bool> enviar(Map<String, Object?> linha) async {
    final config = await _config();
    if (config == null) {
      throw const FeedbackCentralException(
        'A caixa central de feedback ainda não foi configurada. '
        'Use "Compartilhar feedback" por enquanto.',
      );
    }
    final uri = Uri.parse(
      '${config.url.replaceAll(RegExp(r'/+$'), '')}'
      '/rest/v1/${config.tabela}',
    );
    final cliente = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await cliente
          .postUrl(uri)
          .timeout(const Duration(seconds: 15));
      req.headers
        ..set('apikey', config.chave)
        ..set('Authorization', 'Bearer ${config.chave}')
        ..set('Content-Type', 'application/json')
        ..set('Prefer', 'return=minimal');
      req.add(utf8.encode(jsonEncode(linha)));
      final resp = await req.close().timeout(const Duration(seconds: 20));
      final corpo = await resp.transform(utf8.decoder).join();
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw FeedbackCentralException(
          'A caixa central recusou o envio '
          '(HTTP ${resp.statusCode}). '
          '${corpo.length > 160 ? corpo.substring(0, 160) : corpo}',
        );
      }
    } on FeedbackCentralException {
      rethrow;
    } catch (_) {
      throw const FeedbackCentralException(
        'Sem conexão com a caixa central. Confira a internet '
        'e tente de novo — nada foi enviado.',
      );
    } finally {
      cliente.close(force: true);
    }
    return _gravarAviso(linha);
  }

  Future<bool> _gravarAviso(Map<String, Object?> linha) async {
    try {
      if (Firebase.apps.isEmpty) return false;
      await FirebaseFirestore.instance
          .collection('feedback_avisos')
          .add(
            montarAvisoFeedback(
              uid: '${linha['conta_uid'] ?? ''}',
              nome: '${linha['conta_nome'] ?? ''}',
              email: '${linha['conta_email'] ?? ''}',
              versaoCodigo: (linha['versao_codigo'] as num?)?.toInt() ?? 0,
              relato: '${linha['relato'] ?? ''}',
              agora: DateTime.now(),
            ),
          )
          .timeout(const Duration(seconds: 10));
      return true;
    } catch (_) {
      return false;
    }
  }
}
