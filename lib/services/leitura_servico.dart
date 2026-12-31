part of 'leitura_corrida.dart';

/// Resultado detalhado do processamento da fila (v19): o que foi
/// anotado, para feedback visual imediato ao abrir o app.
class ResultadoLeitura {
  final List<Corrida> anotadas;
  final int eventos;
  final int semFase;
  const ResultadoLeitura({
    this.anotadas = const [],
    this.eventos = 0,
    this.semFase = 0,
  });
}

/// Estado completo do leitor (v23; contadores na v24):
/// permissão de acessibilidade do Android, serviço conectado
/// de fato, portão interno de monitoramento, depurador, sinal
/// de vida e contadores de diagnóstico (sem dado pessoal:
/// contagens, horas e nomes de pacote).
class EstadoLeitor {
  final bool servicoAtivo; // habilitado nas configurações
  final bool servicoConectado; // vinculado de fato agora
  // v69: vínculo real neste processo (instância do serviço de
  // acessibilidade viva). Habilitado nas configurações NÃO é
  // vinculado: atualização fora da Play/HyperOS pode deixar o
  // interruptor ligado com o serviço morto (rua 26/12 19:43).
  // null = mapa antigo, sem o campo (vale o heartbeat).
  final bool? servicoVinculado;
  final bool monitoramentoLigado;
  final bool depuradorLigado;
  final DateTime? ultimoEvento;
  final String ultimoEventoApp; // 'Uber' | '99' | ''
  final int contEventos;
  final int contUber;
  final int cont99;
  final int contOutros;
  final int contDumps;
  final String descarteMotivo;
  final DateTime? descarteQuando;
  final String descartePacote;
  final String ultimoErro;
  final DateTime? ultimoErroQuando;
  // v25 heartbeat persistido do servico + ultimo evento por app.
  final DateTime? heartbeat;
  final DateTime? conectadoEm;
  final DateTime? ultimoEventoUber;
  final DateTime? ultimoEvento99;
  // v26 ultima queda registrada do servico + bateria liberada.
  final String morteMotivo;
  final DateTime? morteQuando;
  final bool bateriaSemRestricoes;
  // v30: quem/quando mexeu no portão do monitoramento
  // ('app' | 'notificacao' | '' sem registro). Diferencia
  // "desligado por você" de "serviço sem sinal" e mostra se
  // foi toque na ação da notificação.
  final DateTime? monitoramentoAlteradoEm;
  final String monitoramentoOrigem;
  // v39 saúde: janelas lidas por tipo, fases reconhecidas e
  // último sinal forte (aceita/andamento/encerrada/espera).
  final int contJanelasApp;
  final int contJanelasOverlay;
  final int contFaseAceita;
  final int contFaseAndamento;
  final int contFaseEncerrada;
  final int contFaseEspera;
  final int contFaseFraca;
  final int contFaseSem;
  final String ultimoSinalForte;
  final DateTime? ultimoSinalForteEm;
  // v40: registros que nasceram com valor do primeiro card.
  final int contValorCard;
  // v44: chave da leitura do card pela tela (captura + OCR,
  // padrão ligada) e registros nascidos com valor lido dela.
  final bool lerTelaLigado;
  final int contValorTela;
  // v56: oferta vista/capturada/motivo — provar na rua, sem
  // dump, se o card foi visto e por que o valor não veio.
  final int contFaseOferta;
  final int contOfertaVista;
  final int contOfertaArvore;
  final int contOfertaOcr;
  final int contOfertaOcrValor;
  final int contOfertaSemCaptura;
  final String ofertaMotivo;
  final String diagCobertura;
  final DateTime? ofertaMotivoEm;
  final int contOfertaExclusiva;
  final int contOfertaRadar;
  final int contOfertaLista;
  final int contOfertaAgendada;
  // v70 marca d'água de versão (Marcus 20:12): etiqueta da
  // versão vigente e delta dos contadores desde a troca de
  // versão — contador que atravessa atualização não mistura
  // versões sem identificação.
  final String versaoEtiqueta;
  final String contadoresDeltaVersao;
  // v71: linha do tempo do vigia (anel de 90, episódio
  // aberto com gap parcial) vinda do nativo.
  final String watchdogLinhaTempo;
  // v71: placar persistido por versão/sigla (não trunca com
  // o anel do log) e declaração de truncamento, quando houve.
  final String placarFalhasTexto;
  final String truncamentoDiagnostico;
  const EstadoLeitor({
    this.servicoAtivo = false,
    this.servicoConectado = false,
    this.servicoVinculado,
    this.monitoramentoLigado = true,
    this.depuradorLigado = false,
    this.ultimoEvento,
    this.ultimoEventoApp = '',
    this.contEventos = 0,
    this.contUber = 0,
    this.cont99 = 0,
    this.contOutros = 0,
    this.contDumps = 0,
    this.descarteMotivo = '',
    this.descarteQuando,
    this.descartePacote = '',
    this.ultimoErro = '',
    this.ultimoErroQuando,
    this.heartbeat,
    this.conectadoEm,
    this.ultimoEventoUber,
    this.ultimoEvento99,
    this.morteMotivo = '',
    this.morteQuando,
    this.bateriaSemRestricoes = false,
    this.monitoramentoAlteradoEm,
    this.monitoramentoOrigem = '',
    this.contJanelasApp = 0,
    this.contJanelasOverlay = 0,
    this.contFaseAceita = 0,
    this.contFaseAndamento = 0,
    this.contFaseEncerrada = 0,
    this.contFaseEspera = 0,
    this.contFaseFraca = 0,
    this.contFaseSem = 0,
    this.ultimoSinalForte = '',
    this.ultimoSinalForteEm,
    this.contValorCard = 0,
    this.lerTelaLigado = true,
    this.contValorTela = 0,
    this.contFaseOferta = 0,
    this.contOfertaVista = 0,
    this.contOfertaArvore = 0,
    this.contOfertaOcr = 0,
    this.contOfertaOcrValor = 0,
    this.contOfertaSemCaptura = 0,
    this.ofertaMotivo = '',
    this.diagCobertura = '',
    this.ofertaMotivoEm,
    this.contOfertaExclusiva = 0,
    this.contOfertaRadar = 0,
    this.contOfertaLista = 0,
    this.contOfertaAgendada = 0,
    this.versaoEtiqueta = '',
    this.contadoresDeltaVersao = '',
    this.watchdogLinhaTempo = '',
    this.placarFalhasTexto = '',
    this.truncamentoDiagnostico = '',
  });

  /// Lendo telas de verdade agora: habilitado E conectado E
  /// monitoramento ligado.
  bool get monitorando =>
      servicoAtivo &&
      (servicoVinculado ?? servicoConectado) &&
      monitoramentoLigado;

  /// Habilitado nas configurações mas sem vínculo: caiu na
  /// atualização fora da Play Store ou o Android matou.
  bool get habilitadoSemConexao => servicoAtivo && !servicoConectado;

  /// v25: conectado de verdade = heartbeat persistido recente
  /// (servico grava a cada 60s e a cada evento) OU evento de
  /// corrida recente. Flag estatico em memoria mente apos morte
  /// do processo/forcar parada; heartbeat velho = sem sinal.
  bool conectadoDeVerdade(DateTime agora) {
    // v69 heartbeat honesto: vínculo real manda. Heartbeat
    // recente de processo já morto (atualização/kill) não prova
    // vida — era o falso-positivo que escondia o leitor morto.
    if (servicoVinculado != null) return servicoVinculado!;
    bool recente(DateTime? d) =>
        d != null && agora.difference(d) <= const Duration(minutes: 3);
    if (recente(heartbeat) || recente(ultimoEvento)) return true;
    // Mapa antigo (sem heartbeat): vale a flag de conectado.
    return heartbeat == null && servicoConectado;
  }

  bool habilitadoSemSinal(DateTime agora) =>
      servicoAtivo && !conectadoDeVerdade(agora);

  /// Ultimo sinal de vida conhecido (heartbeat ou evento).
  DateTime? get ultimoSinal {
    final h = heartbeat, e = ultimoEvento;
    if (h == null) return e;
    if (e == null) return h;
    return h.isAfter(e) ? h : e;
  }
}

