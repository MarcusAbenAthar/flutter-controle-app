class Lancamento {
  final String data; // yyyy-MM-dd
  // Nomes internos/chaves preservados por compatibilidade (banco,
  // Firestore e backup): bruto = ganho nos apps (Uber/99),
  // bonus = particular/bônus, outros = outras despesas.
  final double bruto;
  final double km;
  final double combustivel;
  final double alimentacao;
  final double outros;
  final double bonus;

  /// v29: dia reconstruído pelo importador retroativo
  /// ('Uber'), ou '' em lançamento manual/voz/leitor. Dia
  /// importado não tem km (o PDF semanal não traz), então fica
  /// fora do R$/km até o motorista lançar um km.
  final String origemImportada;

  /// v79: km lançado à mão (fechamento/edição do dia). Com a
  /// marca, a soma automática das corridas nunca sobrescreve
  /// o km do dia em silêncio — antes a heurística revertia
  /// km manual <= soma dos cards na corrida seguinte.
  final bool kmManual;

  const Lancamento({
    required this.data,
    this.bruto = 0,
    this.km = 0,
    this.combustivel = 0,
    this.alimentacao = 0,
    this.outros = 0,
    this.bonus = 0,
    this.origemImportada = '',
    this.kmManual = false,
  });

  Lancamento copyWith({
    double? bruto,
    double? km,
    double? combustivel,
    double? alimentacao,
    double? outros,
    double? bonus,
    String? origemImportada,
    bool? kmManual,
  }) => Lancamento(
    data: data,
    bruto: bruto ?? this.bruto,
    km: km ?? this.km,
    combustivel: combustivel ?? this.combustivel,
    alimentacao: alimentacao ?? this.alimentacao,
    outros: outros ?? this.outros,
    bonus: bonus ?? this.bonus,
    origemImportada: origemImportada ?? this.origemImportada,
    kmManual: kmManual ?? this.kmManual,
  );

  /// Ganhos totais (apps + particular/bônus): entra no líquido/meta.
  double get totalBruto => bruto + bonus;
  double get gasto => combustivel + alimentacao + outros;
  double get liquido => totalBruto - gasto;

  /// Legado: ganho nos apps ÷ km do dia. O km do dia mistura
  /// o particular, então este número subestima o R$/km dos
  /// apps em dia com particular (30/12: R$ 0,29 em vez de
  /// R$ 1,26). Telas de Lançamentos/Relatórios usam
  /// `appsKmDoDia` (services/relatorios.dart), que tira o km
  /// do particular confirmado do denominador.
  double get appsKm => km > 0 ? bruto / km : 0;

  /// v30: dia completo para métrica operacional (margem,
  /// custo/km, R$/km, lucro) é dia com km lançado. Dia
  /// importado retroativo não tem km nem despesas no PDF:
  /// tratá-lo como dia completo inflava o líquido e zerava o
  /// custo (feedback real 24/12: margem 99,1%, custo/km
  /// R$ 0,24). Dia sem km fica no histórico/faturamento,
  /// fora das métricas, até o motorista lançar um km.
  bool get completo => km > 0;

  /// Dia reconstruído pelo importador retroativo (v29).
  bool get importado => origemImportada.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'data': data,
    'bruto': bruto,
    'km': km,
    'combustivel': combustivel,
    'alimentacao': alimentacao,
    'outros': outros,
    'bonus': bonus,
    if (origemImportada.isNotEmpty) 'origemImportada': origemImportada,
    if (kmManual) 'kmManual': true,
  };

  factory Lancamento.fromJson(Map<String, dynamic> j) => Lancamento(
    data: j['data'] as String,
    bruto: (j['bruto'] as num?)?.toDouble() ?? 0,
    km: (j['km'] as num?)?.toDouble() ?? 0,
    combustivel: (j['combustivel'] as num?)?.toDouble() ?? 0,
    alimentacao: (j['alimentacao'] as num?)?.toDouble() ?? 0,
    outros: (j['outros'] as num?)?.toDouble() ?? 0,
    bonus: (j['bonus'] as num?)?.toDouble() ?? 0,
    origemImportada: j['origemImportada'] as String? ?? '',
    kmManual: j['kmManual'] as bool? ?? false,
  );
}

/// v80: como o motorista paga o carro. Ele digita o número que
/// conhece; o app converte pra custo semanal por trás.
/// `proprio` saiu das telas (30/12: ficam Aluguel e
/// Financiamento) e só existe como legado salvo: config antiga
/// com `proprio` é migrada na tela de Orçamento mantendo o
/// custo semanal que já valia, com aviso — nunca trocada por
/// um padrão silencioso.
enum TipoCustoCarro { aluguel, financiamento, proprio }

