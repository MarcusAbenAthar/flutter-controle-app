/// 30/12 (auditorias convergentes Piloto+GPT): rastreabilidade
/// por ciclo de leitura. Cada card/corrida ganha identidade
/// técnica temporária e cada transição tem resultado explícito:
/// capturado → interpretado → oferta → aceite → persistida →
/// confirmada. Corrida faltante tem que ser explicável pelo
/// pacote de feedback de um toque: a última transição vista diz
/// onde o ciclo parou. Só números, app e motivo fechado — nunca
/// nome de passageiro, endereço ou texto livre da tela.
library;

import 'dart:math';

import 'taxonomia_falha.dart';

enum EtapaCiclo {
  capturado,
  interpretado,
  oferta,
  aceite,
  persistida,
  confirmada,
}

enum ResultadoCiclo { ok, descartado, pendente, semValor, expirado, ambiguo }

const motivosCiclo = {
  'farejado',
  'sem-farejo',
  'parser-null',
  'retrato-registrado',
  'retrato-dedupe',
  'retrato-expirado',
  'aceite-casado',
  'aceite-sem-retrato',
  'aceite-ambiguo',
  'retroativo',
  'registro-tocado',
  'valor-confirmado',
  'valor-pendente',
  'reajuste-a-confirmar',
  'consulta-sem-pendente',
  'retroativo-ambiguo',
  'retroativo-tombstone',
  'placeholder-sem-bypass',
  'extracao-ambigua',
  'agendada-ambigua',
  'tipo-desconhecido',
  'tombstone-consumido',
  'outro',
};

/// Identidade técnica LEGADA (determinística, 64 bits):
/// só para retrato/registro antigo sem id nascido e para
/// etiqueta de evento sem ciclo. Não identifica passageiro.
/// Ciclo novo nasce com [novoCycleId] (alta entropia): id
/// derivado de assinatura colide entre cards parecidos e
/// funde ciclos distintos no resumo (furo v90 nº 10).
String idCiclo(String app, DateTime quando, String assinatura) =>
    '${app == 'Uber' ? 'uber' : '99'}-'
    '${sigLonga('$app|${quando.millisecondsSinceEpoch}|$assinatura')}';

final _aleatorioSeguro = Random.secure();

/// Id técnico de alta entropia: 128 bits aleatórios seguros
/// (32 hex) com prefixo fechado. Não deriva de tela, valor,
/// bairro nem passageiro — não carrega PII nem permite
/// reconstruir a assinatura por força bruta de candidatos.
String novoIdAltaEntropia(String prefixo) {
  final bytes = List<int>.generate(16, (_) => _aleatorioSeguro.nextInt(256));
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '$prefixo-$hex';
}

/// Identidade de UMA captura (evento/foto OCR). Nasce na
/// captura (nativo, quando fornecer) ou na entrada do Dart e
/// propaga evento → leitura → retrato → registro/tombstone,
/// para reprocessamento da mesma captura não ressuscitar
/// retrato consumido nem casar foto com ciclo alheio.
String novoCaptureId(String app) =>
    novoIdAltaEntropia(app == 'Uber' ? 'cap-uber' : 'cap-99');

/// Identidade de UM ciclo de oferta/corrida. Nasce uma vez
/// no retrato (ou no registro sem retrato) e só propaga.
String novoCycleId(String app) =>
    novoIdAltaEntropia(app == 'Uber' ? 'uber' : '99');

/// Verdadeiro para id no formato novo (prefixo + 128 bits).
bool idAltaEntropiaValido(String id) =>
    RegExp(r'^(cap-)?(uber|99)-[0-9a-f]{32}$').hasMatch(id);

class TransicaoCiclo {
  final String id;
  final DateTime quando;
  final EtapaCiclo etapa;
  final ResultadoCiclo resultado;
  final String motivo;
  final String fonte; // ocr|arvore|consulta
  final bool ambigua;
  // Captura que gerou a transição (alta entropia, sem PII).
  final String captureId;
  const TransicaoCiclo({
    required this.id,
    required this.quando,
    required this.etapa,
    required this.resultado,
    required this.motivo,
    this.fonte = '',
    this.ambigua = false,
    this.captureId = '',
  });

  String linha() =>
      '[CICLO] ts=${horaCurta(quando)} id=$id etapa=${etapa.name} '
      'resultado=${resultado.name} '
      'motivo=${motivosCiclo.contains(motivo) ? motivo : 'outro'}'
      '${fonte.isEmpty ? '' : ' fonte=$fonte'}'
      '${ambigua ? ' ambigua=1' : ''}'
      '${captureId.isEmpty ? '' : ' cap=$captureId'}';
}

/// Resumo que explica corrida faltante a partir das linhas
/// [CICLO] do log mascarado: por ciclo, última etapa vista.
/// Ciclo que não chegou a confirmada é o suspeito nomeado.
String resumoCiclos(String log) {
  final re = RegExp(
    r'\[CICLO\] ts=(\S+) id=(\S+) etapa=(\w+) resultado=(\w+) motivo=(\S+)',
  );
  final ultimo = <String, (String, String, String, String)>{};
  final ordem = <String>[];
  for (final m in re.allMatches(log)) {
    final id = m.group(2)!;
    if (!ultimo.containsKey(id)) ordem.add(id);
    ultimo[id] = (m.group(1)!, m.group(3)!, m.group(4)!, m.group(5)!);
  }
  if (ultimo.isEmpty) {
    return 'Ciclos de leitura: nenhum registrado neste pacote — '
        'corrida faltante não é explicável por aqui (defeito de '
        'observabilidade ou captura anterior à janela).';
  }
  final linhas = <String>[
    'Ciclos de leitura (${ultimo.length}): última transição de cada um.',
  ];
  for (final id in ordem) {
    final (ts, etapa, resultado, motivo) = ultimo[id]!;
    linhas.add(
      '- $id $ts parou em $etapa/$resultado ($motivo)'
      '${etapa == 'confirmada' && resultado == 'ok' ? '' : ' — NÃO confirmada'}',
    );
  }
  return linhas.join('\n');
}
