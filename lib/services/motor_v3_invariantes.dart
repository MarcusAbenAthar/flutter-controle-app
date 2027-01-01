/// Motor V3 — invariantes obrigatórias do cérebro de dinheiro
/// e tabela compacta de 1 linha por `captureId` para o pacote
/// de feedback (evita retrabalho e acelera o diagnóstico em
/// 5 segundos).
library;

import '../models/lancamento.dart';
import 'motor_v3_regras.dart';

/// Resultado da checagem de duplicidade por mesmo valor/app/
/// janela com km divergente ou ausente (ids 17 e 18: R$ 16,21
/// real de 3,39 km virou dois registros 3,5 km e 4,5 km).
bool suspeitaDuplicidadeMesmoValor({
  required Corrida candidata,
  required List<Corrida> existentes,
  int janelaMs = MotorV3Regras.janelaDuplicidadeMs,
}) {
  if (candidata.valor <= 0) return false;
  final refMs = candidata.inicioMs > 0
      ? candidata.inicioMs
      : candidata.atualizadaMs;
  for (final e in existentes) {
    if (e.id == candidata.id) continue;
    if (!e.automatica || e.origem != candidata.origem) continue;
    if (e.status == 'cancelada' || e.status == 'descartada') continue;
    if (e.valor <= 0) continue;
    if ((e.valor - candidata.valor).abs() >=
        MotorV3Regras.toleranciaValorCentavos) {
      continue;
    }
    // Identidade forte ANTES da janela: mesmo captureId e
    // duplicidade mesmo com inicios >30 min apart (a janela
    // so limita a suspeita por valor/km, nunca a identidade).
    final mesmaCaptura = candidata.captureId.isNotEmpty &&
        candidata.captureId == e.captureId;
    if (mesmaCaptura) return true;
    final eMs = e.inicioMs > 0 ? e.inicioMs : e.atualizadaMs;
    if (refMs > 0 && eMs > 0 && (refMs - eMs).abs() > janelaMs) {
      continue;
    }
    final kmA = candidata.kmDestino;
    final kmB = e.kmDestino;
    final mesmoInstante = candidata.inicioMs > 0 &&
        e.inicioMs > 0 &&
        (candidata.inicioMs - e.inicioMs).abs() <= 3000;
    final mesmoKm = kmA > 0 && kmB > 0 && (kmA - kmB).abs() < 0.01;
    if (mesmaCaptura || (mesmoInstante && mesmoKm)) {
      return true;
    }
    final kmAusenteOuDivergente =
        kmA <= 0 ||
        kmB <= 0 ||
        (kmA - kmB).abs() >= MotorV3Regras.toleranciaKmIdentidade;
    if (kmAusenteOuDivergente) {
      return true;
    }
  }
  return false;
}

/// Invariante de fechamento V3:
/// - viagem com km 0 ou ausente + valor cheio -> Conferir
///   (fora do bruto), nunca fecha silenciosa (id 17).
bool exigeConferirPorKmZero({
  required double valor,
  required double kmDestino,
  required String status,
  required bool ehCancelamento,
}) {
  if (ehCancelamento) return false;
  return status == 'fechada' && valor > 0 && kmDestino <= 0;
}

/// Invariante V3 (Imediato 11): corrida automatica fechada
/// SEM captureId nao entra em Feitas/bruto confirmado —
/// nasce Conferir. Manual (automatica=false) nao e afetada.
bool exigeConferirSemCaptureId(Corrida c) {
  return c.automatica &&
      c.captureId.isEmpty &&
      c.status == 'fechada' &&
      c.valor > 0;
}

/// Missao/bonus nunca escreve valor nem destino: texto de
/// missao como destino, ou valor vindo de tela de missao,
/// e contaminacao e fica fora do bruto.
bool missaoContaminaRegistro({
  required List<String> linhas,
  required String destinoTexto,
}) {
  if (MotorV3Regras.ehTelaMissaoOuPromocao(linhas)) return true;
  return MotorV3Regras.ehTextoDestinoContaminado(destinoTexto);
}

/// Confirmada com valorFinalVisto provado e igual ao valor:
/// OCR tardio/conflito nao rebaixa nem reabre. Sem valor
/// final visto (==0) NAO ha confirmacao provada — OCR
/// divergente da mesma captura marca conferir sem
/// sobrescrever (feedback 13, lote 4; CI 51b351b).
bool confirmadaImutavelContraOcr(Corrida c) {
  return c.status == 'fechada' &&
      !c.reajusteAConfirmar &&
      !c.valorAmbiguo &&
      c.valor > 0 &&
      c.kmDestino > 0 &&
      c.valorFinalVisto > 0 &&
      (c.valorFinalVisto - c.valor).abs() <
          MotorV3Regras.toleranciaValorCentavos;
}

/// Identidade cunhada no nativo sem card provado
/// (origemIdentidade propagada no payload Java->Dart):
/// intencao de aceite ou encerrada sem card. Declarada,
/// nunca disfarcada de identidade de card.
bool origemIdentidadeCunhada(String origemIdentidade) {
  return origemIdentidade == 'intencao-aceite' ||
      origemIdentidade == 'encerrada-sem-card';
}

/// OCR tardio so promove pendente a confirmada com km de
/// destino provado; km0 promove no maximo a Conferir.
bool ocrTardioPodePromoverConfirmada({
  required Corrida atual,
  required double valorCompletado,
  required double kmDestinoCompletado,
  required bool conflitoOcr,
  required bool valorImplausivel,
}) {
  return atual.valorPendente &&
      atual.valor <= 0 &&
      valorCompletado > 0 &&
      kmDestinoCompletado > 0 &&
      atual.captureId.isNotEmpty &&
      !conflitoOcr &&
      !valorImplausivel;
}