/// Semanas por mês na conversão do financiamento: 52 semanas
/// por ano ÷ 12 meses = 4,333... Declarado e testado (v80).
const double semanasPorMes = 52 / 12;

/// Converte o valor que o motorista digitou pro custo semanal
/// canônico. Aluguel já é semanal; financiamento é mensal e
/// divide por [semanasPorMes]; carro próprio não tem custo
/// fixo — o valor informado é manutenção semanal opcional
/// (0 = sem custo fixo).
double custoSemanalDe(TipoCustoCarro tipo, double valorInformado) =>
    switch (tipo) {
      TipoCustoCarro.aluguel => valorInformado,
      TipoCustoCarro.financiamento => valorInformado / semanasPorMes,
      TipoCustoCarro.proprio => valorInformado,
    };

/// Troca de tipo na tela sem mudar o custo: o valor digitado é
/// convertido pro período do tipo novo (aluguel semanal ↔
/// financiamento mensal), preservando o custo semanal exato.
/// Sem isto, trocar o segmento reinterpretava o mesmo número
/// em outro período e o custo/km mudava em silêncio.
double converterValorCusto(
  TipoCustoCarro de,
  TipoCustoCarro para,
  double valor,
) {
  if (de == para) return valor;
  final semanal = custoSemanalDe(de, valor);
  return para == TipoCustoCarro.financiamento
      ? semanal * semanasPorMes
      : semanal;
}

class ConfigMotorista {
  /// Custo semanal canônico (já convertido). É o que entra em
  /// todo cálculo; [tipoCustoCarro] e [valorCustoInformado]
  /// guardam como o motorista digitou, pra tela mostrar o
  /// número dele de volta.
  final double custoCarroSemana;
  final TipoCustoCarro tipoCustoCarro;
  final double valorCustoInformado;
  final double kmSemana;
  final double consumoKmL;
  final double precoCombustivel;
  final double valorMinuto;

  /// Dia da semana do vencimento/pagamento semanal do carro
  /// (DateTime.monday..sunday), definido pelo usuário. Padrão:
  /// segunda — ciclo de trabalho de terça a domingo (6 dias) e
  /// segunda como 7º dia, o de pagar. Ver ponto de equilíbrio.
  final int diaVencimentoSemana;

  const ConfigMotorista({
    this.custoCarroSemana = 935,
    this.tipoCustoCarro = TipoCustoCarro.aluguel,
    this.valorCustoInformado = 935,
    this.kmSemana = 1500,
    this.consumoKmL = 10,
    this.precoCombustivel = 3.70,
    this.valorMinuto = 0.50,
    this.diaVencimentoSemana = DateTime.monday,
  });

  ConfigMotorista copyWith({
    double? custoCarroSemana,
    TipoCustoCarro? tipoCustoCarro,
    double? valorCustoInformado,
    double? kmSemana,
    double? consumoKmL,
    double? precoCombustivel,
    double? valorMinuto,
    int? diaVencimentoSemana,
  }) => ConfigMotorista(
    custoCarroSemana: custoCarroSemana ?? this.custoCarroSemana,
    tipoCustoCarro: tipoCustoCarro ?? this.tipoCustoCarro,
    valorCustoInformado: valorCustoInformado ?? this.valorCustoInformado,
    kmSemana: kmSemana ?? this.kmSemana,
    consumoKmL: consumoKmL ?? this.consumoKmL,
    precoCombustivel: precoCombustivel ?? this.precoCombustivel,
    valorMinuto: valorMinuto ?? this.valorMinuto,
    diaVencimentoSemana: diaVencimentoSemana ?? this.diaVencimentoSemana,
  );

  double get custoCarroKm => kmSemana > 0 ? custoCarroSemana / kmSemana : 0;
  double get custoCombustivelKm =>
      consumoKmL > 0 ? precoCombustivel / consumoKmL : 0;
  double get custoTotalKm => custoCarroKm + custoCombustivelKm;

  Map<String, dynamic> toJson() => {
    'custoCarroSemana': custoCarroSemana,
    'tipoCustoCarro': tipoCustoCarro.name,
    'valorCustoInformado': valorCustoInformado,
    'kmSemana': kmSemana,
    'consumoKmL': consumoKmL,
    'precoCombustivel': precoCombustivel,
    'valorMinuto': valorMinuto,
    'diaVencimentoSemana': diaVencimentoSemana,
  };