/// v83 (Paulo com dificuldade de ligar; desenho corrigido
/// pelo Marcus 28/12 17:58): nada de botão grande permanente.
/// O app DETECTA a acessibilidade desativada (ou ligada sem
/// sinal) e guia com popup de um toque; ligado e conectado,
/// o motorista não vê nada. Ligado nas configurações ≠
/// conectado de verdade — estados diferentes, guia
/// diferente, linguagem de motorista (padrão Paulo, §7).
enum SituacaoLeituraHome {
  /// Ligado no Android, conectado e anotando sozinho.
  ligadoConectado,

  /// Ligado no Android, mas o serviço caiu/sem sinal:
  /// nenhuma tela está sendo lida.
  ligadoSemSinal,

  /// Desligado nas configurações de acessibilidade do Android.
  desligadoAndroid,

  /// Portão interno desligado aqui no app (permissão pode
  /// estar concedida ou não).
  monitoramentoDesligado,
}

/// Nome do serviço exatamente como aparece na lista do
/// Android (strings.xml leitura_servico_nome) — o passo a
/// passo manda procurar este nome, sem traduzir.
const nomeServicoAcessibilidade = 'Controle Diário — registro de corrida';

class LeituraHome {
  final SituacaoLeituraHome situacao;
  final String titulo;

  /// Próximo passo em uma linha (vazio quando está tudo certo).
  final String proximoPasso;

  /// Rótulo do botão principal do popup; null = sem popup.
  final String? rotuloBotao;

  /// Passo a passo curto (só nos estados que pedem ação no
  /// Android); vazio quando não precisa.
  final List<String> passos;
  const LeituraHome({
    required this.situacao,
    required this.titulo,
    required this.proximoPasso,
    this.rotuloBotao,
    this.passos = const [],
  });

  /// Popup guiado só quando o Android está no caminho:
  /// acessibilidade desativada ou ligada sem sinal.
  /// Monitoramento desligado por escolha do motorista não
  /// gera popup (seria prender quem desligou de propósito);
  /// o indicador da tela principal continua mostrando.
  bool get deveGuiar =>
      situacao == SituacaoLeituraHome.desligadoAndroid ||
      situacao == SituacaoLeituraHome.ligadoSemSinal;
}

LeituraHome leituraHomeDe(EstadoLeitor estado, DateTime agora) {
  if (!estado.monitoramentoLigado) {
    return const LeituraHome(
      situacao: SituacaoLeituraHome.monitoramentoDesligado,
      titulo: 'Leitura automática desligada',
      proximoPasso:
          'Nenhuma corrida é anotada sozinha. Religue em '
          'Conta > Leitura automática.',
    );
  }
  if (!estado.servicoAtivo) {
    return const LeituraHome(
      situacao: SituacaoLeituraHome.desligadoAndroid,
      titulo: 'Leitura automática desligada',
      proximoPasso:
          'É ela que anota suas corridas da Uber/99 sozinha, '
          'sem você digitar nada. Falta ligar no Android — é '
          'uma vez só, leva menos de um minuto.',
      rotuloBotao: 'Ligar agora',
      passos: [
        'Toque em "Ligar agora" — abre as configurações do Android.',
        'Procure "$nomeServicoAcessibilidade" na lista e toque nele.',
        'Ligue o interruptor e confirme em "Permitir".',
        'Se aparecer "Configuração restrita": volte, abra '
            'Configurações > Apps > Controle, toque nos '
            'três pontinhos e em "Permitir configurações '
            'restritas". Depois repita os passos acima.',
        'Volte pra cá: esta tela mostra "ligada" sozinha.',
      ],
    );
  }
  if (estado.habilitadoSemSinal(agora)) {
    return const LeituraHome(
      situacao: SituacaoLeituraHome.ligadoSemSinal,
      titulo: 'Leitura ligada, mas sem sinal',
      proximoPasso:
          'É ela que anota suas corridas da Uber/99 sozinha. '
          'Está ligada no Android, mas caiu — nenhuma corrida '
          'está sendo anotada agora.',
      rotuloBotao: 'Religar agora',
      passos: [
        'Toque em "Religar agora" — abre as configurações do Android.',
        'Procure "$nomeServicoAcessibilidade" na lista e toque nele.',
        'Desligue o interruptor e ligue de novo. Confirme em "Permitir".',
        'Volte pra cá: esta tela mostra "ligada" sozinha.',
      ],
    );
  }
  return const LeituraHome(
    situacao: SituacaoLeituraHome.ligadoConectado,
    titulo: 'Leitura automática ligada',
    proximoPasso: '',
  );
}

/// Motivo de descarte do depurador em texto simples (v24):
/// nenhum descarte silencioso — cada portão diz por quê.
String rotuloDescarte(String motivo) => switch (motivo) {
  'pacote-fora-da-lista' => 'pacote fora da lista (outro app)',
  'janela-de-outro-app' =>
    'janela ativa de outro app (navegação/cortina na frente)',
  'raiz-nula' => 'janela em transição, sem árvore para ler',
  'arvore-vazia' => 'árvore da tela vazia',
  'depurador-desligado' => 'depurador desligado',
  'monitoramento-desligado' => 'monitoramento desligado',
  'tela-repetida' => 'tela igual à anterior (dedupe)',
  'erro-ao-gravar' => 'erro ao gravar o dump',
  'erro-interno' => 'erro interno do leitor',
  'executor-ocupado' => 'leitor ocupado processando a tela anterior',
  'sem-pacote' => 'evento sem pacote',
  _ => motivo,
};

String _quandoCurto(DateTime d, DateTime agora) {
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  final ss = d.second.toString().padLeft(2, '0');
  final mesmoDia =
      d.year == agora.year && d.month == agora.month && d.day == agora.day;
  return mesmoDia
      ? 'hoje às $hh:$mm:$ss'
      : '${d.day.toString().padLeft(2, '0')}/'
            '${d.month.toString().padLeft(2, '0')} às $hh:$mm:$ss';
}

/// Contadores de diagnóstico em texto (Conta, v24): confirmar
/// em 10 segundos onde o fluxo parou.
String textoContadores(EstadoLeitor e, DateTime agora) {
  final linhas = <String>[
    'Diagnóstico do leitor: ${e.contEventos} evento(s) recebido(s) '
        '— Uber ${e.contUber}, 99 ${e.cont99}, outros apps '
        '${e.contOutros} (só o nome do pacote é contado). '
        'Dumps gravados: ${e.contDumps}.',
    'Último evento Uber: '
        '${e.ultimoEventoUber == null ? 'nenhum ainda' : _quandoCurto(e.ultimoEventoUber!, agora)}; '
        '99: ${e.ultimoEvento99 == null ? 'nenhum ainda' : _quandoCurto(e.ultimoEvento99!, agora)}.',
  ];
  linhas.add(
    'Janelas lidas: principal ${e.contJanelasApp}, '
    'overlay ${e.contJanelasOverlay}. Fases reconhecidas: '
    'aceita ${e.contFaseAceita}, andamento '
    '${e.contFaseAndamento}, encerrada ${e.contFaseEncerrada}, '
    'espera ${e.contFaseEspera}, oferta ${e.contFaseOferta}, '
    'fraca (km/h/gravação) '
    '${e.contFaseFraca}, sem fase ${e.contFaseSem}. '
    'Valor capturado do card: ${e.contValorCard} corrida(s). '
    'Valor lido da tela: ${e.contValorTela} corrida(s)'
    '${e.lerTelaLigado ? '' : ' (leitura pela tela desligada)'}.',
  );
  linhas.add(
    'Cards de oferta vistos: ${e.contOfertaVista} '
    '(exclusiva ${e.contOfertaExclusiva}, radar '
    '${e.contOfertaRadar}, lista 99 ${e.contOfertaLista}, '
    'agendada ${e.contOfertaAgendada}; '
    'valor na árvore ${e.contOfertaArvore}, OCR disparado '
    '${e.contOfertaOcr}, OCR com valor ${e.contOfertaOcrValor}, '
    'sem captura ${e.contOfertaSemCaptura})'
    '${e.ofertaMotivo.isEmpty ? '' : ' — último destino: ${e.ofertaMotivo}${e.ofertaMotivoEm == null ? '' : ' ${_quandoCurto(e.ofertaMotivoEm!, agora)}'}'}.',
  );
  if (e.diagCobertura.isNotEmpty) {
    linhas.add('Depurador: ${e.diagCobertura}.');
  }
  if (e.contadoresDeltaVersao.isNotEmpty) {
    linhas.add('Contadores por versão: ${e.contadoresDeltaVersao}');
  }
  if (e.placarFalhasTexto.isNotEmpty) linhas.add(e.placarFalhasTexto);
  if (e.watchdogLinhaTempo.isNotEmpty) linhas.add(e.watchdogLinhaTempo);
  if (e.truncamentoDiagnostico.isNotEmpty) {
    linhas.add(e.truncamentoDiagnostico);
  }
  linhas.add(
    e.ultimoSinalForte.isEmpty
        ? 'Último sinal forte de corrida: nenhum ainda — se você '
              'rodou, a tela de aceite/fim não está chegando ao leitor.'
        : 'Último sinal forte: ${e.ultimoSinalForte}'
              '${e.ultimoSinalForteEm == null ? '' : ' — ${_quandoCurto(e.ultimoSinalForteEm!, agora)}'}.',
  );
  if (e.descarteMotivo.isNotEmpty) {
    linhas.add(
      'Último descarte: ${rotuloDescarte(e.descarteMotivo)}'
      '${e.descartePacote.isEmpty ? '' : ' [${e.descartePacote}]'}'
      '${e.descarteQuando == null ? '' : ' — ${_quandoCurto(e.descarteQuando!, agora)}'}.',
    );
  }
  if (e.morteMotivo.isNotEmpty) {
    linhas.add(
      'Última queda do serviço: ${e.morteMotivo}'
      '${e.morteQuando == null ? '' : ' — ${_quandoCurto(e.morteQuando!, agora)}'}.',
    );
  }
  if (e.ultimoErro.isNotEmpty) {
    linhas.add(
      'Último erro: ${e.ultimoErro}'
      '${e.ultimoErroQuando == null ? '' : ' — ${_quandoCurto(e.ultimoErroQuando!, agora)}'}.',
    );
  }
  return linhas.join('\n');
}