/// Motivo de conferir que NUNCA destrava sozinho por
/// igualdade de valor final/km (duplicidade e identidade,
/// nao divergencia de valor).
bool motivoNuncaDestravaSozinho(String motivo) {
  final m = motivo.toLowerCase();
  return m.contains('duplicidade') ||
      m.contains('duplicada') ||
      m.contains('sem-capture') ||
      m.contains('encerrada-sem-card') ||
      m.contains('km-viagem-ausente') ||
      m.contains('missao');
}

/// Gera tabela compacta de 1 linha por `captureId` para o
/// pacote de feedback:
/// `captureId | app | trans | corr | valor | km | tempo | destino`
/// Nunca vaza nome/endereço: apenas ids técnicos e números.
String tabelaResumoCaptureIdV3({
  required String logMascarado,
  required List<Corrida> corridasRecentes,
  String flagsDeriva = '',
  int limiteLinhas = 40,
}) {
  final formato = RegExp(r'^[A-Za-z0-9._-]+$');
  final transicoes = <String, int>{};
  for (final m in RegExp(r'cap=([A-Za-z0-9._-]+)').allMatches(logMascarado)) {
    final id = m.group(1)!;
    transicoes[id] = (transicoes[id] ?? 0) + 1;
  }
  // 4 etapas por captura (Imediato 11): disparo/foto/ocr/
  // pouso do resumo nativo "captura capture=<prefixo8> ...
  // disparos=N fotos=N ocr=N pouso=X".
  final etapas = <String, String>{};
  for (final m in RegExp(
    r'captura capture=([A-Za-z0-9._-]+).*?disparos=(\d+) fotos=(\d+) ocr=(\d+) pouso=(\S+)',
  ).allMatches(logMascarado)) {
    etapas[m.group(1)!] =
        'disparo=${m.group(2)} foto=${m.group(3)} '
        'ocr=${m.group(4)} pouso=${m.group(5)}';
  }
  String etapaDe(String id) {
    final direta = etapas[id];
    if (direta != null) return direta;
    if (id.length >= 8) {
      final porPrefixo = etapas[id.substring(0, 8)];
      if (porPrefixo != null) return porPrefixo;
    }
    return 'disparo=- foto=- ocr=- pouso=sem-resumo';
  }
  final porCap = <String, List<Corrida>>{};
  var legadoSemCap = 0;
  var omitidos = 0;
  for (final c in corridasRecentes) {
    if (c.captureId.isEmpty) {
      legadoSemCap++;
    } else if (!formato.hasMatch(c.captureId)) {
      omitidos++;
    } else {
      porCap.putIfAbsent(c.captureId, () => []).add(c);
    }
  }
  final ids = {...transicoes.keys, ...porCap.keys}.toList()
    ..sort((a, b) {
      final scoreA = (porCap[a]?.length ?? 0) * 100 + (transicoes[a] ?? 0);
      final scoreB = (porCap[b]?.length ?? 0) * 100 + (transicoes[b] ?? 0);
      final cmp = scoreB.compareTo(scoreA);
      return cmp != 0 ? cmp : a.compareTo(b);
    });
  final out = <String>[
    'Motor ${MotorV3Regras.motor} (contrato ${MotorV3Regras.versaoContrato}; '
        'filtro missão: ${MotorV3Regras.statusFiltroMissao})',
  ];
  if (flagsDeriva.trim().isNotEmpty) {
    out.add('ALERTA DERIVA LAYOUT: ${flagsDeriva.trim()}');
  }
  if (ids.isEmpty) {
    out.add(
      'Nenhum captureId disponível neste pacote '
      '(nada inventado; legado-sem-captureId=$legadoSemCap'
      '${omitidos > 0 ? ', omitidos=$omitidos' : ''}).',
    );
    return out.join('\n');
  }
  out.add(
    '${ids.length} captureId(s): transições no log + '
    'corridas recentes por captura.',
  );
  for (final id in ids.take(limiteLinhas)) {
    final lista = porCap[id] ?? const [];
    final t = transicoes[id] ?? 0;
    out.add(
      '- $id: $t transição(ões) no log, '
      '${lista.length} corrida(s) recente(s)',
    );
  }
  out.add(
    'captureId | app | trans | corr | valor | km | min | destino | etapas',
  );
  for (final id in ids.take(limiteLinhas)) {
    final lista = porCap[id] ?? const [];
    final t = transicoes[id] ?? 0;
    if (lista.isEmpty) {
      out.add('$id | - | $t | 0 | - | - | - | sem-corrida | ${etapaDe(id)}');
      continue;
    }
    final c = lista.first;
    final destino = c.confirmado
        ? 'confirmada'
        : (c.reajusteAConfirmar
              ? 'conferir:reajuste'
              : (c.valorAmbiguo
                    ? 'conferir:${c.reajusteMotivo.isEmpty ? "ambiguo" : c.reajusteMotivo}'
                    : c.status));
    out.add(
      '$id | ${c.origem} | $t | ${lista.length} | '
      'R\$${c.valor.toStringAsFixed(2)} | '
      '${c.kmDestino.toStringAsFixed(1)} | ${c.tempoMin} | $destino | '
      '${etapaDe(id)}',
    );
  }
  if (ids.length > limiteLinhas) {
    out.add('... +${ids.length - limiteLinhas} captureId(s) (corte declarado)');
  }
  if (legadoSemCap > 0) {
    out.add('Corridas recentes sem captureId: $legadoSemCap.');
    out.add('legado-sem-captureId: $legadoSemCap registro(s)');
  }
  if (omitidos > 0) {
    out.add('Ids fora do formato omitidos: $omitidos.');
    out.add('captureId fora do formato omitidos: $omitidos');
  }
  return out.join('\n');
}