  factory ConfigMotorista.fromJson(Map<String, dynamic> j) {
    final semanal = (j['custoCarroSemana'] as num?)?.toDouble() ?? 935;
    // Migração v80: config antiga não tem tipo — era custo
    // semanal direto (aluguel). O custo NÃO muda sem o
    // motorista tocar: informado nasce igual ao semanal.
    final tipo = TipoCustoCarro.values.firstWhere(
      (t) => t.name == j['tipoCustoCarro'],
      orElse: () => TipoCustoCarro.aluguel,
    );
    return ConfigMotorista(
      custoCarroSemana: semanal,
      tipoCustoCarro: tipo,
      valorCustoInformado:
          (j['valorCustoInformado'] as num?)?.toDouble() ?? semanal,
      kmSemana: (j['kmSemana'] as num?)?.toDouble() ?? 1500,
      consumoKmL: (j['consumoKmL'] as num?)?.toDouble() ?? 10,
      precoCombustivel: (j['precoCombustivel'] as num?)?.toDouble() ?? 3.70,
      valorMinuto: (j['valorMinuto'] as num?)?.toDouble() ?? 0.50,
      diaVencimentoSemana: _diaVencimentoValido(j['diaVencimentoSemana']),
    );
  }

  static int _diaVencimentoValido(Object? v) {
    final d = (v as num?)?.toInt() ?? DateTime.monday;
    return (d >= DateTime.monday && d <= DateTime.sunday) ? d : DateTime.monday;
  }
}

/// Corrida individual lançada por voz ("acabei de fazer mais X") ou
/// registrada automaticamente pela leitura da corrida aceita (v14).
/// As corridas acumulam no bruto do dia; no fim do dia o motorista
/// registra a quilometragem final e o dia fecha ("zera").
///
/// Corrida automática (`automatica == true`): guarda só app, valor,
/// km de ida até o passageiro, km até o destino, tempo, paradas e
/// bairro/cidade/UF de embarque e destino. Nunca nome de passageiro
/// nem endereço completo. `status`: 'rascunho' (aceita/em andamento,
/// valor ainda pode mudar) ou 'fechada' (valor final da tela de
/// encerramento). `sessaoId` identifica a sessão da corrida para não
/// duplicar em parada/reabertura de tela.
class Corrida {
  final String data; // yyyy-MM-dd
  final String hora; // HH:mm
  final double valor;
  final String origem; // 'Uber', '99', 'Particular' ou '' (não informado)
  final String categoria; // v21: 'Comfort', 'UberX', '99Pop'... ou ''
  final String id; // '' em registros antigos/manuais sem id
  final bool automatica;