/// v70 marca d'água de versão (Marcus 26/12 20:12): cada
/// linha de diagnóstico nasce etiquetada com a versão vigente
/// na CAPTURA — "(v70 • 1.64.0) ...". Buffer que atravessa
/// atualização sai separado por versão de origem, cada uma
/// na sua seção; linha sem marca é anterior à v70 e diz isso,
/// sem inventar versão. Feedback antigo já gerado não ganha
/// carimbo retroativo.
String agruparDiagnosticoPorVersao(String log) {
  final secoes = <String, List<String>>{};
  final ordem = <String>[];
  final re = RegExp(r'^\(v(\d+) • ([0-9.]+)\)\s*');
  for (final linha in log.split('\n')) {
    if (linha.trim().isEmpty) continue;
    final m = re.firstMatch(linha.trim());
    final chave = m == null
        ? 'sem marca de versão (anterior à v70)'
        : 'v${m.group(1)} • ${m.group(2)}';
    if (!secoes.containsKey(chave)) {
      secoes[chave] = [];
      ordem.add(chave);
    }
    secoes[chave]!.add(linha.trim());
  }
  if (secoes.isEmpty) return 'Nenhum evento registrado ainda.';
  final b = StringBuffer();
  for (final chave in ordem) {
    b.writeln('--- Diagnóstico capturado em $chave ---');
    for (final linha in secoes[chave]!) {
      b.writeln(linha);
    }
  }
  return b.toString().trim();
}

/// v70: manifesto do pacote de feedback (JSON no zip) com a
/// versão de geração — nome de arquivo e cabeçalhos carregam
/// a mesma marca.
String montarManifestoFeedback({
  required String versaoApp,
  required int versaoCodigo,
  required DateTime agora,
  required bool comImagem,
  String imagemVersaoOrigem = '',
}) => jsonEncode({
  'app': 'Controle Diário',
  'tipo': 'feedback-leitor',
  'versao': versaoApp,
  'versionCode': versaoCodigo,
  'geradoEm': agora.toIso8601String(),
  'comImagemOcr': comImagem,
  if (imagemVersaoOrigem.isNotEmpty) 'imagemVersaoOrigem': imagemVersaoOrigem,
});

/// Marcus 31/12: contadores por captureId no pacote único,
/// com o que a camada Dart já tem — transições `cap=` do log
/// mascarado e captureId das corridas recentes. Só o id
/// técnico entra: id fora do formato fechado é omitido e
/// contado, nunca ecoado (nome/endereço não têm caminho
/// para cá).
String textoContadoresPorCaptureId({
  required String logMascarado,
  required List<Corrida> corridasRecentes,
}) {
  final formato = RegExp(r'^[A-Za-z0-9._-]+$');
  final transicoes = <String, int>{};
  for (final m in RegExp(r'cap=([A-Za-z0-9._-]+)').allMatches(logMascarado)) {
    final id = m.group(1)!;
    transicoes[id] = (transicoes[id] ?? 0) + 1;
  }
  final corridas = <String, int>{};
  var semCaptureId = 0;
  var omitidos = 0;
  for (final c in corridasRecentes) {
    if (c.captureId.isEmpty) {
      semCaptureId++;
    } else if (!formato.hasMatch(c.captureId)) {
      omitidos++;
    } else {
      corridas[c.captureId] = (corridas[c.captureId] ?? 0) + 1;
    }
  }
  final ids = {...transicoes.keys, ...corridas.keys}.toList()
    ..sort((a, b) {
      final totalA = (transicoes[a] ?? 0) + (corridas[a] ?? 0);
      final totalB = (transicoes[b] ?? 0) + (corridas[b] ?? 0);
      final porTotal = totalB.compareTo(totalA);
      return porTotal != 0 ? porTotal : a.compareTo(b);
    });
  if (ids.isEmpty) {
    return 'Nenhum captureId disponível neste pacote '
        '(nada inventado).'
        '${semCaptureId > 0 ? ' Corridas recentes sem captureId: $semCaptureId.' : ''}'
        '${omitidos > 0 ? ' Ids fora do formato omitidos: $omitidos.' : ''}';
  }
  const maximo = 50;
  final linhas = <String>[
    '${ids.length} captureId(s): transições no log + '
        'corridas recentes por captura.',
    for (final id in ids.take(maximo))
      '- $id: ${transicoes[id] ?? 0} transição(ões) no log, '
          '${corridas[id] ?? 0} corrida(s) recente(s)',
    if (ids.length > maximo)
      '… e mais ${ids.length - maximo} captureId(s) fora '
          'desta lista (corte declarado).',
    if (semCaptureId > 0)
      'Corridas recentes sem captureId: $semCaptureId.',
    if (omitidos > 0)
      'Ids fora do formato omitidos: $omitidos.',
  ];
  return linhas.join('\n');
}

