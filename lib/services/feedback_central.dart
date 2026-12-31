import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

/// Feedback multiusuário com caixa central no Supabase.
/// Decisão Marcus 31/12 (motor novo): diagnóstico e log são
/// um só, sem tela verbosa. A coleta de telas é obrigatória
/// e sempre ativa, só neste aparelho; nada sai sem o toque
/// em "Enviar feedback". Esse toque monta UM pacote
/// automático (diagnóstico + telas coletadas + contadores +
/// imagem OCR recente), envia carimbado com conta, versão,
/// aparelho e Android e, 10 segundos depois do envio com
/// sucesso, zera os logs locais e a coleta recomeça. Falha
/// de envio NÃO zera nada. Não há gerar, compartilhar,
/// salvar ou apagar log na mão, nem interruptor do
/// depurador. O registro de corrida segue sem nome de
/// passageiro nem endereço completo; as telas coletadas vão
/// como estavam na tela, só nesse envio.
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
///    da nuvem; sem ela, o envio diz que falta configurar,
///    nada sai e nenhum log é zerado.
class FeedbackCentralException implements Exception {
  final String mensagem;
  const FeedbackCentralException(this.mensagem);
  @override
  String toString() => mensagem;
}

/// Marcus 31/12: depois do envio com sucesso, espera 10 s e
/// zera os logs locais; a coleta recomeça do zero.
const Duration esperaZerarLogsAposFeedback = Duration(seconds: 10);

/// Envia o pacote único e, só se o envio confirmar, aguarda
/// [espera] e zera os logs locais. Se [enviar] lançar, nem a
/// espera nem o zeramento acontecem: falha não apaga prova.
/// [aoEnviar] avisa o motorista assim que o envio confirma,
/// sem prendê-lo esperando o zeramento. [aguardar] existe
/// para o teste com relógio falso.
Future<void> _aguardarReal(Duration espera) => Future.delayed(espera);

Future<void> enviarFeedbackEZerarLogs({
  required Future<void> Function() enviar,
  required Future<void> Function() zerarLogs,
  Duration espera = esperaZerarLogsAposFeedback,
  Future<void> Function(Duration) aguardar = _aguardarReal,
  void Function()? aoEnviar,
}) async {
  await enviar();
  aoEnviar?.call();
  await aguardar(espera);
  await zerarLogs();
}

/// Texto curto e honesto da Conta (padrão Paulo: entende em
/// menos de um minuto, sem perguntar).
String textoColetaFeedback() =>
    'As telas da Uber/99 são coletadas sempre, só neste '
    'aparelho, para o app aprender a ler as corridas. Nada '
    'sai daqui sem você tocar em "Enviar feedback": nesse '
    'toque vão juntos os logs, as telas coletadas (como '
    'estavam na tela) e os contadores. Dez segundos depois '
    'do envio, os logs locais são zerados e a coleta '
    'recomeça. Se o envio falhar, nada é zerado.';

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

/// v81: aviso leve no Firestore para a vigia do Piloto acordar
/// (feedback caía no Supabase e ninguém via — Marcus 28/12).
/// Só quem/versão/relato/hora, SEM pacote. Leitura só nível 3
/// pelas regras; quem manda só cria o próprio aviso.
Map<String, Object?> montarAvisoFeedback({
  required String uid,
  required String nome,
  required String email,
  required int versaoCodigo,
  required String relato,
  required DateTime agora,
}) => {
  'uid': uid,
  'nome': nome.trim(),
  'email': email.trim().toLowerCase(),
  'versaoCodigo': versaoCodigo,
  'relato': relato.trim().length > 2000
      ? relato.trim().substring(0, 2000)
      : relato.trim(),
  'grupoChave': grupoChaveFeedback(relato, versaoCodigo),
  'criadoEm': agora.toUtc().toIso8601String(),
};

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
        'Nada foi enviado e os logs continuam neste aparelho.',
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