  /// v29: corrida reconstruída do PDF semanal da Uber pelo
  /// importador retroativo. Sem km/fim (o PDF não traz), fora
  /// do R$/km. O `id` é o hash de dedupe da transação.
  final bool importada;
  final String status; // 'fechada' (manual) | 'rascunho' | 'fechada'
  final String sessaoId;
  final double kmIda; // até o passageiro
  final double kmDestino; // passageiro até o destino
  final int tempoMin;
  final int paradas;
  final String bairroEmbarque;
  final String cidadeEmbarque;
  final String ufEmbarque;
  final String bairroDestino;
  final String cidadeDestino;
  final String ufDestino;
  // Bairros das paradas (só "Bairro, Cidade - UF" por parada,
  // na ordem vista; nunca endereço/coordenada). Vazio em
  // registro antigo/manual e quando nenhuma parada foi lida.
  final List<String> bairrosParadas;
  // v19: relógio da corrida aceita (epoch ms, 0 = desconhecido).
  // inicio = aceite detectado; fim = encerramento detectado;
  // atualizada = última tela da corrida vista (limite quando o
  // fim não aparece na tela). Campos opcionais: registros antigos
  // e manuais seguem válidos sem eles.
  final int inicioMs;
  final int fimMs;
  final int atualizadaMs;
  // v40: valor capturado do primeiro card (oferta/aceite), regra
  // do Marcus 24/12: valor e informações vêm sempre no primeiro
  // card; pós-corrida só confirma o tempo.
  final bool valorDoCard;
  // v40: tempo estimado do card e marca de reajuste a confirmar
  // (fechou encadeada com a próxima ou duração real muito acima
  // da estimada, sem ver o valor final): valor do card fica
  // provisório, fora do bruto confirmado, até confirmar.
  final int tempoEstimadoMin;
  // v60 cronômetro do Marcus: tempo estimado de ida ao
  // passageiro, do card. Tempo total = ida + viagem.
  final int tempoIdaMin;
  final bool reajusteAConfirmar;
  // v44: valor lido da tela (captura + OCR do card quando a
  // árvore de acessibilidade vem sem texto, ex. lista da 99).
  // Marcado pra ele conferir; última imagem só local/
  // temporária pro feedback dele (v65). Tela final desmarca.
  final bool valorLidoDaTela;
  // v77: valor de card ambíguo (vários candidatos) ou Radar —
  // identidade do valor incerta; duração compatível NÃO
  // confirma sozinha, só tela final ou toque manual.
  final bool valorAmbiguo;
  // 30/12 rastreio: identidade tecnica do ciclo de leitura,
  // nascida no retrato e herdada pelo registro no aceite.
  // So liga retrato<->registro no log mascarado; sem PII.
  final String cycleId;
  // Integridade v90: captura que originou o retrato/registro
  // (alta entropia, sem PII), propagada sem recalcular.
  final String captureId;
  // Valor ANUNCIADO no primeiro card, gravado uma vez e
  // imutável: tela final/reajuste nunca o sobrescreve, para
  // o bruto confirmado ser auditável contra o card. 0 =
  // card sem valor ou registro anterior a este campo.
  final double valorAnunciadoCard;
  // Último valor final visto em tela pós-corrida, mesmo
  // quando NÃO aplicado (divergência em quarentena): trilha
  // do reajuste sem tocar no valor confirmado. 0 = não visto.
  final double valorFinalVisto;
  // Motivo fechado do reajuste/conferir ('' = nenhum):
  // final-maior-sem-excesso | final-nao-aplicado |
  // duracao-divergente | card-ambiguo | radar |
  // extracao-ambigua | ocr-repetido | km-incompleto |
  // encadeada-sem-final | retroativo. Sem texto livre.
  final String reajusteMotivo;
  const Corrida({
    required this.data,
    required this.hora,
    required this.valor,
    this.origem = '',
    this.categoria = '',
    this.id = '',
    this.automatica = false,
    this.importada = false,
    this.status = 'fechada',
    this.sessaoId = '',
    this.kmIda = 0,
    this.kmDestino = 0,
    this.tempoMin = 0,
    this.paradas = 0,
    this.bairroEmbarque = '',
    this.cidadeEmbarque = '',
    this.ufEmbarque = '',
    this.bairroDestino = '',
    this.cidadeDestino = '',
    this.ufDestino = '',
    this.bairrosParadas = const [],
    this.inicioMs = 0,
    this.fimMs = 0,
    this.atualizadaMs = 0,
    this.valorDoCard = false,
    this.tempoEstimadoMin = 0,
    this.tempoIdaMin = 0,
    this.reajusteAConfirmar = false,
    this.valorLidoDaTela = false,
    this.valorAmbiguo = false,
    this.cycleId = '',
    this.captureId = '',
    this.valorAnunciadoCard = 0,
    this.valorFinalVisto = 0,
    this.reajusteMotivo = '',
  });

  /// Duração real da corrida (aceite → encerramento), quando os
  /// dois foram detectados. Sem fim detectado, null — não inventa.
  Duration? get duracao => inicioMs > 0 && fimMs > inicioMs
      ? Duration(milliseconds: fimMs - inicioMs)
      : null;

  /// Tempo mínimo comprovado em corrida (aceite → última tela
  /// vista), para quando o encerramento não foi detectado.
  Duration? get duracaoMinima => inicioMs > 0 && atualizadaMs > inicioMs
      ? Duration(milliseconds: atualizadaMs - inicioMs)
      : duracao;

  double get kmTotal => kmIda + kmDestino;
  int get tempoTotalEstimadoMin => tempoIdaMin + tempoEstimadoMin;

  /// v60 (rua 26/12): valor provisório não consolida no bruto
  /// do dia. Reajuste a confirmar e valor lido da tela (OCR do
  /// card) só entram quando o valor final inequívoco da tela
  /// pós-corrida — ou a confirmação manual dele — desmarca.
  /// Foi assim que um R$ 6,39 lido errado entrou no dia como
  /// se fosse ganho confirmado.
  // v61 agendada (Marcus 26/12 08:31): aceite grava
  // agendamento visível; ganho só confirma no horário com
  // embarque real. Agendada/cancelada/vencida fora de bruto,
  // km e meta até promover/fechar de verdade.
  bool get agendada => status == 'agendada';
  bool get agendadaVencida => status == 'agendada-vencida';
  bool get cancelada => status == 'cancelada';
  bool get emAndamento => status == 'em-andamento';