/// Pacote de feedback de um toque (Marcus 31/12): base do
/// pacote único automático — diagnóstico mascarado +
/// contadores (inclusive por captureId) + corridas recentes,
/// sem nome de passageiro nem endereço completo no registro.
/// As telas coletadas e a imagem entram em
/// [montarPacoteFeedbackCompleto], só neste envio.
String montarPacoteFeedback({
  required String versaoApp,
  int versaoCodigo = 0,
  required EstadoLeitor estado,
  required List<Corrida> corridasRecentes,
  required String logMascarado,
  required DateTime agora,
}) {
  final marca = versaoCodigo > 0
      ? '(v$versaoCodigo${versaoApp.isEmpty ? '' : ' • $versaoApp'})'
      : (versaoApp.isEmpty ? '(versão desconhecida)' : '($versaoApp)');
  final b = StringBuffer()
    ..writeln('Controle — feedback do leitor de corridas $marca')
    ..writeln(
      'Marca d\'água de versão: pacote gerado em $marca, '
      'em ${agora.toIso8601String()}. Cada registro abaixo '
      'carrega a versão em que foi capturado.',
    )
    ..writeln(
      'Diagnóstico sem nome de passageiro nem endereço completo; '
      'a última imagem coletada pelo OCR, quando recente, vai '
      'anexada neste pacote por decisão do motorista.',
    )
    ..writeln()
    ..writeln('== Contadores e cobertura ==')
    ..writeln(textoContadores(estado, agora))
    ..writeln()
    ..writeln('== Contadores por captureId ==')
    ..writeln(
      textoContadoresPorCaptureId(
        logMascarado: logMascarado,
        corridasRecentes: corridasRecentes,
      ),
    )
    ..writeln()
    // v71 placar por sigla separado por versão de captura +
    // linha do tempo do vigia: a prova de rua sai fatiada.
    ..writeln('== Falhas por camada e vigia (v71) ==')
    ..writeln(
      estado.placarFalhasTexto.isNotEmpty
          ? estado.placarFalhasTexto
          : textoPlacarFalhas(logMascarado, versaoCodigo),
    )
    ..writeln(
      estado.watchdogLinhaTempo.isEmpty
          ? 'Watchdog: nenhum episódio de queda registrado.'
          : estado.watchdogLinhaTempo,
    )
    ..writeln(
      estado.truncamentoDiagnostico.isEmpty
          ? 'Truncamento: nenhum teto de armazenamento foi '
                'atingido neste pacote.'
          : estado.truncamentoDiagnostico,
    )
    ..writeln()
    ..writeln('== Ciclos de leitura (rastreio) ==')
    ..writeln(resumoCiclos(logMascarado))
    ..writeln()
    ..writeln('== Corridas automáticas recentes ==');
  if (corridasRecentes.isEmpty) {
    b.writeln('Nenhuma corrida automática registrada ainda.');
  }
  for (final c in corridasRecentes.take(10)) {
    final km = c.kmIda + c.kmDestino;
    b.writeln(
      '- ${c.data} ${c.hora} ${c.origem}'
      '${c.categoria.isEmpty ? '' : ' ${c.categoria}'}: '
      '${c.valor > 0 ? _brl(c.valor) : 'valor pendente'}'
      '${km > 0 ? ', ${rotuloKmPernas(c.kmIda, c.kmDestino)}' : ''}'
      '${c.tempoMin > 0 ? ', ${c.tempoMin} min' : ''}'
      ', status ${c.status}'
      '${c.reajusteAConfirmar ? ', reajuste a confirmar' : ''}'
      '${c.valorLidoDaTela ? ', valor lido da tela' : ''}'
      '${c.bairroDestino.isEmpty ? '' : ', destino ${c.bairroDestino}/${c.cidadeDestino}'}'
      '${RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(c.captureId) ? ', cap=${c.captureId}' : ''}',
    );
  }
  b
    ..writeln()
    ..writeln('== Diagnóstico mascarado (separado por versão) ==')
    ..writeln(agruparDiagnosticoPorVersao(logMascarado));
  return b.toString();
}

/// Marcus 30/12 13:43: "Tem que ir tudo num botão só".
/// Pacote completo do botão Enviar feedback (31/12: coleta
/// de telas sempre ativa, sem interruptor): diagnóstico
/// mascarado (base, com contadores por captureId) + telas
/// coletadas neste aparelho + última imagem OCR recente em
/// base64. A caixa central
/// aceita texto até 200.000 caracteres (RLS do Supabase):
/// o depurador entra pela cauda (mais recente) e qualquer
/// corte é declarado com tamanhos — nada some em silêncio.
/// Imagem já vem reduzida do nativo para caber; se mesmo
/// assim não couber, ela é declarada fora, nunca cortada
/// no meio (base64 quebrado não serve).
const int limitePacoteFeedbackCentral = 195000;

String montarPacoteFeedbackCompleto({
  required String pacoteBase,
  required bool depuradorLigado,
  required String logDepurador,
  String imagemBase64 = '',
  int limite = limitePacoteFeedbackCentral,
}) {
  // Auditoria 30/12: base maior que o limite era cortada no
  // fim em silêncio, podendo partir o base64. Base trunca
  // declarado, reservando as seções seguintes.
  var base = pacoteBase.trimRight();
  final reservaSecoes = 700 + imagemBase64.length;
  if (base.length + reservaSecoes > limite) {
    final corte = limite - reservaSecoes;
    final mantido = corte > 0 ? base.substring(0, corte) : '';
    base =
        '$mantido\n[Diagnóstico truncado: ${mantido.length} de '
        '${pacoteBase.trimRight().length} caracteres.]';
  }
  final b = StringBuffer(base);
  b.writeln();
  b.writeln();
  b.writeln(
    '== Telas coletadas neste aparelho (coleta sempre ativa) ==',
  );
  if (!depuradorLigado) {
    b.writeln(
      'Depurador desligado neste aparelho (estado antigo, '
      'anterior à coleta sempre ativa): nenhuma tela '
      'coletada para enviar.',
    );
  } else if (logDepurador.trim().isEmpty) {
    b.writeln(
      'Coleta de telas ativa, mas nenhuma tela registrada ainda.',
    );
  } else {
    // Reserva para a seção da imagem (cabeçalho + base64).
    final reservaImagem = imagemBase64.isEmpty
        ? 200
        : imagemBase64.length + 300;
    final cabecalho =
        'Telas como coletadas neste aparelho, enviadas só '
        'neste toque do motorista.\n';
    final disponivel = limite - b.length - reservaImagem - cabecalho.length;
    if (disponivel <= 0) {
      b.writeln(
        'Telas de ${logDepurador.length} caracteres NÃO '
        'couberam no limite da caixa central junto do '
        'diagnóstico (corte declarado; o zeramento pós-envio '
        'apaga o restante neste aparelho).',
      );
    } else if (logDepurador.length <= disponivel) {
      b.write(cabecalho);
      b.write(logDepurador.trimRight());
      b.writeln();
    } else {
      final cauda = logDepurador.substring(logDepurador.length - disponivel);
      b.writeln(
        'Dump truncado pela cauda: ${cauda.length} de '
        '${logDepurador.length} caracteres (os mais recentes); '
        'o começo ficou no aparelho.',
      );
      b.write(cabecalho);
      b.write(cauda.trimRight());
      b.writeln();
    }
  }
  b.writeln();
  b.writeln('== Última imagem OCR (botão único) ==');
  if (imagemBase64.isEmpty) {
    b.writeln('Nenhuma imagem recente (≤30 min) para enviar.');
  } else if (b.length + imagemBase64.length + 120 > limite) {
    b.writeln(
      'Imagem de ${imagemBase64.length} caracteres em base64 '
      'NÃO coube no limite da caixa central (declarada fora '
      'deste pacote).',
    );
  } else {
    b.writeln('JPEG reduzido em base64 (decodificar a linha abaixo):');
    b.writeln(imagemBase64);
  }
  final texto = b.toString().trimRight();
  return texto.length <= limite ? texto : texto.substring(0, limite);
}

