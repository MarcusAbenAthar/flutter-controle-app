/// v71 (Marcus 26/12 22:02): camada de OBSERVABILIDADE do
/// leitor — só etiqueta e registra o que já acontece, para a
/// prova de rua (30 corridas/3 dias, 95% início/fim/valor,
/// zero duplicada/nome) sair fatiada por camada sem viés.
///
/// NENHUMA regra de leitura, classificação, casamento, fila,
/// fechamento, OCR, throttle ou notificação muda aqui. A
/// sigla nasce no ponto de descarte/divergência que já
/// existia; se etiquetar exigisse mudar a decisão do filtro,
/// o ponto fica sem etiqueta e é reportado.
///
/// Formato da linha (log mascarado e feedback):
///   [FALHA] ts=HH:MM:SS sigla=CLS|ENT|CAS|FCH pkg=uber|99
///           ocr=0|1 motivo=lista-fechada sig=hash-curto
///           v=vNN
/// Zero PII estrito: sem nome de passageiro, placa, endereço
/// ou texto livre da tela — só sigla, motivo fechado, números
/// e hash curto da assinatura. `v` é a versão da CAPTURA
/// (marca d'água da v70), não só a do envio.
library;

/// Camada da falha. CLS classificação, ENT entrega,
/// CAS casamento, FCH fechamento.
enum SiglaFalha { cls, ent, cas, fch }

extension SiglaFalhaRotulo on SiglaFalha {
  String get rotulo => name.toUpperCase();
}

/// Lista FECHADA de motivos por sigla. Motivo fora da lista
/// vira o `outro-*` da própria sigla — nunca texto livre,
/// senão o fatiamento dos 3 dias vira interpretação.
const motivosFechados = <SiglaFalha, Set<String>>{
  SiglaFalha.cls: {
    'campanha-ganho-garantido',
    'preferencias-aceitar-dinheiro',
    'tela-ignorada',
    'abastece-combustivel',
    'taxa-por-minuto',
    'taxa-deslocamento',
    'total-do-dia',
    'ocr-sem-discriminador',
    'ocr-conferir-sem-discriminador',
    'fase-oferta-sem-sinal-card',
    'reparo-valor-abaixo-de-2',
    'reparo-historico-contaminado',
    'card-estrutural-expirado-sem-aceite',
    'outro-cls',
  },
  SiglaFalha.ent: {
    'throttle-sem-sinal-forte',
    'teto-de-coletas',
    'janela-de-outro-app',
    'arvore-vazia',
    'sem-pacote',
    'erro-interno',
    'captura-vazia',
    'captura-preta',
    'captura-indisponivel',
    'ocr-sem-valor-reconhecido',
    'mesma-aparicao',
    'tela-virou-aceite-antes-foto',
    'recaptura-agendada',
    'outro-ent',
  },
  SiglaFalha.cas: {
    'placeholder-vs-pontuado',
    'card-ambiguo-varios-candidatos',
    'valor-repetido-entre-apps',
    'km-incompleto-no-card',
    'aceite-sem-retrato',
    'aceite-ambiguo',
    'evento-de-ciclo-obsoleto',
    'aceite-repetido-de-corrida-encerrada',
    'andamento-atrasado-sem-alvo',
    'retroativo-ambiguo',
    'retroativo-tombstone',
    'placeholder-sem-bypass',
    'extracao-ambigua',
    'agendada-ambigua',
    'tipo-desconhecido',
    'embarque-atrasado-sem-alvo',
    'fragmento-fundido-card',
    'andamento-completou-fragmento',
    'andamento-sem-identidade',
    'andamento-sem-identidade-relogio',
    'outro-cas',
  },
  SiglaFalha.fch: {
    'delta-em-quarentena',
    'valor-final-nao-aplicado',
    'encerrada-sem-valor',
    'ganhos-revisitado-sem-pendente',
    'tela-final-anterior-ao-fechamento',
    'fechamento-por-cronometro',
    'outro-fch',
  },
};

String motivoFechado(SiglaFalha sigla, String motivo) =>
    motivosFechados[sigla]!.contains(motivo) ? motivo : 'outro-${sigla.name}';