  /// v75 (bloqueador da auditoria 28/12): regra ÚNICA de
  /// confirmado, fonte única para parcial, meta, relatório,
  /// fechamento, CSV, mapa e contagens. Só `fechada` sem flag
  /// de conferir confirma. Rascunho, pendente-valor,
  /// em-andamento, agendada, agendada-vencida, cancelada
  /// (inclusive com taxa: taxa inequívoca do leitor já nasce
  /// `fechada` marcada "cancelamento"; cancelada com valor é
  /// taxa NÃO confirmada e fica fora dos ganhos até o
  /// motorista confirmar), reajuste a confirmar, valor lido
  /// da tela e qualquer status desconhecido ficam fora do
  /// dinheiro confirmado — como a aba Corridas já anunciava
  /// ("fora do bruto confirmado"). Fail-closed: status novo
  /// não entra no dinheiro sem decisão explícita aqui.
  bool get confirmado =>
      status == 'fechada' &&
      !reajusteAConfirmar &&
      !valorLidoDaTela &&
      !valorAmbiguo &&
      valor.isFinite;
  double get valorConfirmado => confirmado ? valor : 0;

  /// v60: km só do trecho até o embarque (kmIda sem kmDestino)
  /// não é km da corrida — não consolida no km do dia nem no
  /// R$/km. O trecho continua no registro, editável.
  // v65: conferir (reajuste/OCR/histórico contaminado) fica
  // fora de bruto E km até confirmar — km implausível não
  // distorce o dia enquanto espera ajuste na aba Corridas.
  double get kmConfirmado =>
      confirmado && kmDestino > 0 && kmTotal.isFinite ? kmTotal : 0;

  /// Tempo usado nas métricas (mapa/CSV), com origem honesta:
  /// duração real aceite→encerramento é medida (com segundos,
  /// sem truncar 1min59 para 1); `tempoMin` registrado pode
  /// ter vindo da estimativa do card, então NÃO é tratado
  /// como medido; estimativa do card é o último recurso.
  ({double min, bool estimado, String origem}) get tempoUsado {
    final real = duracao;
    if (real != null && real.inSeconds > 0) {
      return (min: real.inSeconds / 60.0, estimado: false, origem: 'medido');
    }
    if (tempoMin > 0) {
      return (
        min: tempoMin.toDouble(),
        estimado: true,
        origem: 'registrado-sem-prova',
      );
    }
    if (tempoTotalEstimadoMin > 0) {
      return (
        min: tempoTotalEstimadoMin.toDouble(),
        estimado: true,
        origem: 'estimado-card',
      );
    }
    return (min: 0, estimado: false, origem: 'sem-tempo');
  }

  double get rsKmCorrida => kmDestino > 0 ? valor / kmDestino : 0;
  double get rsKmTotal => kmTotal > 0 ? valor / kmTotal : 0;
  bool get rascunho => status == 'rascunho';

  /// v21: corrida real encerrada sem valor capturado (a tela da
  /// Uber não mostra R$ durante a corrida). Fora do bruto até o
  /// valor aparecer ou ser corrigido na lista.
  bool get valorPendente => status == 'pendente-valor';

  /// Chave estável para mesclar backup sem duplicar: id quando há,
  /// senão a combinação dos campos do registro manual.
  String get chaveDedupe => id.isNotEmpty
      ? 'id:$id'
      : 'manual:$data|$hora|${valor.toStringAsFixed(2)}|$origem';