/// Interpreta o mapa nativo do estado; campo ausente = padrão
/// ligado (estado inicial não depende de religar na mão).
EstadoLeitor estadoLeitorDeMapa(Map<String, dynamic>? m) {
  DateTime? deMs(String chave) {
    final ms = (m?[chave] as num?)?.toInt() ?? 0;
    return ms > 0 ? DateTime.fromMillisecondsSinceEpoch(ms) : null;
  }

  int cont(String chave) => (m?[chave] as num?)?.toInt() ?? 0;
  final ativo = m?['servicoAtivo'] as bool? ?? false;
  return EstadoLeitor(
    servicoAtivo: ativo,
    // Mapa antigo sem o campo: assume conectado se habilitado.
    servicoConectado: m?['servicoConectado'] as bool? ?? ativo,
    servicoVinculado: m?['servicoVinculado'] as bool?,
    monitoramentoLigado: m?['monitoramentoLigado'] as bool? ?? true,
    depuradorLigado: m?['depuradorLigado'] as bool? ?? false,
    ultimoEvento: deMs('ultimoEventoMs'),
    ultimoEventoApp:
        appDoPacote(m?['ultimoEventoPacote'] as String? ?? '') ?? '',
    contEventos: cont('contEventos'),
    contUber: cont('contUber'),
    cont99: cont('cont99'),
    contOutros: cont('contOutros'),
    contDumps: cont('contDumps'),
    descarteMotivo: m?['descarteMotivo'] as String? ?? '',
    descarteQuando: deMs('descarteMs'),
    descartePacote: m?['descartePacote'] as String? ?? '',
    ultimoErro: m?['ultimoErro'] as String? ?? '',
    ultimoErroQuando: deMs('ultimoErroMs'),
    heartbeat: deMs('heartbeatMs'),
    conectadoEm: deMs('conectadoMs'),
    ultimoEventoUber: deMs('ultimoEventoUberMs'),
    ultimoEvento99: deMs('ultimoEvento99Ms'),
    morteMotivo: m?['morteMotivo'] as String? ?? '',
    morteQuando: deMs('morteMs'),
    bateriaSemRestricoes: m?['bateriaSemRestricoes'] as bool? ?? false,
    monitoramentoAlteradoEm: deMs('monitoramentoAlteradoMs'),
    monitoramentoOrigem: m?['monitoramentoOrigem'] as String? ?? '',
    contJanelasApp: cont('contJanelasApp'),
    contJanelasOverlay: cont('contJanelasOverlay'),
    contFaseAceita: cont('contFaseAceita'),
    contFaseAndamento: cont('contFaseAndamento'),
    contFaseEncerrada: cont('contFaseEncerrada'),
    contFaseEspera: cont('contFaseEspera'),
    contFaseFraca: cont('contFaseFraca'),
    contFaseSem: cont('contFaseSem'),
    ultimoSinalForte: m?['ultimoSinalForte'] as String? ?? '',
    ultimoSinalForteEm: deMs('ultimoSinalForteMs'),
    contValorCard: cont('contValorCard'),
    lerTelaLigado: m?['lerTelaLigado'] as bool? ?? true,
    contValorTela: cont('contValorTela'),
    contFaseOferta: cont('contFaseOferta'),
    contOfertaVista: cont('contOfertaVista'),
    contOfertaArvore: cont('contOfertaArvore'),
    contOfertaOcr: cont('contOfertaOcr'),
    contOfertaOcrValor: cont('contOfertaOcrValor'),
    contOfertaSemCaptura: cont('contOfertaSemCaptura'),
    ofertaMotivo: m?['ofertaMotivo'] as String? ?? '',
    diagCobertura: m?['diagCobertura'] as String? ?? '',
    ofertaMotivoEm: deMs('ofertaMotivoMs'),
    contOfertaExclusiva: cont('contOfertaExclusiva'),
    contOfertaRadar: cont('contOfertaRadar'),
    contOfertaLista: cont('contOfertaLista'),
    contOfertaAgendada: cont('contOfertaAgendada'),
    versaoEtiqueta: m?['versaoEtiqueta'] as String? ?? '',
    contadoresDeltaVersao: m?['contadoresDeltaVersao'] as String? ?? '',
    watchdogLinhaTempo: m?['watchdogLinhaTempo'] as String? ?? '',
    placarFalhasTexto: m?['placarFalhasTexto'] as String? ?? '',
    truncamentoDiagnostico: m?['truncamentoDiagnostico'] as String? ?? '',
  );
}

/// Sinal de vida em texto simples (Conta): distingue "ativo mas
/// sem tela nova" de "serviço morto" e de "desligado por você".
String textoSinalVida(EstadoLeitor estado, DateTime agora) {
  final ultimo = estado.ultimoEvento;
  final detalheUltimo = ultimo == null
      ? ''
      : ' Último evento de corrida: ${_quandoCurto(ultimo, agora)}'
            '${estado.ultimoEventoApp.isEmpty ? '' : ' (${estado.ultimoEventoApp})'}.';
  if (!estado.servicoAtivo) {
    return 'Serviço desligado nas configurações de acessibilidade '
        'do Android — nenhuma tela é lida.$detalheUltimo';
  }
  if (!estado.monitoramentoLigado) {
    // v30: desligado por escolha é outra coisa que serviço sem
    // sinal. Diz quem/quando, se houver registro; sem registro
    // (estado vindo de versão anterior), diz isso sem inventar.
    final quando = estado.monitoramentoAlteradoEm;
    final origem = switch (estado.monitoramentoOrigem) {
      'notificacao' => ' pela ação da notificação',
      'app' => ' aqui no app',
      _ => '',
    };
    final registro = quando == null
        ? ' Sem registro de quando foi desligado (estado de '
              'versão anterior).'
        : ' Desligado por você ${_quandoCurto(quando, agora)}'
              '$origem.';
    final sinal = estado.habilitadoSemSinal(agora)
        ? ' O serviço também está sem sinal agora.'
        : ' O serviço está conectado; religar aqui volta na hora.';
    return 'Monitoramento desligado — nenhuma tela está sendo '
        'lida (a permissão do Android continua concedida).'
        '$registro$sinal$detalheUltimo';
  }
  if (estado.habilitadoSemSinal(agora)) {
    final sinal = estado.ultimoSinal;
    final desde = sinal == null
        ? 'sem sinal ainda nesta versão'
        : 'sem sinal desde ${_quandoCurto(sinal, agora)}';
    return 'Acessibilidade habilitada, mas o serviço está $desde '
        '— nenhuma tela está sendo lida. No Redmi/HyperOS isso '
        'costuma ser o sistema matando o app em segundo plano: '
        'libere a bateria do Controle nos botões abaixo, ligue '
        'o início automático do app e trave o Controle nos '
        'recentes. Depois religue o serviço uma vez no botão '
        '"Religar leitor" (abre a acessibilidade): Controle '
        'Diário — registro de corrida, desligar e ligar. '
        'Não force a parada do app. O vigia do leitor confere '
        'o sinal em segundo plano e avisa se ele parar de novo '
        '— nenhuma corrida some em silêncio.$detalheUltimo';
  }
  if (ultimo == null) {
    return 'Serviço conectado e recebendo sinal, mas nenhum '
        'evento Uber/99 ainda. Abra a Uber ou a 99: os '
        'contadores abaixo mostram o que chegou.';
  }
  return 'Monitoramento ligado e serviço conectado e '
      'recebendo.$detalheUltimo';
}

/// Interpreta o resultado nativo de compartilhar/salvar o log
/// (v27): sucesso traz arquivo/caminho e tamanho; falha traz o
/// erro, nunca silêncio.
({bool ok, String detalhe}) resultadoCompartilharDeMapa(
  Map<String, dynamic>? m,
) {
  if (m == null) return (ok: false, detalhe: 'sem resposta do Android');
  final ok = m['ok'] as bool? ?? false;
  if (!ok) {
    return (ok: false, detalhe: m['erro'] as String? ?? 'erro desconhecido');
  }
  final onde = (m['caminho'] as String?) ?? (m['arquivo'] as String?) ?? '';
  final bytes = (m['bytes'] as num?)?.toInt() ?? 0;
  final tamanho = bytes > 0 ? ' (${(bytes / 1024).toStringAsFixed(0)} KB)' : '';
  return (ok: true, detalhe: '$onde$tamanho');
}

/// v75 (Marcus 28/12): bairro/cidade vieram do endereço
/// completo da tela, usado no processo e descartado — só
/// bairro/cidade/UF são gravados. Quando o card não trouxe a
/// UF, completa pelo sistema de busca do Orçamento (Photon/
/// OSM), consultando só "bairro, cidade" (nunca endereço).
/// Best-effort: sem rede ou sem casamento forte, fica como
/// está; nunca bloqueia nem atrasa o registro além da busca.
Future<Corrida> completarUfLocais(
  Corrida c, {
  Future<List<dynamic>> Function(String)? buscar,
}) async {
  Future<String> ufDe(String bairro, String cidade) async {
    if (bairro.isEmpty || cidade.isEmpty) return '';
    try {
      final sugestoes = buscar != null
          ? await buscar('$bairro, $cidade')
          : await buscarSugestoes('$bairro, $cidade');
      for (final s in sugestoes) {
        final cidadeUf = (s.cidadeUf as String).trim();
        final distrito = (s.distrito as String).trim();
        final m = RegExp(r'^(.+?)\s*-\s*([A-Z]{2})$').firstMatch(cidadeUf);
        if (m == null) continue;
        final cidadeAchada = _norm(m.group(1)!.trim());
        final bairroCasa =
            distrito.isNotEmpty && _norm(distrito) == _norm(bairro);
        if (cidadeAchada == _norm(cidade) && bairroCasa) {
          return m.group(2)!;
        }
      }
    } catch (_) {
      // Sem rede/Photon fora: UF fica vazia, registro segue.
    }
    return '';
  }

  var ufEmbarque = c.ufEmbarque;
  var ufDestino = c.ufDestino;
  if (ufEmbarque.isEmpty) {
    ufEmbarque = await ufDe(c.bairroEmbarque, c.cidadeEmbarque);
  }
  if (ufDestino.isEmpty) {
    ufDestino = await ufDe(c.bairroDestino, c.cidadeDestino);
  }
  if (ufEmbarque == c.ufEmbarque && ufDestino == c.ufDestino) return c;
  return c.copiarCom(ufEmbarque: ufEmbarque, ufDestino: ufDestino);
}

