/// 30/12 (auditorias convergentes Piloto+GPT): rastreabilidade
/// por ciclo de leitura. Cada card/corrida ganha identidade
/// técnica temporária e cada transição tem resultado explícito:
/// capturado → interpretado → oferta → aceite → persistida →
/// confirmada. Corrida faltante tem que ser explicável pelo
/// pacote de feedback de um toque: a última transição vista diz
/// onde o ciclo parou. Só números, app e motivo fechado — nunca
/// nome de passageiro, endereço ou texto livre da tela.
library;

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
  'outro',
};

/// Identidade técnica temporária: hash de app+instante+assinatura.
/// Não identifica passageiro nem persiste além do log mascarado.
String idCiclo(String app, DateTime quando, String assinatura) =>
    '${app == 'Uber' ? 'uber' : '99'}-${sigCurto('$app|${quando.millisecondsSinceEpoch ~/ 1000}|$assinatura')}';

class TransicaoCiclo {
  final String id;
  final DateTime quando;
  final EtapaCiclo etapa;
  final ResultadoCiclo resultado;
  final String motivo;
  final String fonte; // ocr|arvore|consulta
  final bool ambigua;
  const TransicaoCiclo({
    required this.id,
    required this.quando,
    required this.etapa,
    required this.resultado,
    required this.motivo,
    this.fonte = '',
    this.ambigua = false,
  });

  String linha() =>
      '[CICLO] ts=${horaCurta(quando)} id=$id etapa=${etapa.name} '
      'resultado=${resultado.name} '
      'motivo=${motivosCiclo.contains(motivo) ? motivo : 'outro'}'
      '${fonte.isEmpty ? '' : ' fonte=$fonte'}'
      '${ambigua ? ' ambigua=1' : ''}';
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