  Corrida copiarCom({
    String? data,
    String? hora,
    double? valor,
    String? status,
    String? categoria,
    double? kmIda,
    double? kmDestino,
    int? tempoMin,
    int? paradas,
    String? bairroEmbarque,
    String? cidadeEmbarque,
    String? ufEmbarque,
    String? bairroDestino,
    String? cidadeDestino,
    String? ufDestino,
    List<String>? bairrosParadas,
    int? inicioMs,
    int? fimMs,
    int? atualizadaMs,
    bool? valorDoCard,
    int? tempoEstimadoMin,
    int? tempoIdaMin,
    bool? reajusteAConfirmar,
    bool? valorLidoDaTela,
    bool? valorAmbiguo,
    String? cycleId,
    String? captureId,
    double? valorAnunciadoCard,
    double? valorFinalVisto,
    String? reajusteMotivo,
  }) => Corrida(
    data: data ?? this.data,
    hora: hora ?? this.hora,
    valor: valor ?? this.valor,
    origem: origem,
    categoria: categoria ?? this.categoria,
    id: id,
    automatica: automatica,
    importada: importada,
    status: status ?? this.status,
    sessaoId: sessaoId,
    kmIda: kmIda ?? this.kmIda,
    kmDestino: kmDestino ?? this.kmDestino,
    tempoMin: tempoMin ?? this.tempoMin,
    paradas: paradas ?? this.paradas,
    bairroEmbarque: bairroEmbarque ?? this.bairroEmbarque,
    cidadeEmbarque: cidadeEmbarque ?? this.cidadeEmbarque,
    ufEmbarque: ufEmbarque ?? this.ufEmbarque,
    bairroDestino: bairroDestino ?? this.bairroDestino,
    cidadeDestino: cidadeDestino ?? this.cidadeDestino,
    ufDestino: ufDestino ?? this.ufDestino,
    bairrosParadas: bairrosParadas ?? this.bairrosParadas,
    inicioMs: inicioMs ?? this.inicioMs,
    fimMs: fimMs ?? this.fimMs,
    atualizadaMs: atualizadaMs ?? this.atualizadaMs,
    valorDoCard: valorDoCard ?? this.valorDoCard,
    tempoEstimadoMin: tempoEstimadoMin ?? this.tempoEstimadoMin,
    tempoIdaMin: tempoIdaMin ?? this.tempoIdaMin,
    reajusteAConfirmar: reajusteAConfirmar ?? this.reajusteAConfirmar,
    valorLidoDaTela: valorLidoDaTela ?? this.valorLidoDaTela,
    valorAmbiguo: valorAmbiguo ?? this.valorAmbiguo,
    cycleId: cycleId ?? this.cycleId,
    captureId: captureId ?? this.captureId,
    // Anunciado é imutável: uma vez gravado (>0), copiarCom
    // nunca o troca — nem por tela final, nem por reprocesso.
    valorAnunciadoCard: this.valorAnunciadoCard > 0
        ? this.valorAnunciadoCard
        : (valorAnunciadoCard ?? this.valorAnunciadoCard),
    valorFinalVisto: valorFinalVisto ?? this.valorFinalVisto,
    reajusteMotivo: reajusteMotivo ?? this.reajusteMotivo,
  );

  Map<String, dynamic> toJson() => {
    'data': data,
    'hora': hora,
    'valor': valor,
    'origem': origem,
    if (categoria.isNotEmpty) 'categoria': categoria,
    if (id.isNotEmpty) 'id': id,
    if (automatica) 'automatica': true,
    if (importada) 'importada': true,
    if (status != 'fechada') 'status': status,
    if (sessaoId.isNotEmpty) 'sessaoId': sessaoId,
    if (kmIda > 0) 'kmIda': kmIda,
    if (kmDestino > 0) 'kmDestino': kmDestino,
    if (tempoMin > 0) 'tempoMin': tempoMin,
    if (paradas > 0) 'paradas': paradas,
    if (bairroEmbarque.isNotEmpty) 'bairroEmbarque': bairroEmbarque,
    if (cidadeEmbarque.isNotEmpty) 'cidadeEmbarque': cidadeEmbarque,
    if (ufEmbarque.isNotEmpty) 'ufEmbarque': ufEmbarque,
    if (bairroDestino.isNotEmpty) 'bairroDestino': bairroDestino,
    if (cidadeDestino.isNotEmpty) 'cidadeDestino': cidadeDestino,
    if (ufDestino.isNotEmpty) 'ufDestino': ufDestino,
    if (bairrosParadas.isNotEmpty) 'bairrosParadas': bairrosParadas,
    if (inicioMs > 0) 'inicioMs': inicioMs,
    if (fimMs > 0) 'fimMs': fimMs,
    if (atualizadaMs > 0) 'atualizadaMs': atualizadaMs,
    if (valorDoCard) 'valorDoCard': true,
    if (tempoEstimadoMin > 0) 'tempoEstimadoMin': tempoEstimadoMin,
    if (tempoIdaMin > 0) 'tempoIdaMin': tempoIdaMin,
    if (reajusteAConfirmar) 'reajusteAConfirmar': true,
    if (valorLidoDaTela) 'valorLidoDaTela': true,
    if (valorAmbiguo) 'valorAmbiguo': true,
    if (cycleId.isNotEmpty) 'cycleId': cycleId,
    if (captureId.isNotEmpty) 'captureId': captureId,
    if (valorAnunciadoCard > 0) 'valorAnunciadoCard': valorAnunciadoCard,
    if (valorFinalVisto > 0) 'valorFinalVisto': valorFinalVisto,
    if (reajusteMotivo.isNotEmpty) 'reajusteMotivo': reajusteMotivo,
  };
  factory Corrida.fromJson(Map<String, dynamic> j) => Corrida(
    data: j['data'] as String? ?? '',
    hora: j['hora'] as String? ?? '',
    valor: (j['valor'] as num?)?.toDouble() ?? 0,
    origem: j['origem'] as String? ?? '',
    categoria: j['categoria'] as String? ?? '',
    id: j['id'] as String? ?? '',
    automatica: j['automatica'] == true,
    importada: j['importada'] == true,
    status: j['status'] as String? ?? 'fechada',
    sessaoId: j['sessaoId'] as String? ?? '',
    kmIda: (j['kmIda'] as num?)?.toDouble() ?? 0,
    kmDestino: (j['kmDestino'] as num?)?.toDouble() ?? 0,
    tempoMin: (j['tempoMin'] as num?)?.toInt() ?? 0,
    paradas: (j['paradas'] as num?)?.toInt() ?? 0,
    bairroEmbarque: j['bairroEmbarque'] as String? ?? '',
    cidadeEmbarque: j['cidadeEmbarque'] as String? ?? '',
    ufEmbarque: j['ufEmbarque'] as String? ?? '',
    bairroDestino: j['bairroDestino'] as String? ?? '',
    cidadeDestino: j['cidadeDestino'] as String? ?? '',
    ufDestino: j['ufDestino'] as String? ?? '',
    bairrosParadas: ((j['bairrosParadas'] as List<dynamic>?) ?? const [])
        .map((e) => e.toString())
        .where((e) => e.trim().isNotEmpty)
        .take(10)
        .toList(),
    inicioMs: (j['inicioMs'] as num?)?.toInt() ?? 0,
    fimMs: (j['fimMs'] as num?)?.toInt() ?? 0,
    atualizadaMs: (j['atualizadaMs'] as num?)?.toInt() ?? 0,
    valorDoCard: j['valorDoCard'] == true,
    tempoEstimadoMin: (j['tempoEstimadoMin'] as num?)?.toInt() ?? 0,
    tempoIdaMin: (j['tempoIdaMin'] as num?)?.toInt() ?? 0,
    reajusteAConfirmar: j['reajusteAConfirmar'] == true,
    valorLidoDaTela: j['valorLidoDaTela'] == true,
    valorAmbiguo: j['valorAmbiguo'] == true,
    cycleId: j['cycleId'] as String? ?? '',
    captureId: j['captureId'] as String? ?? '',
    valorAnunciadoCard: (j['valorAnunciadoCard'] as num?)?.toDouble() ?? 0,
    valorFinalVisto: (j['valorFinalVisto'] as num?)?.toDouble() ?? 0,
    reajusteMotivo: j['reajusteMotivo'] as String? ?? '',
  );
}