/// Ponte com o serviço de acessibilidade nativo. A fila de eventos
/// fica no aparelho (SharedPreferences) até o app abrir/voltar ao
/// primeiro plano e processar; nada sai do aparelho por aqui.
class ServicoLeituraCorrida {
  static const _channel = MethodChannel(
    'br.com.marcusaben.controle/leitura_corrida',
  );

  /// v78: modelo/Android para o carimbo do feedback central.
  Future<({String modelo, String android})> infoAparelho() async {
    try {
      final r = await _channel.invokeMapMethod<String, dynamic>('infoAparelho');
      return (
        modelo: r?['modelo'] as String? ?? '',
        android: r?['android'] as String? ?? '',
      );
    } catch (_) {
      return (modelo: '', android: '');
    }
  }

  Future<bool> servicoAtivo() async {
    try {
      return await _channel.invokeMethod<bool>('status') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// v23: estado completo + sincronização dos padrões nativos
  /// (monitoramento nasce ligado; depurador, desligado) e da notificação
  /// persistente. Chamar ao abrir o app e ao abrir a Conta.
  Future<EstadoLeitor> estadoLeitor() async {
    try {
      final r = await _channel.invokeMapMethod<String, dynamic>('estadoLeitor');
      return estadoLeitorDeMapa(r);
    } catch (_) {
      return const EstadoLeitor();
    }
  }

  /// Portão principal: desligado = zero leitura de tela e
  /// nenhuma notificação do leitor (nem persistente
  /// "desligado"), bolinha/semáforo somem, app quieto — com a
  /// permissão de acessibilidade intacta. Religar restaura
  /// persistente e preferências sem conceder de novo.
  /// Vale na hora.
  Future<void> zerarContadores() async {
    try {
      await _channel.invokeMethod('zerarContadores');
    } catch (_) {}
  }

  /// v44 chave da leitura do card pela tela: desligada, card
  /// sem texto na árvore volta ao valor pendente editável e
  /// nenhuma captura é feita.
  Future<void> definirLerTela(bool ligado) async {
    try {
      await _channel.invokeMethod('lerTelaDefinir', {'ligado': ligado});
    } catch (_) {}
  }

  Future<void> definirMonitoramento(bool ligado) async {
    try {
      await _channel.invokeMethod('monitoramentoDefinir', {'ligado': ligado});
    } catch (_) {}
  }

  /// v26: pede bateria sem restrições (diálogo do Android) ou
  /// abre as configurações do app — HyperOS mata o leitor em
  /// segundo plano com otimização agressiva.
  Future<void> abrirLiberacaoBateria() async {
    try {
      await _channel.invokeMethod('abrirBateria');
    } catch (_) {}
  }

  Future<void> abrirConfiguracoesApp() async {
    try {
      await _channel.invokeMethod('abrirConfiguracoesApp');
    } catch (_) {}
  }

  Future<void> abrirConfiguracoesAcessibilidade() async {
    try {
      await _channel.invokeMethod('abrirConfiguracoes');
    } catch (_) {}
  }

  Future<String> logDiagnostico() async {
    try {
      return await _channel.invokeMethod<String>('log') ?? '';
    } catch (_) {
      return '';
    }
  }

  /// v22 depurador de tela temporário: interruptor (padrão
  /// desligado, opt-in — auditoria v84) e quantos dumps estão no arquivo de
  /// log local.
  Future<({bool ligado, int quantidade, String erroLeitura})>
  diagnosticoDetalhadoStatus() async {
    try {
      final r = await _channel.invokeMapMethod<String, dynamic>('diagStatus');
      return (
        ligado: r?['ligado'] as bool? ?? false,
        quantidade: (r?['quantidade'] as num?)?.toInt() ?? 0,
        erroLeitura: r?['erroLeitura'] as String? ?? '',
      );
    } catch (e) {
      return (ligado: false, quantidade: 0, erroLeitura: '$e');
    }
  }

  /// Liga/desliga o depurador. Desligar impede novos registros;
  /// apagar o log existente é escolha separada
  /// ([limparDiagnosticoDetalhado]).
  Future<void> definirDiagnosticoDetalhado(bool ligado) async {
    try {
      await _channel.invokeMethod('diagDefinir', {'ligado': ligado});
    } catch (_) {}
  }

  Future<void> limparDiagnosticoDetalhado() async {
    try {
      await _channel.invokeMethod('diagLimpar');
    } catch (_) {}
  }

  /// Dump do log como está, SEM máscara (autorização expressa
  /// do Marcus para o depurador temporário). Só sai do aparelho
  /// se ele compartilhar manualmente.
  Future<String> textoDiagnosticoDetalhado() async {
    try {
      return await _channel.invokeMethod<String>('diagTexto') ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> compartilharLog(String texto) async {
    try {
      await _channel.invokeMethod('compartilharLog', {'texto': texto});
    } catch (_) {}
  }

  /// v65: feedback direto, sem prévia — pacote com texto +
  /// última imagem do OCR (local/temporária, apagada após
  /// montar o envio). Só sai do aparelho neste toque.
  Future<({bool ok, bool comImagem, String detalhe})> compartilharFeedback(
    String texto,
  ) async {
    try {
      final r = await _channel.invokeMapMethod<String, dynamic>(
        'compartilharFeedback',
        {'texto': texto},
      );
      return (
        ok: r?['ok'] as bool? ?? false,
        comImagem: r?['comImagem'] as bool? ?? false,
        detalhe: r?['erro'] as String? ?? '',
      );
    } catch (e) {
      return (ok: false, comImagem: false, detalhe: '$e');
    }
  }

  /// v27: compartilha o dump do depurador como ANEXO zip via
  /// FileProvider. Antes o dump inteiro (até 2 MB) ia como
  /// texto no intent, estourava o limite do Android e nada
  /// acontecia. Devolve (ok, detalhe) — erro nunca silencioso.
  Future<({bool ok, String detalhe})> compartilharLogDepurador() async {
    try {
      final r = await _channel.invokeMapMethod<String, dynamic>(
        'compartilharLogDepurador',
      );
      return resultadoCompartilharDeMapa(r);
    } catch (e) {
      return (ok: false, detalhe: '$e');
    }
  }

  /// Botão único (Marcus 30/12): última imagem OCR recente
  /// reduzida em base64 para caber na caixa central, sem
  /// apagar a origem — apaga só após o envio confirmar
  /// ([apagarImagemFeedback]). Vazio sem imagem recente.
  Future<String> imagemFeedbackBase64() async {
    try {
      final r = await _channel.invokeMapMethod<String, dynamic>(
        'imagemFeedback',
      );
      return r?['base64'] as String? ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> apagarImagemFeedback() async {
    try {
      await _channel.invokeMethod('apagarImagemFeedback');
    } catch (_) {}
  }

  /// Marcus 31/12: 10 s depois do feedback enviado com
  /// sucesso, zera TODOS os logs locais — diagnóstico
  /// mascarado (`logLimpar`, método nativo da frente
  /// Android), telas coletadas, contadores e imagem OCR —
  /// e religa a coleta, que recomeça do zero. Só é chamado
  /// após envio confirmado; falha de envio não zera nada.
  Future<void> zerarLogsLocaisFeedback() async {
    try {
      await _channel.invokeMethod('logLimpar');
    } catch (_) {}
    await limparDiagnosticoDetalhado();
    await zerarContadores();
    await apagarImagemFeedback();
    await definirDiagnosticoDetalhado(true);
  }

  /// v27 alternativa manual: salva o zip em Downloads e
  /// devolve o caminho exato para anexar na mão.
  Future<({bool ok, String detalhe})> salvarLogDownloads() async {
    try {
      final r = await _channel.invokeMapMethod<String, dynamic>(
        'salvarLogDownloads',
      );
      return resultadoCompartilharDeMapa(r);
    } catch (e) {
      return (ok: false, detalhe: '$e');
    }
  }

  /// v82: abre Configurações > Notificações do app — caminho
  /// quando a permissão foi negada de vez e o diálogo do
  /// Android não aparece mais.
  Future<void> abrirConfigNotificacoes() async {
    try {
      await _channel.invokeMethod('abrirConfigNotificacoes');
    } catch (_) {}
  }

  /// v82: pode-postar de verdade — permissão concedida E
  /// notificações do app ligadas E canal da persistente fora
  /// de "desligado". Qualquer um fora, o Android descarta a
  /// notificação em silêncio.
  Future<bool> permissaoNotificacao() async {
    try {
      return await _channel.invokeMethod<bool>('permissaoNotificacao') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Sincroniza padrões e reflete o estado: ligado, a
  /// persistente aparece; desligado, nenhuma notificação do
  /// leitor aparece. Devolve se a acessibilidade está
  /// concedida.
  Future<bool> sincronizarPersistente() async {
    try {
      return await _channel.invokeMethod<bool>('sincronizarPersistente') ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// App foi aberto pelo toque numa notificação do leitor?
  Future<bool> abriuPeloLeitor() async {
    try {
      return await _channel.invokeMethod<bool>('abriuPeloLeitor') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Aviso dispensável "Corrida anotada" (mesmo id do aviso nativo
  /// da rua: atualiza em vez de duplicar).
  Future<void> notificarAnotada(Corrida c, {bool teste = false}) =>
      _notificarTextoAnotada(
        textoCorridaAnotada(c),
        aprovadas: [c],
        teste: teste,
      );

  Future<void> _notificarTextoAnotada(
    String texto, {
    List<Corrida> aprovadas = const [],
    bool teste = false,
  }) async {
    try {
      await _channel.invokeMethod('notificarAnotada', {
        'titulo': 'Corrida anotada',
        'texto': texto,
        'teste': teste,
        // Decisão do motor Dart: nativo só posta consumindo
        // captureId/cycleId/aceiteMs aprovados aqui.
        'decisoes': [
          for (final c in aprovadas)
            {
              'captureId': c.captureId,
              'cycleId': c.cycleId,
              'aceiteMs': c.inicioMs,
            },
        ],
      });
    } catch (_) {}
  }

  Future<void> _atualizarResumo(ControleRepository repo) async {
    try {
      final todas = await repo.listarTodasCorridas();
      await _channel.invokeMethod('atualizarResumo', {
        'texto': resumoLeitorCurto(todas, DateTime.now()),
      });
    } catch (_) {}
  }

  static const _storageChannel = MethodChannel(
    'br.com.marcusaben.controle/storage',
  );
  static const _kCardsPendentes = 'cards_pendentes_v40';
  // Decisões persistentes sem PII (hash+ids+decisão).
  static const _kTombstones = 'tombstones_decisao_v1';

  Future<Map<String, CardPendente>> _carregarCardsPendentes() async {
    // Falha de leitura nao significa fila vazia. Se devolvermos {},
    // o lote seguinte pode sobrescrever cards validos ainda pendentes.
    // Propagar o erro impede confirmar o lote nativo e preserva a fila.
    final raw = await _storageChannel.invokeMethod<String>('get', {
      'key': _kCardsPendentes,
    });
    if (raw == null || raw.isEmpty) return {};
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Formato invalido em cards_pendentes_v40');
    }
    return decoded.map((k, v) {
      if (v is! Map<String, dynamic>) {
        throw FormatException('Card pendente invalido: $k');
      }
      return MapEntry(k, CardPendente.fromJson(v));
    });
  }

  Future<List<TombstoneDecisao>> _carregarTombstones() async {
    final raw = await _storageChannel.invokeMethod<String>('get', {
      'key': _kTombstones,
    });
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List<dynamic>) {
      throw const FormatException('Formato invalido em tombstones_decisao_v1');
    }
    final agoraMs = DateTime.now().millisecondsSinceEpoch;
    return [
      for (final v in decoded)
        if (v is Map<String, dynamic>) TombstoneDecisao.fromJson(v),
    ].where((t) => t.vivoEm(agoraMs)).toList();
  }

  Future<void> _salvarTombstones(List<TombstoneDecisao> tombstones) async {
    await _storageChannel.invokeMethod('set', {
      'key': _kTombstones,
      'value': jsonEncode([for (final t in tombstones) t.toJson()]),
    });
  }

  Future<void> _salvarCardsPendentes(Map<String, CardPendente> cards) async {
    // v72 (item 2): sem engolir erro — se o card pendente não
    // gravar, o lote não é confirmado e volta pra reprocessar.
    await _storageChannel.invokeMethod('set', {
      'key': _kCardsPendentes,
      'value': jsonEncode(cards.map((k, v) => MapEntry(k, v.toJson()))),
    });
  }

  /// v72 (análise 27/12, item 3): um único processamento em
  /// andamento, reaproveitado por todos os chamadores (abertura,
  /// voltar ao app, Conta). Chamadas simultâneas esperam o
  /// mesmo Future — nunca dois processamentos sobrepostos
  /// lendo/alterando/regravando as mesmas listas.
  static Future<ResultadoLeitura>? _processamentoEmAndamento;

  Future<ResultadoLeitura> processarFilaDetalhado(ControleRepository repo) {
    final emAndamento = _processamentoEmAndamento;
    if (emAndamento != null) return emAndamento;
    late final Future<ResultadoLeitura> futuro;
    futuro = _processarFilaDetalhadoInterno(repo).whenComplete(() {
      if (identical(_processamentoEmAndamento, futuro)) {
        _processamentoEmAndamento = null;
      }
    });
    _processamentoEmAndamento = futuro;
    return futuro;
  }

  /// Espia a fila nativa (sem apagar), processa, grava e só
  /// então confirma o lote (v72, item 2). Atualiza a
  /// persistente e avisa as corridas novas/fechadas sem
  /// duplicar. Nunca lança.
  Future<ResultadoLeitura> _processarFilaDetalhadoInterno(
    ControleRepository repo,
  ) async {
    var versaoCaptura = 0;
    try {
      // v23: ao abrir/voltar ao app, sincroniza preferências
      // nativas (padrões + persistente) com o que a UI mostra.
      final estado = await estadoLeitor();
      versaoCaptura =
          int.tryParse(
            RegExp(r'v(\d+)').firstMatch(estado.versaoEtiqueta)?.group(1) ?? '',
          ) ??
          0;
      // v21 migração: limpa registro lixo já gravado ao abrir,
      // mesmo sem evento novo na fila. excluirCorrida também
      // desfaz qualquer valor que tenha entrado no bruto/km.
      final existentesAntes = await repo.listarTodasCorridas();
      for (final lixo in existentesAntes.where(ehRegistroLixo)) {
        await repo.excluirCorrida(lixo);
      }
      // v65: histórico contaminado vira conferir na abertura
      // (fora do bruto/km, editável), mesmo sem evento novo.
      for (final reparada in repararHistoricoContaminado(existentesAntes)) {
        await repo.registrarCorridaAutomatica(reparada);
        // v71 CLS: reparo de histórico já existente ganha
        // sigla (valor < R$ 2 é taxa, não corrida).
        final versaoReparo =
            int.tryParse(
              RegExp(r'v(\d+)').firstMatch(estado.versaoEtiqueta)?.group(1) ??
                  '',
            ) ??
            0;
        try {
          await _channel.invokeMethod('registrarDiagnostico', {
            'texto': FalhaEtiquetada(
              quando: DateTime.now(),
              sigla: SiglaFalha.cls,
              pkg: reparada.origem == 'Uber' ? 'uber' : '99',
              ocr: reparada.valorLidoDaTela,
              motivo: reparada.valor > 0 && reparada.valor < 2
                  ? 'reparo-valor-abaixo-de-2'
                  : 'reparo-historico-contaminado',
              assinatura: reparada.id,
            ).linha(versaoReparo),
          });
        } catch (_) {}
      }
      // v77: destrava validação presa só pela marca grudenta
      // (fechada com valor e duração compatível com o card).
      for (final destravada in destravarValidacaoCompativel(existentesAntes)) {
        await repo.registrarCorridaAutomatica(destravada);
      }
      // v39: expira rascunho preso mesmo sem evento novo.
      final (expiradas, fechadasCronometro) = expirarRascunhosPresosDetalhado(
        existentesAntes,
        DateTime.now(),
      );
      for (final expirada in expiradas) {
        await repo.registrarCorridaAutomatica(expirada);
        if (fechadasCronometro.contains(expirada.id)) {
          final versaoTimer =
              int.tryParse(
                RegExp(r'v(\d+)').firstMatch(estado.versaoEtiqueta)?.group(1) ??
                    '',
              ) ??
              0;
          try {
            await _channel.invokeMethod('registrarDiagnostico', {
              'texto': FalhaEtiquetada(
                quando: DateTime.now(),
                sigla: SiglaFalha.fch,
                pkg: expirada.origem == 'Uber' ? 'uber' : '99',
                ocr: expirada.valorLidoDaTela,
                motivo: 'fechamento-por-cronometro',
                assinatura: expirada.id,
              ).linha(versaoTimer),
            });
          } catch (_) {}
        }
      }
      // v61 (rua 26/12 08:23): drenagem em laço — evento que
      // chega DURANTE o processamento (encerrada-forte 19 s
      // depois da encerrada sem valor, com o app aberto no
      // meio) não espera a próxima abertura pra aplicar.
      // Teto de 3 drenagens por chamada; o resto fica na fila
      // pra próxima, sem travar a abertura.
      final avisaveis = <Corrida>[];
      final anotadasLote = <Corrida>[];
      var totalEventos = 0;
      var totalSemFase = 0;
      for (var drenagem = 0; drenagem < 3; drenagem++) {
        // v72 (item 2): espiar NÃO apaga. O lote só sai da fila
        // nativa no confirmarFila, depois de corridas e cards
        // gravados. Falha no meio = lote intacto pra próxima
        // abertura, e reprocessar não duplica (id determinístico
        // por evento + delta zero no repositório).
        final raw = await _channel.invokeMethod<String>('espiarFila');
        if (raw == null || raw.isEmpty || raw == '[]') break;
        final lista = jsonDecode(raw) as List<dynamic>;
        final eventos = <EventoLeitura>[];
        for (final e in lista) {
          final m = e as Map<String, dynamic>;
          eventos.add(
            EventoLeitura(
              quando: DateTime.fromMillisecondsSinceEpoch(
                (m['quando'] as num?)?.toInt() ?? 0,
              ),
              pacote: m['pacote'] as String? ?? '',
              textos: ((m['textos'] as List<dynamic>?) ?? const [])
                  .map((t) => t.toString())
                  .toList(),
              // Nativo pode carimbar a captura; sem ele o Dart
              // gera por evento (reprocesso sem captureId
              // estável depende do tombstone por identidade).
              captureId: m['captureId'] as String? ?? '',
            ),
          );
        }
        if (eventos.isEmpty) break;
        totalEventos += eventos.length;
        final existentes = await repo.listarTodasCorridas();
        final antesPorId = {for (final c in existentes) c.id: c};
        final cardsAntes = await _carregarCardsPendentes();
        final tombstonesAntes = await _carregarTombstones();
        final resultado = processarEventosLeituraDetalhado(
          existentes: existentes,
          eventos: eventos,
          cardsPendentes: cardsAntes,
          tombstonesIniciais: tombstonesAntes,
        );
        final tocadas = <Corrida>[
          for (final c in resultado.tocadas) await completarUfLocais(c),
        ];
        // v72 (item 2): corridas ANTES dos cards pendentes (a
        // ordem antiga salvava card e podia perder a corrida).
        for (final c in tocadas) {
          await repo.registrarCorridaAutomatica(c);
          // Reauditoria item 13: propaga cycleId REAL do ciclo
          // pra imagem de feedback da mesma captura; Java só
          // vincula captureId idêntico e cycleId != captureId.
          if (c.captureId.isNotEmpty &&
              c.cycleId.isNotEmpty &&
              c.cycleId != c.captureId) {
            try {
              await _channel.invokeMethod('vincularCycleIdImagem', {
                'captureId': c.captureId,
                'cycleId': c.cycleId,
              });
            } catch (_) {}
          }
        }
        await _salvarCardsPendentes(resultado.cardsPendentes);
        await _salvarTombstones(resultado.tombstones);
        // Confirma o lote: remove da fila nativa só os eventos
        // deste lote; evento que chegou durante o processamento
        // fica pra próxima drenagem.
        await _channel.invokeMethod('confirmarFila', {'eventos': raw});
        if (resultado.valoresDoCard > 0) {
          try {
            await _channel.invokeMethod('contarValorCard', {
              'quantidade': resultado.valoresDoCard,
            });
          } catch (_) {}
        }
        if (resultado.valoresLidosDaTela > 0) {
          try {
            await _channel.invokeMethod('contarValorTela', {
              'quantidade': resultado.valoresLidosDaTela,
            });
          } catch (_) {}
        }
        // v71: linhas [FALHA] entram no mesmo log mascarado,
        // carimbadas com a versão da captura (estado atual).
        final versaoFalhas =
            int.tryParse(
              RegExp(r'v(\d+)').firstMatch(estado.versaoEtiqueta)?.group(1) ??
                  '',
            ) ??
            0;
        for (final d in [
          ...resultado.avisos,
          ...resultado.divergencias,
          ...resultado.falhas.map((f) => f.linha(versaoFalhas)),
        ]) {
          try {
            await _channel.invokeMethod('registrarDiagnostico', {'texto': d});
          } catch (_) {}
        }
        final semFase = eventos
            .where((e) => interpretarTela(e.pacote, e.textos) == null)
            .length;
        totalSemFase += semFase;
        final agora = DateTime.now();
        await _channel.invokeMethod('registrarDiagnostico', {
          'texto':
              '${agora.day.toString().padLeft(2, '0')}/'
              '${agora.month.toString().padLeft(2, '0')} '
              '${_hora(agora)} parser: ${eventos.length} eventos, '
              '$semFase sem fase/oferta, ${tocadas.length} '
              'corrida(s) anotada(s)/atualizada(s)',
        });
        // v75: frescor só no heads-up — corrida velha processada
        // ao abrir o app não re-alerta (o nativo já avisou na
        // rua), mas continua "anotada" pro SnackBar do lote.
        final agoraAviso = DateTime.now();
        avisaveis.addAll(
          tocadas.where(
            (c) => deveAvisarAnotada(
              antes: antesPorId[c.id],
              depois: c,
              agora: agoraAviso,
            ),
          ),
        );
        anotadasLote.addAll(
          tocadas.where(
            (c) => deveAvisarAnotada(
              antes: antesPorId[c.id],
              depois: c,
              exigirFrescor: false,
              exigirIdentidadeAceite: false,
            ),
          ),
        );
      }
      if (totalEventos == 0) {
        await sincronizarPersistente();
        await _atualizarResumo(repo);
        return const ResultadoLeitura();
      }
      // v75: lote acumulado vira UM aviso-resumo no mesmo ID
      // (antes postava um a um e só o último ficava visível);
      // dedupe por id mantendo a versão mais recente da corrida.
      final avisaveisUnicos = <String, Corrida>{};
      for (final c in avisaveis) {
        avisaveisUnicos[c.id] = c;
      }
      final loteAviso = avisaveisUnicos.values.toList();
      final anotadasUnicas = <String, Corrida>{};
      for (final c in anotadasLote) {
        anotadasUnicas[c.id] = c;
      }
      if (estado.monitoramentoLigado && loteAviso.isNotEmpty) {
        await _notificarTextoAnotada(
          textoResumoAvisos(loteAviso),
          aprovadas: loteAviso,
        );
      }
      await _atualizarResumo(repo);
      return ResultadoLeitura(
        anotadas: anotadasUnicas.values.toList(),
        eventos: totalEventos,
        semFase: totalSemFase,
      );
    } catch (_) {
      // v72 (item 2): erro não some mais em silêncio — entra no
      // diagnóstico com sigla ENT/motivo fechado, sem PII (só
      // sigla, motivo e hash). O lote não confirmado continua
      // na fila nativa pra reprocessar.
      try {
        await _channel.invokeMethod('registrarDiagnostico', {
          'texto': FalhaEtiquetada(
            quando: DateTime.now(),
            sigla: SiglaFalha.ent,
            pkg: '99',
            ocr: false,
            motivo: 'erro-interno',
            assinatura: 'processar-fila',
          ).linha(versaoCaptura),
        });
      } catch (_) {}
      return const ResultadoLeitura();
    }
  }

  /// Compatível com as chamadas existentes.
  Future<int> processarFila(ControleRepository repo) async =>
      (await processarFilaDetalhado(repo)).anotadas.length;
}