/// Hash curto e estável (FNV-1a, 4 hex) da assinatura da
/// tela/oferta. A assinatura em si nunca é gravada — só o
/// hash, para dedupe sem reter texto da tela.
String sigCurto(String assinatura) {
  var h = 0x811c9dc5;
  for (final c in assinatura.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return (h & 0xffff).toRadixString(16).padLeft(4, '0');
}

/// Hash de identidade de 64 bits (FNV-1a, 16 hex) para
/// tombstone/dedupe persistente sem PII: só o hash é gravado,
/// nunca a assinatura (que pode conter bairro/categoria).
/// [sigCurto] (16 bits) colide em centenas de ciclos e fica
/// só como etiqueta curta da linha [FALHA].
String sigLonga(String assinatura) {
  var h = 0xcbf29ce484222325;
  for (final c in assinatura.codeUnits) {
    h ^= c;
    h = (h * 0x100000001b3) & 0xffffffffffffffff;
  }
  // Dart int é 64 bits com sinal: monta o hex por metades
  // para nunca sair sinal nem perder zeros à esquerda.
  final alto = (h >> 32) & 0xffffffff;
  final baixo = h & 0xffffffff;
  return alto.toRadixString(16).padLeft(8, '0') +
      baixo.toRadixString(16).padLeft(8, '0');
}

String _dois(int n) => n.toString().padLeft(2, '0');

String horaCurta(DateTime d) =>
    '${_dois(d.hour)}:${_dois(d.minute)}:${_dois(d.second)}';

/// Uma falha etiquetada, ainda sem a versão de captura (quem
/// grava no log carimba a versão vigente na captura).
class FalhaEtiquetada {
  final DateTime quando;
  final SiglaFalha sigla;
  final String pkg; // 'uber' | '99'
  final bool ocr;
  final String motivo;
  final String assinatura;
  const FalhaEtiquetada({
    required this.quando,
    required this.sigla,
    required this.pkg,
    required this.ocr,
    required this.motivo,
    required this.assinatura,
  });

  /// Linha final com a versão da captura.
  String linha(int versaoCodigo) =>
      '[FALHA] ts=${horaCurta(quando)} sigla=${sigla.rotulo} '
      'pkg=$pkg ocr=${ocr ? 1 : 0} '
      'motivo=${motivoFechado(sigla, motivo)} '
      'sig=${sigCurto(assinatura)} v=v$versaoCodigo';
}

/// Placar por sigla SÓ da versão indicada: resquício de
/// versão anterior no buffer nunca mistura na contagem
/// (mesma disciplina da marca d'água da v70).
Map<SiglaFalha, int> placarFalhas(String log, int versaoCodigo) {
  final placar = {for (final s in SiglaFalha.values) s: 0};
  final re = RegExp(
    r'\[FALHA\][^\n]*\bsigla=(CLS|ENT|CAS|FCH)\b[^\n]*\bv=v(\d+)\b',
  );
  for (final m in re.allMatches(log)) {
    if (int.parse(m.group(2)!) != versaoCodigo) continue;
    final sigla = SiglaFalha.values.firstWhere((s) => s.rotulo == m.group(1));
    placar[sigla] = placar[sigla]! + 1;
  }
  return placar;
}

String textoPlacarFalhas(String log, int versaoCodigo) {
  final p = placarFalhas(log, versaoCodigo);
  return 'Falhas por sigla (desde a troca para v$versaoCodigo): '
      'CLS=${p[SiglaFalha.cls]} ENT=${p[SiglaFalha.ent]} '
      'CAS=${p[SiglaFalha.cas]} FCH=${p[SiglaFalha.fch]}';
}

/// Causas fechadas do episódio do vigia.
const causasWatchdog = {
  'onUnbind',
  'onDestroy',
  'sem-sinal-hyperos',
  'atualizacao-ou-boot',
  'desconhecida',
};

/// Um episódio de queda do serviço de acessibilidade.
/// [upMs] nulo = episódio ainda aberto na exportação: o gap
/// é parcial até agora e NUNCA vira up=now no registro.
class EpisodioWatchdog {
  final int downMs;
  final int? upMs;
  final String causa;
  final int versaoCodigo;
  const EpisodioWatchdog({
    required this.downMs,
    required this.upMs,
    required this.causa,
    required this.versaoCodigo,
  });

  bool get aberto => upMs == null;

  int gapSegundos(DateTime agora) {
    final fim = upMs ?? agora.millisecondsSinceEpoch;
    final gap = (fim - downMs) ~/ 1000;
    return gap < 0 ? 0 : gap;
  }

  String linha(DateTime agora) {
    final down = DateTime.fromMillisecondsSinceEpoch(downMs);
    final causaFechada = causasWatchdog.contains(causa)
        ? causa
        : 'desconhecida';
    if (aberto) {
      return '[WATCHDOG] down=${horaCurta(down)} up=pendente '
          'gap_s=${gapSegundos(agora)} parcial=1 '
          'causa=$causaFechada v=v$versaoCodigo';
    }
    final up = DateTime.fromMillisecondsSinceEpoch(upMs!);
    return '[WATCHDOG] down=${horaCurta(down)} '
        'up=${horaCurta(up)} gap_s=${gapSegundos(agora)} '
        'causa=$causaFechada v=v$versaoCodigo';
  }
}

/// v71 capacidade (Marcus 22:04/22:05): tetos do feedback
/// triplicados sobre a base auditada. Log mascarado
/// 12.000 -> 36.000 caracteres; vigia 30 -> 90 episódios.
/// Placar e resumo do vigia têm contadores persistidos à
/// parte e nunca dependem do anel para não truncar.
const int tetoLogMascaradoCaracteres = 36000;
const int tetoEpisodiosWatchdog = 90;

/// Anel circular: só as últimas [tetoEpisodiosWatchdog]
/// transições sobrevivem, sempre as mais recentes.
List<EpisodioWatchdog> anelWatchdog(
  List<EpisodioWatchdog> episodios, {
  int teto = tetoEpisodiosWatchdog,
}) {
  final ordenados = List<EpisodioWatchdog>.of(episodios)
    ..sort((a, b) => a.downMs.compareTo(b.downMs));
  if (ordenados.length <= teto) return ordenados;
  return ordenados.sublist(ordenados.length - teto);
}

String _gapCurto(int segundos) {
  final m = segundos ~/ 60;
  final s = segundos % 60;
  return '${m}min${s.toString().padLeft(2, '0')}s';
}

/// Resumo do vigia para o feedback: episódios e maior gap
/// (episódio aberto conta com o gap parcial até agora).
String textoResumoWatchdog(List<EpisodioWatchdog> episodios, DateTime agora) {
  if (episodios.isEmpty) {
    return 'Watchdog: nenhum episódio de queda registrado.';
  }
  final maior = episodios
      .map((e) => e.gapSegundos(agora))
      .reduce((a, b) => a > b ? a : b);
  final abertos = episodios.where((e) => e.aberto).length;
  return 'Watchdog: ${episodios.length} episódio(s), '
      'maior gap ${_gapCurto(maior)}'
      '${abertos > 0 ? ' ($abertos ainda aberto, gap parcial)' : ''}';
}

/// Linha do tempo completa para o diagnóstico/feedback.
String textoLinhaTempoWatchdog(
  List<EpisodioWatchdog> episodios,
  DateTime agora,
) {
  final anel = anelWatchdog(episodios);
  if (anel.isEmpty) return textoResumoWatchdog(anel, agora);
  return [
    textoResumoWatchdog(anel, agora),
    for (final e in anel) e.linha(agora),
  ].join('\n');
}

String _normCls(String texto) {
  var t = texto.toLowerCase();
  const mapa = {
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'é': 'e',
    'ê': 'e',
    'í': 'i',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ú': 'u',
    'ç': 'c',
  };
  mapa.forEach((k, v) => t = t.replaceAll(k, v));
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// v71 CLS: só NOMEIA o contexto de descarte que o parser já
/// reconhecia. Não decide classificação: quem chama já sabe
/// que a tela foi descartada/sem fase. Sem contexto conhecido
/// devolve null para a sem-fase genérica não virar ruído.
String? motivoClassificacaoDescartada(List<String> textos) {
  final linhas = textos.map(_normCls).where((l) => l.isNotEmpty).toList();
  bool contem(List<String> termos) => linhas.any((l) => termos.any(l.contains));
  final encerradaForte = contem([
    'ultima viagem',
    'ultima corrida',
    'voce ganhou',
    'como foi a viagem',
  ]);
  if (contem([
    '99abastece',
    'preco do combustivel',
    'valor a pagar(r\$)',
    'simulador de custo',
    'gasapp',
  ])) {
    return 'abastece-combustivel';
  }
  if (encerradaForte) return null;
  if (contem(['ganho garantido', 'proxima fase', 'taxa de finalizacao'])) {
    return 'campanha-ganho-garantido';
  }
  if (contem(['filtros de viagem']) ||
      (contem(['preferencias']) && contem(['aceitar dinheiro']))) {
    return 'preferencias-aceitar-dinheiro';
  }
  if (contem([
    'leitor de corridas ativo',
    'monitoramento desligado',
    'esperando a proxima corrida',
    'corrida anotada',
    'tendencias de ganhos',
    'status da viagem compartilhado',
    'compartilhado com',
    'compartilhar status',
    'compartilhar viagem',
    'definir meu destino',
    'pico de ganhos',
    'preco dinamico',
  ])) {
    return 'tela-ignorada';
  }
  if (linhas.any(
    (l) =>
        l.contains('/min') || l.contains('por min') || l.contains('por minuto'),
  )) {
    return 'taxa-por-minuto';
  }
  if (contem(['ganhos do dia', 'total do dia', 'ganhos de hoje'])) {
    return 'total-do-dia';
  }
  return null;
}

/// Resultado da poda prioritária do log mascarado.
class PodaLogMascarado {
  final String log;
  final int linhasDescartadas;
  final int caracteresDescartados;
  const PodaLogMascarado(
    this.log,
    this.linhasDescartadas,
    this.caracteresDescartados,
  );
}

/// v71 retenção sob pressão: linha comum antiga cai primeiro;
/// [FALHA]/[WATCHDOG] só caem quando não resta linha comum.
/// Nunca corta linha no meio. Espelho do nativo.
PodaLogMascarado podarLogMascaradoPrioritario(
  String log, {
  int teto = tetoLogMascaradoCaracteres,
}) {
  final linhas = log.split('\n').where((l) => l.trim().isNotEmpty).toList();
  var total = linhas.fold(0, (s, l) => s + l.length + 1);
  var descartadas = 0;
  var caracteres = 0;
  bool prioritaria(String l) =>
      l.contains('[FALHA]') || l.contains('[WATCHDOG]');
  while (total > teto && linhas.length > 1) {
    var idx = linhas.indexWhere((l) => !prioritaria(l));
    if (idx < 0) idx = 0;
    final removida = linhas.removeAt(idx);
    total -= removida.length + 1;
    descartadas++;
    caracteres += removida.length + 1;
  }
  return PodaLogMascarado(linhas.join('\n'), descartadas, caracteres);
}

/// Declaração obrigatória de truncamento. Vazia quando nada
/// caiu; com queda, diz quantos itens e o período afetado.
String declaracaoTruncamento({
  int linhasLogDescartadas = 0,
  int snapshotsDescartados = 0,
  int episodiosWatchdogDescartados = 0,
  DateTime? periodoInicio,
  DateTime? periodoFim,
}) {
  final total =
      linhasLogDescartadas +
      snapshotsDescartados +
      episodiosWatchdogDescartados;
  if (total <= 0) return '';
  String data(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')} ${horaCurta(d)}';
  final periodo = periodoInicio == null
      ? ''
      : ' Período afetado: ${data(periodoInicio)}'
            '${periodoFim == null ? '' : ' a ${data(periodoFim)}'}.';
  return 'TRUNCAMENTO DECLARADO: $linhasLogDescartadas linha(s) '
      'do log mascarado, $snapshotsDescartados snapshot(s) do '
      'depurador e $episodiosWatchdogDescartados episódio(s) '
      'antigo(s) do watchdog caíram pelos tetos (mais antigos '
      'primeiro). Placar por sigla e resumo do watchdog vêm de '
      'contadores persistidos e não truncam.$periodo';
}