/// Instante da corrida em horário local: prioriza `inicioMs` (timestamp
/// numérico) e faz fallback para `data` + `hora` em registros legados.
DateTime? quandoCorrida(Corrida c) {
  if (c.inicioMs > 0) {
    return DateTime.fromMillisecondsSinceEpoch(c.inicioMs);
  }
  final d = DateTime.tryParse(c.data);
  if (d == null) return null;
  final p = c.hora.split(':');
  final h = p.isNotEmpty ? int.tryParse(p[0]) ?? 0 : 0;
  final m = p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0;
  return DateTime(d.year, d.month, d.day, h, m);
}

/// Fechamento do dia: km final registrado por voz no fim do expediente.
/// Depois de fechado, o próximo lançamento abre um novo dia.
class FechamentoDia {
  final String data;
  final double kmFinal;
  final double brutoAcumulado;
  final int qtdCorridas;
  const FechamentoDia({
    required this.data,
    required this.kmFinal,
    required this.brutoAcumulado,
    required this.qtdCorridas,
  });

  Map<String, dynamic> toJson() => {
    'data': data,
    'kmFinal': kmFinal,
    'brutoAcumulado': brutoAcumulado,
    'qtdCorridas': qtdCorridas,
  };
  factory FechamentoDia.fromJson(Map<String, dynamic> j) => FechamentoDia(
    data: j['data'] as String,
    kmFinal: (j['kmFinal'] as num?)?.toDouble() ?? 0,
    brutoAcumulado: (j['brutoAcumulado'] as num?)?.toDouble() ?? 0,
    qtdCorridas: (j['qtdCorridas'] as num?)?.toInt() ?? 0,
  );
}

/// v29: resumo mensal importado de demonstrativo (99). Só total
/// do mês — sem corrida/dia, fora de meta, ciclo, break-even e
/// R$/km. `kmDeclarado` é o campo do demonstrativo, apenas
/// informativo (não é km rodado comprovado). Nome/CPF do
/// cabeçalho do PDF nunca são gravados.
class ResumoMensalImportado {
  final String origem; // '99'
  final String anoMes; // yyyy-MM
  final double bruto;
  final double ganhosCorridas;
  final double recompensa;
  final double gorjeta;
  final double compensacao;
  final double cemPorCento;
  final double outro;
  final double taxaIntermediacao;
  final double deducoes;
  final double liquido;
  final int corridas;
  final double kmDeclarado;
  final int importadoEmMs;
  const ResumoMensalImportado({
    required this.origem,
    required this.anoMes,
    this.bruto = 0,
    this.ganhosCorridas = 0,
    this.recompensa = 0,
    this.gorjeta = 0,
    this.compensacao = 0,
    this.cemPorCento = 0,
    this.outro = 0,
    this.taxaIntermediacao = 0,
    this.deducoes = 0,
    this.liquido = 0,
    this.corridas = 0,
    this.kmDeclarado = 0,
    this.importadoEmMs = 0,
  });

  String get chave => '$origem-$anoMes';

  /// Mesmos valores (reimportação sem mudança).
  bool mesmosValores(ResumoMensalImportado o) =>
      bruto == o.bruto &&
      ganhosCorridas == o.ganhosCorridas &&
      recompensa == o.recompensa &&
      gorjeta == o.gorjeta &&
      compensacao == o.compensacao &&
      cemPorCento == o.cemPorCento &&
      outro == o.outro &&
      taxaIntermediacao == o.taxaIntermediacao &&
      deducoes == o.deducoes &&
      liquido == o.liquido &&
      corridas == o.corridas &&
      kmDeclarado == o.kmDeclarado;

  Map<String, dynamic> toJson() => {
    'origem': origem,
    'anoMes': anoMes,
    'bruto': bruto,
    'ganhosCorridas': ganhosCorridas,
    'recompensa': recompensa,
    'gorjeta': gorjeta,
    'compensacao': compensacao,
    'cemPorCento': cemPorCento,
    'outro': outro,
    'taxaIntermediacao': taxaIntermediacao,
    'deducoes': deducoes,
    'liquido': liquido,
    'corridas': corridas,
    'kmDeclarado': kmDeclarado,
    'importadoEmMs': importadoEmMs,
  };

  factory ResumoMensalImportado.fromJson(Map<String, dynamic> j) =>
      ResumoMensalImportado(
        origem: j['origem'] as String? ?? '',
        anoMes: j['anoMes'] as String? ?? '',
        bruto: (j['bruto'] as num?)?.toDouble() ?? 0,
        ganhosCorridas: (j['ganhosCorridas'] as num?)?.toDouble() ?? 0,
        recompensa: (j['recompensa'] as num?)?.toDouble() ?? 0,
        gorjeta: (j['gorjeta'] as num?)?.toDouble() ?? 0,
        compensacao: (j['compensacao'] as num?)?.toDouble() ?? 0,
        cemPorCento: (j['cemPorCento'] as num?)?.toDouble() ?? 0,
        outro: (j['outro'] as num?)?.toDouble() ?? 0,
        taxaIntermediacao: (j['taxaIntermediacao'] as num?)?.toDouble() ?? 0,
        deducoes: (j['deducoes'] as num?)?.toDouble() ?? 0,
        liquido: (j['liquido'] as num?)?.toDouble() ?? 0,
        corridas: (j['corridas'] as num?)?.toInt() ?? 0,
        kmDeclarado: (j['kmDeclarado'] as num?)?.toDouble() ?? 0,
        importadoEmMs: (j['importadoEmMs'] as num?)?.toInt() ?? 0,
      );
}

/// v29: período já importado (ex.: semana Uber 2026-08-03 a
/// 2026-08-10), para reimportação não duplicar e semana vazia
/// constar como conferida.
class RegistroImportacao {
  final String chave; // ex.: uber-2026-08-03-2026-08-10
  final String origem;
  final String inicio; // yyyy-MM-dd
  final String fim; // yyyy-MM-dd
  final double total;
  final int quantidade;
  final int importadoEmMs;
  const RegistroImportacao({
    required this.chave,
    required this.origem,
    required this.inicio,
    required this.fim,
    this.total = 0,
    this.quantidade = 0,
    this.importadoEmMs = 0,
  });

  Map<String, dynamic> toJson() => {
    'chave': chave,
    'origem': origem,
    'inicio': inicio,
    'fim': fim,
    'total': total,
    'quantidade': quantidade,
    'importadoEmMs': importadoEmMs,
  };

  factory RegistroImportacao.fromJson(Map<String, dynamic> j) =>
      RegistroImportacao(
        chave: j['chave'] as String? ?? '',
        origem: j['origem'] as String? ?? '',
        inicio: j['inicio'] as String? ?? '',
        fim: j['fim'] as String? ?? '',
        total: (j['total'] as num?)?.toDouble() ?? 0,
        quantidade: (j['quantidade'] as num?)?.toInt() ?? 0,
        importadoEmMs: (j['importadoEmMs'] as num?)?.toInt() ?? 0,
      );
}
