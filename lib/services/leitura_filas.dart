part of 'leitura_corrida.dart';

/// v70 (separação aprovada 26/12 20:10): RETRATO FECHADO da
/// oferta — snapshot imutável e efêmero. Quando o card
/// aparece, congela valor, km por pernas, tempo, categoria,
/// nota/selos (só chave de casamento, descartada depois),
/// tipo, app, hora e proveniência (árvore/OCR) num pacote só.
/// Uma segunda leitura com o MESMO captureId pode preencher
/// lacunas; conflito não sobrescreve o primeiro dado e marca
/// extração ambígua. Capturas diferentes continuam sendo
/// retratos separados, e o casamento escolhe UM retrato inteiro
/// — nunca mistura telas distintas. Sem aceite, expira
/// descartável e nunca vira corrida nem entra em bruto/km/nuvem.
typedef RetratoOferta = CardPendente;

class CardPendente {
  final String app;
  final int quandoMs;
  final String categoria;
  final double valor;
  final double kmIda;
  final double kmDestino;
  final int tempoMin;
  final int tempoIdaMin;
  final int paradas;
  final String bairroEmbarque;
  final String cidadeEmbarque;
  final String ufEmbarque;
  final String bairroDestino;
  final String cidadeDestino;
  final String ufDestino;
  final List<double> valoresCandidatos;
  // v44: valor veio de captura + OCR do card.
  final bool lidoDaTela;
  final String tipoOferta;
  // v61: card agendado coexiste com imediato e com outras
  // agendadas (chave própria no mapa de pendentes).
  final bool agendada;
  final int horarioAgendadoMs;
  // Comparacao apenas: fora do toJson, descarta no casamento.
  final double notaPassageiro;
  final int viagensPassageiro;
  final bool passageiroVerificado;
  // 30/12: identidade do ciclo, nascida UMA vez no retrato
  // (deLeitura, alta entropia) e propagada sem recalcular
  // por assinatura.
  final String cycleId;
  // Captura que gerou o retrato (alta entropia, sem PII).
  final String captureId;
  // Prova positiva de oferta única (ver LeituraTela). Só ela
  // dispensa margem na sequência imediata.
  final bool exclusivaProvada;
  // Extração km/tempo sem dono na captura: valor pode casar,
  // mas nasce conferir e nunca dispensa margem.
  final bool extracaoAmbigua;
  // Valor implausível valor×km/tempo: conferir fora do bruto.
  final bool valorImplausivel;
  CardPendente({
    required this.app,
    required this.quandoMs,
    this.categoria = '',
    this.valor = 0,
    this.kmIda = 0,
    this.kmDestino = 0,
    this.tempoMin = 0,
    this.tempoIdaMin = 0,
    this.paradas = 0,
    this.bairroEmbarque = '',
    this.cidadeEmbarque = '',
    this.ufEmbarque = '',
    this.bairroDestino = '',
    this.cidadeDestino = '',
    this.ufDestino = '',
    List<double> valoresCandidatos = const [],
    this.lidoDaTela = false,
    this.tipoOferta = '',
    this.agendada = false,
    this.horarioAgendadoMs = 0,
    this.notaPassageiro = 0,
    this.viagensPassageiro = 0,
    this.passageiroVerificado = false,
    this.cycleId = '',
    this.captureId = '',
    this.exclusivaProvada = false,
    this.extracaoAmbigua = false,
    this.valorImplausivel = false,
  }) : valoresCandidatos = List.unmodifiable(valoresCandidatos);
  bool get ambiguo => valoresCandidatos.length > 1;

  /// ID efetivo: o nascido no retrato; retrato antigo sem o
  /// campo deriva uma vez do instante+chave (compatibilidade).
  String get cycleIdEfetivo => cycleId.isNotEmpty
      ? cycleId
      : idCiclo(
          app,
          DateTime.fromMillisecondsSinceEpoch(quandoMs),
          chaveRetrato,
        );

  /// Placeholder sem dados capazes de distinguir um card de outro.
  /// Para esses retratos, a identidade baseada em valor/km colapsa
  /// todos no mesmo app. A deduplicação usa a janela de nova aparição
  /// do leitor nativo (10 s), não os 60 s dos cards com dados.
  bool get semDadosDeIdentidade =>
      !agendada &&
      valor <= 0 &&
      kmIda + kmDestino <= 0 &&
      tempoMin <= 0 &&
      tempoIdaMin <= 0 &&
      paradas <= 0 &&
      categoria.isEmpty &&
      bairroEmbarque.isEmpty &&
      cidadeEmbarque.isEmpty &&
      ufEmbarque.isEmpty &&
      bairroDestino.isEmpty &&
      cidadeDestino.isEmpty &&
      ufDestino.isEmpty &&
      notaPassageiro <= 0 &&
      viagensPassageiro <= 0 &&
      !passageiroVerificado;

  /// Proveniência do retrato: 'ocr' (foto da tela) ou
  /// 'arvore' (acessibilidade). Congelada com o retrato.
  String get proveniencia => lidoDaTela ? 'ocr' : 'arvore';

  /// Chave estável de armazenamento do retrato. A decisão de
  /// deduplicação usa mesmaIdentidadeQue, que tolera campos que
  /// o OCR só conseguiu preencher na leitura posterior.
  /// Nota permanece apenas em memória para casamento — fora
  /// da chave, porque a chave é persistida em cards_pendentes.
  String get chaveRetrato => agendada
      ? '$app|agendada|$horarioAgendadoMs|'
            '${valor.toStringAsFixed(2)}'
      : [
          app,
          valor.toStringAsFixed(2),
          (kmIda + kmDestino).toStringAsFixed(1),
          tempoMin,
          tempoIdaMin,
          paradas,
          categoria.trim().toLowerCase(),
          tipoOferta,
          bairroEmbarque.trim().toLowerCase(),
          cidadeEmbarque.trim().toLowerCase(),
          ufEmbarque.trim().toLowerCase(),
          bairroDestino.trim().toLowerCase(),
          cidadeDestino.trim().toLowerCase(),
          ufDestino.trim().toLowerCase(),
        ].join('|');

  /// Hash de identidade (64 bits) para tombstone/dedupe
  /// persistente sem PII: nota fora, só o hash é gravado.
  String get hashIdentidade => sigLonga(chaveRetrato);

  /// Campos que aparecem depois no OCR enriquecem o retrato sem
  /// transformar a mesma oferta em uma segunda aparição. Só um
  /// conflito entre dados presentes nos dois lados separa cards.
  bool mesmaIdentidadeQue(CardPendente outro) {
    if (app != outro.app || agendada != outro.agendada) return false;
    // Placeholder vazio não tem identidade para casar com retrato
    // identificado: ele é substituído quando o identificado chega
    // (registrar), mas um placeholder posterior não é a mesma
    // aparição do card identificado — senão aparições estruturais
    // novas somem na janela de 60 s do card anterior.
    if (semDadosDeIdentidade != outro.semDadosDeIdentidade) return false;
    if (agendada) {
      bool conflitoAg(String a, String b) =>
          a.isNotEmpty &&
          b.isNotEmpty &&
          a.trim().toLowerCase() != b.trim().toLowerCase();
      return horarioAgendadoMs == outro.horarioAgendadoMs &&
          (valor <= 0 ||
              outro.valor <= 0 ||
              (valor - outro.valor).abs() < 0.01) &&
          !conflitoAg(categoria, outro.categoria) &&
          !conflitoAg(bairroDestino, outro.bairroDestino) &&
          !conflitoAg(cidadeDestino, outro.cidadeDestino) &&
          !conflitoAg(bairroEmbarque, outro.bairroEmbarque);
    }
    if (valor > 0 && outro.valor > 0 && (valor - outro.valor).abs() >= 0.01) {
      return false;
    }
    final km = kmIda + kmDestino;
    final outroKm = outro.kmIda + outro.kmDestino;
    if (km > 0 && outroKm > 0 && (km - outroKm).abs() >= 0.2) {
      return false;
    }
    if (notaPassageiro > 0 &&
        outro.notaPassageiro > 0 &&
        (notaPassageiro - outro.notaPassageiro).abs() >= 0.01) {
      return false;
    }
    if (categoria.isNotEmpty &&
        outro.categoria.isNotEmpty &&
        categoria.toLowerCase() != outro.categoria.toLowerCase()) {
      return false;
    }
    // Tempo estimado não separa identidade: é estimativa volátil
    // (trânsito/OCR) e a mesma aparição relida com tempo diverso
    // continua sendo o retrato congelado original (v70), não uma
    // segunda oferta. Valor/km/nota/categoria/destino separam.
    if (tipoOferta.isNotEmpty &&
        outro.tipoOferta.isNotEmpty &&
        tipoOferta != outro.tipoOferta) {
      return false;
    }
    bool conflito(String a, String b) =>
        a.isNotEmpty &&
        b.isNotEmpty &&
        a.trim().toLowerCase() != b.trim().toLowerCase();
    if (conflito(bairroEmbarque, outro.bairroEmbarque) ||
        conflito(cidadeEmbarque, outro.cidadeEmbarque) ||
        conflito(ufEmbarque, outro.ufEmbarque) ||
        conflito(bairroDestino, outro.bairroDestino) ||
        conflito(cidadeDestino, outro.cidadeDestino) ||
        conflito(ufDestino, outro.ufDestino)) {
      return false;
    }
    return true;
  }

  CardPendente comCycleId(String id) => CardPendente(
    app: app,
    quandoMs: quandoMs,
    categoria: categoria,
    valor: valor,
    kmIda: kmIda,
    kmDestino: kmDestino,
    tempoMin: tempoMin,
    tempoIdaMin: tempoIdaMin,
    paradas: paradas,
    bairroEmbarque: bairroEmbarque,
    cidadeEmbarque: cidadeEmbarque,
    ufEmbarque: ufEmbarque,
    bairroDestino: bairroDestino,
    cidadeDestino: cidadeDestino,
    ufDestino: ufDestino,
    valoresCandidatos: valoresCandidatos,
    lidoDaTela: lidoDaTela,
    tipoOferta: tipoOferta,
    agendada: agendada,
    horarioAgendadoMs: horarioAgendadoMs,
    notaPassageiro: notaPassageiro,
    viagensPassageiro: viagensPassageiro,
    passageiroVerificado: passageiroVerificado,
    cycleId: id,
    captureId: captureId,
    exclusivaProvada: exclusivaProvada,
    extracaoAmbigua: extracaoAmbigua,
    valorImplausivel: valorImplausivel,
  );

  /// Complementa o snapshot da mesma captura com campos que
  /// chegaram numa segunda fonte (normalmente OCR após a árvore).
  /// O primeiro valor conhecido vence conflitos: divergência vira
  /// ambiguidade explícita, nunca substituição silenciosa.
  CardPendente complementarCom(CardPendente outro) {
    if (captureId.isEmpty || captureId != outro.captureId ||
        app != outro.app) {
      return this;
    }
    var conflito = extracaoAmbigua || outro.extracaoAmbigua;
    String texto(String atual, String novo) {
      if (atual.isEmpty) return novo;
      if (novo.isEmpty) return atual;
      if (atual.trim().toLowerCase() != novo.trim().toLowerCase()) {
        conflito = true;
      }
      return atual;
    }
    double numero(double atual, double novo, {double tolerancia = 0.01}) {
      if (atual <= 0) return novo;
      if (novo > 0 && (atual - novo).abs() >= tolerancia) {
        conflito = true;
      }
      return atual;
    }
    int inteiro(int atual, int novo, {int tolerancia = 0}) {
      if (atual <= 0) return novo;
      if (novo > 0 && (atual - novo).abs() > tolerancia) {
        conflito = true;
      }
      return atual;
    }
    final candidatos = <double>[...valoresCandidatos];
    for (final v in outro.valoresCandidatos) {
      if (!candidatos.any((x) => (x - v).abs() < 0.01)) {
        candidatos.add(v);
      }
    }
    final valorMesclado = numero(valor, outro.valor);
    final kmIdaMesclado = numero(kmIda, outro.kmIda, tolerancia: 0.2);
    final kmDestinoMesclado =
        numero(kmDestino, outro.kmDestino, tolerancia: 0.2);
    final tempoMesclado = inteiro(tempoMin, outro.tempoMin, tolerancia: 2);
    final tempoIdaMesclado =
        inteiro(tempoIdaMin, outro.tempoIdaMin, tolerancia: 2);
    final paradasMescladas = inteiro(paradas, outro.paradas);
    final categoriaMesclada = texto(categoria, outro.categoria);
    final tipoMesclado = texto(tipoOferta, outro.tipoOferta);
    return CardPendente(
      app: app,
      quandoMs: quandoMs,
      categoria: categoriaMesclada,
      valor: valorMesclado,
      kmIda: kmIdaMesclado,
      kmDestino: kmDestinoMesclado,
      tempoMin: tempoMesclado,
      tempoIdaMin: tempoIdaMesclado,
      paradas: paradasMescladas,
      bairroEmbarque: texto(bairroEmbarque, outro.bairroEmbarque),
      cidadeEmbarque: texto(cidadeEmbarque, outro.cidadeEmbarque),
      ufEmbarque: texto(ufEmbarque, outro.ufEmbarque),
      bairroDestino: texto(bairroDestino, outro.bairroDestino),
      cidadeDestino: texto(cidadeDestino, outro.cidadeDestino),
      ufDestino: texto(ufDestino, outro.ufDestino),
      valoresCandidatos: candidatos,
      lidoDaTela: lidoDaTela || outro.lidoDaTela,
      tipoOferta: tipoMesclado,
      agendada: agendada,
      horarioAgendadoMs: horarioAgendadoMs,
      notaPassageiro: notaPassageiro > 0
          ? notaPassageiro
          : outro.notaPassageiro,
      viagensPassageiro: viagensPassageiro > 0
          ? viagensPassageiro
          : outro.viagensPassageiro,
      passageiroVerificado: passageiroVerificado ||
          outro.passageiroVerificado,
      cycleId: cycleId,
      captureId: captureId,
      exclusivaProvada: exclusivaProvada,
      extracaoAmbigua: conflito,
    );
  }

  /// Cópia sem a chave de casamento: nota/selos morrem no
  /// casamento e nunca persistem.
  RetratoOferta semNota() => CardPendente(
    app: app,
    quandoMs: quandoMs,
    categoria: categoria,
    valor: valor,
    kmIda: kmIda,
    kmDestino: kmDestino,
    tempoMin: tempoMin,
    tempoIdaMin: tempoIdaMin,
    paradas: paradas,
    bairroEmbarque: bairroEmbarque,
    cidadeEmbarque: cidadeEmbarque,
    ufEmbarque: ufEmbarque,
    bairroDestino: bairroDestino,
    cidadeDestino: cidadeDestino,
    ufDestino: ufDestino,
    valoresCandidatos: valoresCandidatos,
    lidoDaTela: lidoDaTela,
    tipoOferta: tipoOferta,
    agendada: agendada,
    horarioAgendadoMs: horarioAgendadoMs,
    cycleId: cycleId,
    captureId: captureId,
    exclusivaProvada: exclusivaProvada,
    extracaoAmbigua: extracaoAmbigua,
    valorImplausivel: valorImplausivel,
  );

  factory CardPendente.deLeitura(LeituraTela l, DateTime quando) {
    final retrato = CardPendente(
      app: l.app,
      quandoMs: quando.millisecondsSinceEpoch,
      categoria: l.categoria,
      valor: l.valor,
      kmIda: l.kmIda,
      kmDestino: l.kmDestino,
      tempoMin: l.tempoMin,
      tempoIdaMin: l.tempoIdaMin,
      paradas: l.paradas,
      bairroEmbarque: l.bairroEmbarque,
      cidadeEmbarque: l.cidadeEmbarque,
      ufEmbarque: l.ufEmbarque,
      bairroDestino: l.bairroDestino,
      cidadeDestino: l.cidadeDestino,
      ufDestino: l.ufDestino,
      valoresCandidatos: l.valoresCandidatos,
      lidoDaTela: l.lidoDaTela,
      tipoOferta: l.tipoOferta,
      agendada: l.agendada,
      horarioAgendadoMs: l.horarioAgendadoMs,
      notaPassageiro: l.notaPassageiro,
      viagensPassageiro: l.viagensPassageiro,
      passageiroVerificado: l.passageiroVerificado,
      captureId: l.captureId.isNotEmpty ? l.captureId : novoCaptureId(l.app),
      exclusivaProvada: l.exclusivaProvada,
      extracaoAmbigua: l.extracaoAmbigua,
      valorImplausivel: l.valorImplausivel,
    );
    // Nasce aqui, uma vez, com alta entropia (128 bits):
    // id derivado de assinatura colidia entre cards
    // parecidos e fundia ciclos. Depois só propaga
    // (fila, aceite, registro, tombstone).
    return retrato.comCycleId(novoCycleId(l.app));
  }

  Map<String, dynamic> toJson() => {
    'app': app,
    'quandoMs': quandoMs,
    if (categoria.isNotEmpty) 'categoria': categoria,
    'valor': valor,
    'kmIda': kmIda,
    'kmDestino': kmDestino,
    'tempoMin': tempoMin,
    if (tempoIdaMin > 0) 'tempoIdaMin': tempoIdaMin,
    'paradas': paradas,
    if (bairroEmbarque.isNotEmpty) 'bairroEmbarque': bairroEmbarque,
    if (cidadeEmbarque.isNotEmpty) 'cidadeEmbarque': cidadeEmbarque,
    if (ufEmbarque.isNotEmpty) 'ufEmbarque': ufEmbarque,
    if (bairroDestino.isNotEmpty) 'bairroDestino': bairroDestino,
    if (cidadeDestino.isNotEmpty) 'cidadeDestino': cidadeDestino,
    if (ufDestino.isNotEmpty) 'ufDestino': ufDestino,
    if (valoresCandidatos.isNotEmpty) 'valoresCandidatos': valoresCandidatos,
    if (lidoDaTela) 'lidoDaTela': true,
    'proveniencia': proveniencia,
    if (cycleId.isNotEmpty) 'cycleId': cycleId,
    if (captureId.isNotEmpty) 'captureId': captureId,
    if (exclusivaProvada) 'exclusivaProvada': true,
    if (extracaoAmbigua) 'extracaoAmbigua': true,
    if (valorImplausivel) 'valorImplausivel': true,
    if (tipoOferta.isNotEmpty) 'tipoOferta': tipoOferta,
    if (agendada) 'agendada': true,
    if (horarioAgendadoMs > 0) 'horarioAgendadoMs': horarioAgendadoMs,
  };

  factory CardPendente.fromJson(Map<String, dynamic> j) => CardPendente(
    app: j['app'] as String? ?? '',
    quandoMs: (j['quandoMs'] as num?)?.toInt() ?? 0,
    categoria: j['categoria'] as String? ?? '',
    valor: (j['valor'] as num?)?.toDouble() ?? 0,
    kmIda: (j['kmIda'] as num?)?.toDouble() ?? 0,
    kmDestino: (j['kmDestino'] as num?)?.toDouble() ?? 0,
    tempoMin: (j['tempoMin'] as num?)?.toInt() ?? 0,
    tempoIdaMin: (j['tempoIdaMin'] as num?)?.toInt() ?? 0,
    paradas: (j['paradas'] as num?)?.toInt() ?? 0,
    bairroEmbarque: j['bairroEmbarque'] as String? ?? '',
    cidadeEmbarque: j['cidadeEmbarque'] as String? ?? '',
    ufEmbarque: j['ufEmbarque'] as String? ?? '',
    bairroDestino: j['bairroDestino'] as String? ?? '',
    cidadeDestino: j['cidadeDestino'] as String? ?? '',
    ufDestino: j['ufDestino'] as String? ?? '',
    valoresCandidatos: ((j['valoresCandidatos'] as List<dynamic>?) ?? const [])
        .map((e) => (e as num).toDouble())
        .toList(),
    lidoDaTela: j['lidoDaTela'] == true,
    tipoOferta: j['tipoOferta'] as String? ?? '',
    agendada: j['agendada'] == true,
    horarioAgendadoMs: (j['horarioAgendadoMs'] as num?)?.toInt() ?? 0,
    cycleId: j['cycleId'] as String? ?? '',
    captureId: j['captureId'] as String? ?? '',
    exclusivaProvada: j['exclusivaProvada'] == true,
    extracaoAmbigua: j['extracaoAmbigua'] == true,
    valorImplausivel: j['valorImplausivel'] == true,
  );
}

/// Decisões fechadas que geram tombstone.
const decisoesTombstone = {
  'consumido',
  'expirado',
  'ambiguo',
  'retroativo-consumido',
};

/// Integridade v90: decisão persistente sem PII. Quando um
/// retrato é consumido no aceite, expira ou tem casamento
/// recusado por ambiguidade, fica só hash de identidade +
/// ids técnicos + decisão fechada + validade. Reprocessar o
/// lote (falha antes de confirmar a fila nativa) ou reler o
/// mesmo card não ressuscita retrato consumido nem entrega
/// retroativo o valor que o aceite recusou por ambiguidade.
/// Sem nome, endereço, bairro ou texto de tela.
class TombstoneDecisao {
  final String hashIdentidade;
  final String app;
  final String cycleId;
  final String captureId;
  final String decisao; // ver decisoesTombstone
  final int quandoMs;
  final int expiraMs;
  const TombstoneDecisao({
    required this.hashIdentidade,
    required this.app,
    this.cycleId = '',
    this.captureId = '',
    required this.decisao,
    required this.quandoMs,
    required this.expiraMs,
  });

  factory TombstoneDecisao.deRetrato(
    CardPendente r, {
    required String decisao,
    required int agoraMs,
    Duration validade = const Duration(minutes: 45),
  }) => TombstoneDecisao(
    hashIdentidade: r.hashIdentidade,
    app: r.app,
    cycleId: r.cycleIdEfetivo,
    captureId: r.captureId,
    decisao: decisoesTombstone.contains(decisao) ? decisao : 'consumido',
    quandoMs: agoraMs,
    expiraMs: agoraMs + validade.inMilliseconds,
  );

  bool vivoEm(int agoraMs) => agoraMs <= expiraMs;

  /// Janela em que hash idêntico ainda é releitura/reprocesso
  /// da mesma aparição. Depois dela, card idêntico é oferta
  /// NOVA (mesmo valor/km/destino reofertado não pode ficar
  /// barrado pelo tombstone da aparição anterior): 65 s ainda
  /// é releitura, 120 s já é aparição nova.
  static const janelaReleituraMs = 90 * 1000;

  /// Casa retrato/captura: captureId ou cycleId igual é a
  /// mesma captura/ciclo reprocessado, sem janela. Hash igual
  /// só bloqueia dentro da janela de releitura ou quando o
  /// retrato é anterior à decisão (lote reprocessado com os
  /// timestamps originais).
  bool bloqueiaRetrato(CardPendente r) =>
      app == r.app &&
      ((captureId.isNotEmpty && captureId == r.captureId) ||
          (cycleId.isNotEmpty && cycleId == r.cycleId) ||
          (hashIdentidade == r.hashIdentidade &&
              r.quandoMs - quandoMs <= janelaReleituraMs));

  Map<String, dynamic> toJson() => {
    'hashIdentidade': hashIdentidade,
    'app': app,
    if (cycleId.isNotEmpty) 'cycleId': cycleId,
    if (captureId.isNotEmpty) 'captureId': captureId,
    'decisao': decisao,
    'quandoMs': quandoMs,
    'expiraMs': expiraMs,
  };

  factory TombstoneDecisao.fromJson(Map<String, dynamic> j) => TombstoneDecisao(
    hashIdentidade: j['hashIdentidade'] as String? ?? '',
    app: j['app'] as String? ?? '',
    cycleId: j['cycleId'] as String? ?? '',
    captureId: j['captureId'] as String? ?? '',
    decisao: j['decisao'] as String? ?? 'consumido',
    quandoMs: (j['quandoMs'] as num?)?.toInt() ?? 0,
    expiraMs: (j['expiraMs'] as num?)?.toInt() ?? 0,
  );
}

/// Candidato pontuado do motor único de casamento.
class PontuadoCasamento<T> {
  final T item;
  final double pontos;
  final int quandoMs;
  // Tem valor de card para herdar (placeholder não tem).
  final bool temValor;
  // Sequência imediata PROVADA (exclusiva provada, aceite
  // até 10 s, ordem estrita): dispensa margem, nunca o piso.
  final bool sequenciaProvada;
  const PontuadoCasamento({
    required this.item,
    required this.pontos,
    required this.quandoMs,
    this.temValor = true,
    this.sequenciaProvada = false,
  });
}

/// Decisão do motor único: escolhido ou recusa nomeada.
class DecisaoCasamento<T> {
  final T? escolhido;
  final bool ambiguo;
  // escolhido | sem-candidato | abaixo-do-piso | sem-margem |
  // placeholder-sem-bypass | sequencia-provada
  final String motivo;
  final double pontosMelhor;
  final double margem;
  const DecisaoCasamento({
    this.escolhido,
    this.ambiguo = false,
    required this.motivo,
    this.pontosMelhor = 0,
    this.margem = 0,
  });
}

/// MOTOR ÚNICO de casamento (integridade v90): aceite,
/// andamento, encerrada, retroativo e placeholder passam
/// pela MESMA decisão — piso absoluto, margem sobre o
/// segundo viável e sequência só com prova. Nenhuma porta
/// lateral casa por proximidade sozinha, e placeholder sem
/// valor nunca bypassa recusa por ambiguidade havendo
/// candidato com valor (era o descarte do card real).
DecisaoCasamento<T> decidirCasamentoPontuado<T>(
  List<PontuadoCasamento<T>> candidatos, {
  double piso = FilaOfertas.pontuacaoMinimaConfianca,
  double margemMinima = FilaOfertas.margemMinimaConfianca,
}) {
  if (candidatos.isEmpty) {
    return const DecisaoCasamento(motivo: 'sem-candidato');
  }
  final ordenados = List<PontuadoCasamento<T>>.of(candidatos)
    ..sort((a, b) => b.pontos.compareTo(a.pontos));
  final comValor = ordenados.where((c) => c.temValor).toList();
  if (comValor.isEmpty) {
    // Só placeholder(s): presença estrutural fora da decisão
    // financeira — nunca é escolhido, nunca herda valor,
    // cycleId ou captureId de registro. Quem chama pode usar
    // a presença só como sinal de separação sem dinheiro
    // (exceção v59), nunca como casamento.
    return const DecisaoCasamento(motivo: 'placeholder-sem-bypass');
  }
  final melhor = comValor.first;
  final segundo = comValor.length > 1 ? comValor[1] : null;
  final margem = segundo == null
      ? double.infinity
      : melhor.pontos - segundo.pontos;
  if (melhor.pontos < piso) {
    return DecisaoCasamento(
      ambiguo: true,
      motivo: 'abaixo-do-piso',
      pontosMelhor: melhor.pontos,
      margem: margem,
    );
  }
  if (melhor.sequenciaProvada) {
    return DecisaoCasamento(
      escolhido: melhor.item,
      motivo: 'sequencia-provada',
      pontosMelhor: melhor.pontos,
      margem: margem,
    );
  }
  if (segundo != null && segundo.pontos >= piso && margem <= margemMinima) {
    return DecisaoCasamento(
      ambiguo: true,
      motivo: 'sem-margem',
      pontosMelhor: melhor.pontos,
      margem: margem,
    );
  }
  return DecisaoCasamento(
    escolhido: melhor.item,
    motivo: 'escolhido',
    pontosMelhor: melhor.pontos,
    margem: margem,
  );
}

/// v70: FILA DA OFERTA — relógio de segundos, descartável,
/// separada do ciclo da corrida. Guarda retratos fechados,
/// conta RETRATOS (fonte única do contador de ofertas: mesma
/// aparição relida não conta de novo), expira retrato velho
/// sem tocar em corrida aberta e casa o aceite escolhendo um
/// retrato inteiro. Oferta expirada/recusada morre aqui e
/// nunca vira registro.
class FilaOfertas {
  FilaOfertas([
    Map<String, RetratoOferta> iniciais = const {},
    List<TombstoneDecisao> tombstonesIniciais = const [],
  ]) : _retratos = Map.of(iniciais),
       _tombstones = List.of(tombstonesIniciais) {
    _reconstruirIndices();
  }

  final Map<String, RetratoOferta> _retratos;
  final List<TombstoneDecisao> _tombstones;

  // Índices para volume (100k eventos não podem virar busca
  // linear por evento): retrato por captureId e por
  // app+valor (identidade exige valor igual ou ausente),
  // tombstone por captureId/cycleId/hash.
  final _retratoPorCapture = <String, RetratoOferta>{};
  final _retratosPorAppValor = <String, List<RetratoOferta>>{};
  final _tombPorCapture = <String, List<TombstoneDecisao>>{};
  final _tombPorCycle = <String, List<TombstoneDecisao>>{};
  final _tombPorHash = <String, List<TombstoneDecisao>>{};
  int? _maisAntigoImediatoMs;
  int? _proximaExpiracaoTombstoneMs;

  /// Limiar de poda de tombstones EXPIRADOS. Tombstone vivo
  /// NUNCA é removido pelo teto (reauditoria 2 item 11):
  /// rajada acima do limiar mantém todas as decisões vivas
  /// até expirarem; só expirado sai.
  static const tetoTombstones = 5000;

  static String _chaveAppValor(String app, double valor) =>
      '$app|${valor.toStringAsFixed(2)}';

  void _reconstruirIndices() {
    _retratoPorCapture.clear();
    _retratosPorAppValor.clear();
    _maisAntigoImediatoMs = null;
    for (final r in _retratos.values) {
      _indexarRetrato(r);
    }
    _reconstruirIndiceTombstones();
  }

  void _indexarRetrato(RetratoOferta r) {
    if (r.captureId.isNotEmpty) _retratoPorCapture[r.captureId] = r;
    _retratosPorAppValor
        .putIfAbsent(_chaveAppValor(r.app, r.valor), () => [])
        .add(r);
    if (!r.agendada &&
        (_maisAntigoImediatoMs == null ||
            r.quandoMs < _maisAntigoImediatoMs!)) {
      _maisAntigoImediatoMs = r.quandoMs;
    }
  }

  void _reconstruirIndiceTombstones() {
    _tombPorCapture.clear();
    _tombPorCycle.clear();
    _tombPorHash.clear();
    _proximaExpiracaoTombstoneMs = null;
    for (final t in _tombstones) {
      _indexarTombstone(t);
    }
  }

  void _indexarTombstone(TombstoneDecisao t) {
    if (t.captureId.isNotEmpty) {
      _tombPorCapture.putIfAbsent(t.captureId, () => []).add(t);
    }
    if (t.cycleId.isNotEmpty) {
      _tombPorCycle.putIfAbsent(t.cycleId, () => []).add(t);
    }
    _tombPorHash.putIfAbsent(t.hashIdentidade, () => []).add(t);
    if (_proximaExpiracaoTombstoneMs == null ||
        t.expiraMs < _proximaExpiracaoTombstoneMs!) {
      _proximaExpiracaoTombstoneMs = t.expiraMs;
    }
  }

  /// Candidatos de mesma identidade possível: mesmo app e
  /// valor igual, ou valor ausente de um dos lados.
  List<RetratoOferta> _candidatosIdentidade(RetratoOferta r) {
    final vistos = <RetratoOferta>{};
    final saida = <RetratoOferta>[];
    void juntar(List<RetratoOferta>? lista) {
      if (lista == null) return;
      for (final c in lista) {
        if (vistos.add(c)) saida.add(c);
      }
    }

    juntar(_retratosPorAppValor[_chaveAppValor(r.app, r.valor)]);
    juntar(_retratosPorAppValor[_chaveAppValor(r.app, 0)]);
    if (r.valor <= 0) {
      // Retrato sem valor pode enriquecer qualquer valor do
      // app: só neste caso varre os baldes do app.
      for (final e in _retratosPorAppValor.entries) {
        if (e.key.startsWith('${r.app}|')) juntar(e.value);
      }
    }
    return saida;
  }

  /// Tombstones vivos (decisão persistente sem PII).
  List<TombstoneDecisao> get tombstones => List.unmodifiable(_tombstones);

  void registrarTombstone(TombstoneDecisao t) {
    final existentes = _tombPorHash[t.hashIdentidade] ?? const [];
    final duplicado = existentes.any(
      (e) => e.captureId == t.captureId && e.decisao == t.decisao,
    );
    if (duplicado) return;
    _tombstones.add(t);
    _indexarTombstone(t);
    if (_tombstones.length > tetoTombstones &&
        _proximaExpiracaoTombstoneMs != null &&
        _proximaExpiracaoTombstoneMs! <= t.quandoMs) {
      // Poda só de expirado; vivo fica mesmo acima do limiar.
      final antes = _tombstones.length;
      _tombstones.removeWhere((e) => !e.vivoEm(t.quandoMs));
      if (_tombstones.length != antes) _reconstruirIndiceTombstones();
    }
  }

  /// Tombstone vivo que bloqueia este retrato, se houver.
  /// [decisoes] restringe o escopo (ambíguo bloqueia
  /// retroativo/registro duplicado, não aceite futuro com
  /// evidência nova). Busca indexada por captura/ciclo/hash.
  TombstoneDecisao? tombstonePara(CardPendente r, {Set<String>? decisoes}) {
    final candidatos = <TombstoneDecisao>{
      ...?_tombPorCapture[r.captureId],
      ...?_tombPorCycle[r.cycleId],
      ...?_tombPorHash[r.hashIdentidade],
    };
    for (final t in candidatos) {
      if (!t.vivoEm(r.quandoMs)) continue;
      if (decisoes != null && !decisoes.contains(t.decisao)) continue;
      if (t.bloqueiaRetrato(r)) return t;
    }
    return null;
  }

  /// Retratos novos registrados nesta fila (aparições).
  int retratosContados = 0;

  /// Retratos expirados pelo relógio da oferta.
  int expirados = 0;

  /// Snapshot dos retratos expirados na última chamada, para
  /// observabilidade de candidatos estruturais sem aceite.
  List<RetratoOferta> retratosExpiradosUltimaChamada = const [];

  /// Última chamada a [escolherCasamento] recusou por falta de
  /// confiança havendo candidato (sem margem entre viáveis ou
  /// melhor abaixo do piso). Quem chama etiqueta
  /// aceite-ambiguo em vez de aceite-sem-retrato.
  bool ultimoCasamentoAmbiguo = false;

  /// Última decisão do motor único (motivo fechado), para
  /// etiqueta/tombstone sem recalcular.
  String ultimoMotivoCasamento = '';

  /// Confiança mínima para herdar cycleId (bloqueador GPT
  /// 30/12): piso absoluto da pontuação e margem mínima sobre
  /// o segundo candidato. Base de card com valor é 100;
  /// conflito de categoria -40 e recência até -30 deixam o
  /// casamento legítimo provado (v70, categoria diversa na
  /// tela de aceite) em 30 — piso 25 não o quebra. Margem >30:
  /// recência sozinha (teto 30) nunca decide entre dois cards
  /// viáveis; evidência comparável decide (categoria +20/-40
  /// = 60, nota +40/-40 = 80, valor exato +40).
  static const double pontuacaoMinimaConfianca = 25;
  static const double margemMinimaConfianca = 30;

  /// v71 CAS: quantos placeholders o último [registrar]
  /// removeu ao entrar retrato pontuado. Só etiqueta; a
  /// remoção é a regra v67 já existente.
  int placeholdersRemovidosUltimoRegistro = 0;

  Map<String, RetratoOferta> get mapa => Map.unmodifiable(_retratos);
  Iterable<MapEntry<String, RetratoOferta>> get entries => _retratos.entries;
  Iterable<RetratoOferta> get values => _retratos.values;
  bool get isEmpty => _retratos.isEmpty;

  RetratoOferta? buscarMesmaIdentidade(RetratoOferta r) {
    // Vínculo captura-ciclo primeiro: mesma captura é a mesma
    // aparição mesmo se outro retrato tem identidade parecida.
    final porCapture = _retratoPorCapture[r.captureId];
    if (porCapture != null && porCapture.app == r.app) return porCapture;
    for (final e in _candidatosIdentidade(r)) {
      if (e.mesmaIdentidadeQue(r)) return e;
    }
    return null;
  }

  void remove(String chave) {
    if (_retratos.remove(chave) != null) _reconstruirIndices();
  }

  void removeWhere(bool Function(String, RetratoOferta) teste) {
    final antes = _retratos.length;
    _retratos.removeWhere(teste);
    if (_retratos.length != antes) _reconstruirIndices();
  }

  /// Último registrar recusado por tombstone (decisão já
  /// tomada sobre este card/captura). Quem chama etiqueta.
  bool ultimoRegistroTombstone = false;

  /// Registra um retrato fechado. Mesma captura é sempre a
  /// mesma aparição. Identidade idêntica relida em até 90 s é
  /// releitura (65 s não duplica); identidade idêntica depois
  /// de 90 s é aparição NOVA (120 s conta, cycleId novo,
  /// substitui a antiga idêntica em vez de colapsar nela).
  /// Agendada deduplica pelo horário, sem janela. Placeholder
  /// vazio é substituído quando chega dado identificador.
  /// Tombstone bloqueia ressurreição no reprocessamento.
  bool registrar(RetratoOferta retrato) {
    placeholdersRemovidosUltimoRegistro = 0;
    ultimoRegistroTombstone = false;
    if (!retrato.semDadosDeIdentidade &&
        tombstonePara(
              retrato,
              decisoes: const {'consumido', 'expirado', 'retroativo-consumido'},
            ) !=
            null) {
      ultimoRegistroTombstone = true;
      return false;
    }
    // Mesma captura é a mesma aparição, mas não significa
    // descartar a leitura posterior: o OCR pode completar campos
    // que a árvore de acessibilidade não expôs. Mescla somente
    // lacunas, preserva ciclo/proveniência original e não deixa
    // conflito de OCR sobrescrever dado já conhecido.
    final mesmaCaptura = _retratoPorCapture[retrato.captureId];
    if (mesmaCaptura != null && mesmaCaptura.app == retrato.app) {
      final mesclado = mesmaCaptura.complementarCom(retrato);
      if (!identical(mesclado, mesmaCaptura)) {
        String? chave;
        for (final e in _retratos.entries) {
          if (identical(e.value, mesmaCaptura)) {
            chave = e.key;
            break;
          }
        }
        if (chave != null) {
          _retratos.remove(chave);
          final chaveAtualizada =
              '${mesclado.chaveRetrato}|${mesclado.quandoMs}';
          _retratos[chaveAtualizada] = mesclado;
          _reconstruirIndices();
        }
      }
      return false;
    }
    // Placeholder sem dados de identidade não coexiste com
    // retrato identificado do mesmo app na janela de aparição.
    if (!retrato.semDadosDeIdentidade && !retrato.agendada) {
      final antes = _retratos.length;
      _retratos.removeWhere(
        (k, c) =>
            c.app == retrato.app &&
            !c.agendada &&
            c.semDadosDeIdentidade &&
            (retrato.quandoMs - c.quandoMs).abs() <=
                const Duration(seconds: 60).inMilliseconds,
      );
      placeholdersRemovidosUltimoRegistro = antes - _retratos.length;
      if (placeholdersRemovidosUltimoRegistro > 0) _reconstruirIndices();
    }
    final substituidas = <RetratoOferta>[];
    for (final existente in _candidatosIdentidade(retrato)) {
      if (!existente.mesmaIdentidadeQue(retrato)) continue;
      final placeholdersVazios =
          existente.semDadosDeIdentidade && retrato.semDadosDeIdentidade;
      final distanciaMs = retrato.quandoMs - existente.quandoMs;
      if (placeholdersVazios) {
        if (distanciaMs.abs() < const Duration(seconds: 10).inMilliseconds) {
          return false;
        }
        continue;
      }
      if (retrato.agendada) return false;
      // Releitura (até 90 s) ou lote antigo reprocessado
      // (timestamp anterior): mesma aparição.
      if (distanciaMs <= TombstoneDecisao.janelaReleituraMs) return false;
      // Nova idêntica: a antiga sai, a nova entra com ciclo
      // próprio — nunca dois candidatos gêmeos margem zero.
      substituidas.add(existente);
    }
    if (substituidas.isNotEmpty) {
      _retratos.removeWhere((k, c) => substituidas.contains(c));
      _reconstruirIndices();
    }
    // Uma tela sem dados pode permanecer aberta por horas. A janela
    // de 10 s evita colapsar aparicoes novas, mas so reter os tres
    // placeholders mais recentes por app limita o crescimento sem
    // tocar em retratos com identidade ou valor.
    if (retrato.semDadosDeIdentidade) {
      final vaziosDoApp =
          _retratos.entries
              .where(
                (e) =>
                    e.value.app == retrato.app && e.value.semDadosDeIdentidade,
              )
              .toList()
            ..sort((a, b) => a.value.quandoMs.compareTo(b.value.quandoMs));
      var removeu = false;
      while (vaziosDoApp.length >= 3) {
        _retratos.remove(vaziosDoApp.removeAt(0).key);
        removeu = true;
      }
      if (removeu) _reconstruirIndices();
    }
    _retratos['${retrato.chaveRetrato}|${retrato.quandoMs}'] = retrato;
    _indexarRetrato(retrato);
    retratosContados++;
    return true;
  }

  /// Relógio da oferta: retrato imediato velho expira e sai
  /// da fila sem tocar no ciclo. Agendada tem relógio próprio
  /// (horário marcado) e nunca expira por aqui. Caminho rápido
  /// por volume: sem retrato vencido nem tombstone expirado,
  /// não varre nada (chamado a cada evento).
  int expirar(int agoraMs, {Duration validade = const Duration(minutes: 30)}) {
    final temRetratoVencido =
        _maisAntigoImediatoMs != null &&
        agoraMs - _maisAntigoImediatoMs! > validade.inMilliseconds;
    final temTombstoneExpirado =
        _proximaExpiracaoTombstoneMs != null &&
        agoraMs > _proximaExpiracaoTombstoneMs!;
    if (!temRetratoVencido && !temTombstoneExpirado) {
      retratosExpiradosUltimaChamada = const [];
      return 0;
    }
    var removidos = 0;
    if (temRetratoVencido) {
      final chavesExpiradas = _retratos.entries
          .where(
            (e) =>
                !e.value.agendada &&
                agoraMs - e.value.quandoMs > validade.inMilliseconds,
          )
          .map((e) => e.key)
          .toList();
      retratosExpiradosUltimaChamada = [
        for (final chave in chavesExpiradas) _retratos[chave]!,
      ];
      for (final chave in chavesExpiradas) {
        final expirado = _retratos.remove(chave)!;
        if (!expirado.semDadosDeIdentidade) {
          registrarTombstone(
            TombstoneDecisao.deRetrato(
              expirado,
              decisao: 'expirado',
              agoraMs: agoraMs,
              // Curto: só barra reprocessamento do lote; card
              // idêntico reofertado depois volta a ser oferta.
              validade: const Duration(minutes: 15),
            ),
          );
        }
      }
      removidos = chavesExpiradas.length;
      expirados += removidos;
      _reconstruirIndices();
    } else {
      retratosExpiradosUltimaChamada = const [];
    }
    if (temTombstoneExpirado) {
      final antes = _tombstones.length;
      _tombstones.removeWhere((t) => !t.vivoEm(agoraMs));
      if (_tombstones.length != antes) _reconstruirIndiceTombstones();
    }
    return removidos;
  }

  /// Casamento candidato × aceite: pontua cada retrato por
  /// tempo/distância/categoria/valor/nota/selos/recência e
  /// devolve UM retrato inteiro. Nota/selos só pontuam aqui e
  /// morrem no descarte — nunca persistem.
  RetratoOferta? escolherCasamento(LeituraTela leitura, int quandoMs) {
    ultimoCasamentoAmbiguo = false;
    final pontuados = <(RetratoOferta, double)>[];
    for (final c in _retratos.values) {
      if (c.app != leitura.app || c.agendada) continue;
      // Conflito de categoria penaliza (-40 abaixo) mas não
      // exclui: a tela de aceite pode exibir categoria diversa
      // da do card (cenário v70), e excluir perderia o valor
      // de casamento legítimo. Único candidato de outra
      // categoria ainda casa (30 >= piso 25); com rival viável
      // sem margem, o casamento é recusado como ambíguo.
      // Um retrato muito posterior ao aceite não pode vencer por
      // receber idade negativa (que antes aumentava sua pontuação).
      // No aceite, a janela espelha o descarte de cards >10 min e
      // tolera até 60 s entre capturas quase simultâneas. Em
      // andamento/encerrada a corrida dura: o card confirma mesmo
      // dezenas de minutos depois (v40/v66), limitado pela
      // retenção de 30 min da fila — aplicar os 10 min do aceite
      // aqui fazia o fechamento perder o valor do card.
      final idadeMs = quandoMs - c.quandoMs;
      final janelaMaximaMs = leitura.fase == FaseCorrida.aceita
          ? const Duration(minutes: 10).inMilliseconds
          : const Duration(minutes: 30).inMilliseconds;
      if (idadeMs < -const Duration(seconds: 60).inMilliseconds ||
          idadeMs > janelaMaximaMs) {
        continue;
      }
      var pontos = 0.0;
      // v67: retrato com valor/km/tempo é o card de verdade;
      // placeholder sem valor nunca vence empate contra o OCR.
      if (c.valor > 0) pontos += 100;
      if (c.kmIda + c.kmDestino > 0) pontos += 10;
      if (c.tempoMin + c.tempoIdaMin > 0) pontos += 5;
      if (c.lidoDaTela && c.valor > 0) pontos += 5;
      if (c.notaPassageiro > 0 && leitura.notaPassageiro > 0) {
        pontos += (c.notaPassageiro - leitura.notaPassageiro).abs() < 0.01
            ? 40
            : -40;
      }
      if (c.viagensPassageiro > 0 && leitura.viagensPassageiro > 0) {
        pontos += c.viagensPassageiro == leitura.viagensPassageiro ? 20 : -10;
      }
      if (c.passageiroVerificado && leitura.passageiroVerificado) {
        pontos += 10;
      }
      if (c.categoria.isNotEmpty && leitura.categoria.isNotEmpty) {
        // Categoria conflitante e evidência negativa: não basta
        // deixar de premiar a coincidência, pois um card recente
        // de outra categoria poderia vencer um card correto mais antigo.
        pontos += c.categoria == leitura.categoria ? 20 : -40;
      }
      if (c.valor > 0 && leitura.valor > 0) {
        final diferenca = (c.valor - leitura.valor).abs();
        pontos -= diferenca;
        // Valor comparável exato é evidência forte de identidade,
        // não só ausência de penalidade.
        if (diferenca < 0.01) pontos += 40;
      }
      if (c.kmIda > 0 && leitura.kmIda > 0) {
        pontos -= (c.kmIda - leitura.kmIda).abs();
      }
      if (c.kmDestino > 0 && leitura.kmDestino > 0) {
        final diffKmDest = (c.kmDestino - leitura.kmDestino).abs();
        pontos += diffKmDest <= 0.2 ? 25 : -diffKmDest * 2;
      }
      if (c.tempoIdaMin > 0 && leitura.tempoIdaMin > 0) {
        pontos -= (c.tempoIdaMin - leitura.tempoIdaMin).abs() / 2;
      }
      // Destino/embarque pontuam (furo v90 nº 8): bairro é
      // evidência comparável, conflito é evidência contra.
      bool mesmoLocal(String a, String b) =>
          a.isNotEmpty &&
          b.isNotEmpty &&
          a.trim().toLowerCase() == b.trim().toLowerCase();
      bool localConflita(String a, String b) =>
          a.isNotEmpty &&
          b.isNotEmpty &&
          a.trim().toLowerCase() != b.trim().toLowerCase();
      if (mesmoLocal(c.bairroDestino, leitura.bairroDestino)) pontos += 30;
      if (localConflita(c.bairroDestino, leitura.bairroDestino)) {
        pontos -= 30;
      }
      if (mesmoLocal(c.bairroEmbarque, leitura.bairroEmbarque)) pontos += 20;
      if (localConflita(c.bairroEmbarque, leitura.bairroEmbarque)) {
        pontos -= 20;
      }
      // Extração ambígua e tipo desconhecido não provam
      // identidade: penalizam e nunca dispensam margem.
      if (c.extracaoAmbigua) pontos -= 20;
      if (leitura.extracaoAmbigua) pontos -= 10;
      if (c.tipoOferta == 'desconhecida') pontos -= 10;
      final idadeSeg = idadeMs / 1000;
      pontos -= idadeSeg > 30 ? 30 : idadeSeg.abs();
      pontuados.add((c, pontos));
    }
    if (pontuados.isEmpty) {
      ultimoMotivoCasamento = 'sem-candidato';
      return null;
    }
    // F2 (investigação 31/12): radar/lista anterior envenenava
    // a exclusiva posterior — aceitar em >10 s (o normal)
    // virava aceite-ambiguo R$ 0 porque o retrato de vitrine
    // rivalizava em margem com a oferta única provada.
    // Exclusiva provada na tela é evidência de que a vitrine
    // anterior morreu: radar/lista do mesmo app anteriores a
    // ela expiram aqui (tombstone expirado, releitura não
    // ressuscita) e saem da pontuação. Radar/lista POSTERIOR
    // à exclusiva não é tocado — pode ser a oferta atual.
    final exclusivasProvadas = pontuados
        .where(
          (p) =>
              p.$1.exclusivaProvada &&
              p.$1.tipoOferta == 'exclusiva' &&
              p.$1.valor > 0 &&
              !p.$1.extracaoAmbigua,
        )
        .toList();
    if (exclusivasProvadas.isNotEmpty) {
      final exclusivaMaisRecente = exclusivasProvadas
          .map((p) => p.$1.quandoMs)
          .reduce((a, b) => a > b ? a : b);
      final vitrinesMortas = pontuados
          .where(
            (p) =>
                (p.$1.tipoOferta == 'radar' || p.$1.tipoOferta == 'lista') &&
                p.$1.quandoMs < exclusivaMaisRecente,
          )
          .map((p) => p.$1)
          .toList();
      if (vitrinesMortas.isNotEmpty) {
        pontuados.removeWhere((p) => vitrinesMortas.contains(p.$1));
        _retratos.removeWhere((k, c) => vitrinesMortas.contains(c));
        _reconstruirIndices();
        for (final morta in vitrinesMortas) {
          if (morta.semDadosDeIdentidade) continue;
          registrarTombstone(
            TombstoneDecisao.deRetrato(
              morta,
              decisao: 'expirado',
              agoraMs: quandoMs,
              validade: const Duration(minutes: 15),
            ),
          );
        }
      }
    }
    // Vínculo captura-ciclo: leitura cuja captura é a mesma
    // do retrato (OCR vinculado à captura original) casa com
    // ELE, não com o mais pontuado por proximidade. Placeholder
    // não entra: captura sem identidade não vira dinheiro.
    if (leitura.captureId.isNotEmpty) {
      for (final (c, _) in pontuados) {
        if (c.captureId == leitura.captureId && !c.semDadosDeIdentidade) {
          ultimoMotivoCasamento = 'escolhido';
          ultimoCasamentoAmbiguo = false;
          return c;
        }
      }
    }
    pontuados.sort((a, b) => b.$2.compareTo(a.$2));
    final (melhor, _) = pontuados.first;
    // Sequência imediata só com evidência de substituição
    // (reauditoria GPT 30/12 + integridade v90): tipo
    // 'exclusiva' sem prova positiva não basta — exige
    // exclusivaProvada (Aceitar/selo vistos sem
    // Selecionar/Escolher), sem extração ambígua, aceite até
    // 10 s depois e ordem de exibição estrita sobre todo
    // rival viável. Dispensa a margem, nunca o piso.
    final idadeMelhorMs = quandoMs - melhor.quandoMs;
    final sequenciaProvada =
        leitura.fase == FaseCorrida.aceita &&
        melhor.valor > 0 &&
        melhor.exclusivaProvada &&
        melhor.tipoOferta == 'exclusiva' &&
        !melhor.extracaoAmbigua &&
        !leitura.extracaoAmbigua &&
        idadeMelhorMs >= 0 &&
        idadeMelhorMs <= const Duration(seconds: 10).inMilliseconds &&
        pontuados.every(
          (p) =>
              identical(p.$1, melhor) ||
              p.$1.valor <= 0 ||
              p.$2 < pontuacaoMinimaConfianca ||
              p.$1.quandoMs < melhor.quandoMs,
        );
    final decisao = decidirCasamentoPontuado<CardPendente>([
      for (final (c, pontos) in pontuados)
        PontuadoCasamento<CardPendente>(
          item: c,
          pontos: pontos,
          quandoMs: c.quandoMs,
          temValor: c.valor > 0,
          sequenciaProvada: sequenciaProvada && identical(c, melhor),
        ),
    ]);
    ultimoMotivoCasamento = decisao.motivo;
    ultimoCasamentoAmbiguo = decisao.ambiguo;
    if (decisao.motivo == 'placeholder-sem-bypass') {
      // Presença estrutural devolvida só como sinal: quem
      // chama nunca confirma dinheiro com ela (gate no
      // processador); separação v59 sem valor é o único uso.
      final placeholders = pontuados.where((p) => p.$1.valor <= 0).toList()
        ..sort((a, b) => b.$1.quandoMs.compareTo(a.$1.quandoMs));
      return placeholders.isEmpty ? null : placeholders.first.$1;
    }
    if (decisao.ambiguo) {
      // Decisão persistente: o valor recusado por
      // ambiguidade não volta pela porta retroativa.
      for (final (c, pontos) in pontuados) {
        if (c.valor > 0 && pontos >= pontuacaoMinimaConfianca) {
          registrarTombstone(
            TombstoneDecisao.deRetrato(
              c,
              decisao: 'ambiguo',
              agoraMs: quandoMs,
            ),
          );
        }
      }
    }
    return decisao.escolhido;
  }

  /// Escolhido casou: retratos imediatos do app morrem aqui
  /// (nota/selos junto) e deixam tombstone consumido, para
  /// reprocessamento não ressuscitar o que o aceite já
  /// consumiu. Agendadas coexistem e ficam.
  void descartarImediatosDoApp(String app, {int? agoraMs}) {
    final mortos = _retratos.values
        .where((c) => c.app == app && !c.agendada)
        .toList();
    _retratos.removeWhere((k, c) => c.app == app && !c.agendada);
    if (mortos.isNotEmpty) _reconstruirIndices();
    for (final c in mortos) {
      if (c.semDadosDeIdentidade) continue;
      registrarTombstone(
        TombstoneDecisao.deRetrato(
          c,
          decisao: 'consumido',
          agoraMs: agoraMs ?? c.quandoMs,
        ),
      );
    }
  }
}

/// v70: FILA DO CICLO — aceite→embarque→andamento→
/// fechamento, relógio de minutos/horas, separada da fila da
/// oferta. Drena na ordem global dos eventos (oferta vista
/// antes do aceite casa antes dele); a separação é de
/// armazenamento e relógio, nunca de reordenação que possa
/// fazer aceite passar na frente do retrato.
class FilaCiclo {
  final List<EventoLeitura> _fila = [];
  int processados = 0;

  void enfileirar(EventoLeitura evento) => _fila.add(evento);

  EventoLeitura? drenarUm() {
    if (_fila.isEmpty) return null;
    processados++;
    return _fila.removeAt(0);
  }

  int get pendentes => _fila.length;
}

/// Resultado do processamento com cards pendentes (v40).
class ResultadoProcessamento {
  final List<Corrida> tocadas;
  final Map<String, CardPendente> cardsPendentes;
  // Divergências card × valor final, já mascaradas (só app e
  // valores) para o log de diagnóstico.
  final List<String> divergencias;
  // v42: linhas mascaradas pro log (card capturado, espera que
  // fechou) — só app/valor/km/tempo, sem nome/endereço. Sem
  // isso ele não tem como conferir a captura no log.
  final List<String> avisos;
  // Quantos registros nasceram com valor capturado do card.
  final int valoresDoCard;
  // v44: quantos nasceram com valor lido da tela (OCR).
  final int valoresLidosDaTela;
  // v70: retratos de oferta registrados (aparições contadas
  // na fonte única, a fila da oferta), retratos expirados
  // pelo relógio da oferta e eventos que o detector barato
  // não farejou (leitura pesada dormiu).
  final int retratosOferta;
  final int ofertasExpiradas;
  final int eventosSemFarejo;
  // v71 observabilidade: falhas etiquetadas (CLS/ENT/CAS/FCH)
  // nos pontos de descarte/divergência que já existiam. Só
  // registro — nenhuma decisão do processador muda por elas.
  final List<FalhaEtiquetada> falhas;
  // Decisões persistentes sem PII para o próximo lote
  // (consumido/expirado/ambíguo/retroativo).
  final List<TombstoneDecisao> tombstones;
  const ResultadoProcessamento({
    this.tocadas = const [],
    this.cardsPendentes = const {},
    this.divergencias = const [],
    this.avisos = const [],
    this.valoresDoCard = 0,
    this.valoresLidosDaTela = 0,
    this.retratosOferta = 0,
    this.ofertasExpiradas = 0,
    this.eventosSemFarejo = 0,
    this.falhas = const [],
    this.tombstones = const [],
  });
}

/// Ordena cronologicamente sem perder a ordem de chegada em
/// timestamps iguais (captura e aceite podem compartilhar 1 ms).
List<EventoLeitura> ordenarEventosLeitura(List<EventoLeitura> eventos) {
  final ordenados = eventos.asMap().entries.toList()
    ..sort((a, b) {
      final porTempo = a.value.quando.compareTo(b.value.quando);
      return porTempo != 0 ? porTempo : a.key.compareTo(b.key);
    });
  return ordenados.map((e) => e.value).toList();
}

/// Decisão retroativa do motor único.
class DecisaoRetroativo {
  final Corrida? corrida;
  final bool ambiguo;
  final String motivo;
  const DecisaoRetroativo({
    this.corrida,
    this.ambiguo = false,
    required this.motivo,
  });
}

/// Card atrasado (OCR concluiu depois do aceite) passa pelo
/// MESMO motor do aceite: piso, margem entre corridas
/// candidatas e evidência comparável (categoria, destino,
/// km, valor). Proximidade temporal sozinha não casa — era
/// a porta dos fundos que entregava o valor recusado por
/// ambiguidade e o card da encadeada à corrida errada.
/// Tipo lista/radar/desconhecida e extração ambígua
/// penalizam: não provam que este era o card aceito.
DecisaoRetroativo decidirCorridaParaCardAtrasado({
  required List<Corrida> corridas,
  required LeituraTela leitura,
  required int quandoMs,
}) {
  final candidatos = <PontuadoCasamento<Corrida>>[];
  var temporaisSemIdentidade = 0;
  // Volume: corridas chegam em ordem cronológica (pipeline
  // anexa, repositório ordena); varre do fim e para antes da
  // janela — oferta não pode custar O(histórico).
  for (final corrida in corridas.reversed) {
    if (corrida.inicioMs > 0 && corrida.inicioMs < quandoMs - 60000) {
      break;
    }
    if (!corrida.automatica || corrida.origem != leitura.app) continue;
    if ((corrida.valorDoCard && corrida.valor > 0) ||
        corrida.agendada ||
        corrida.cancelada) {
      continue;
    }
    if (corrida.inicioMs <= 0) continue;
    // Card visto até 10 min antes do aceite ou até 60 s
    // depois (OCR atrasado); fora disso não é deste aceite.
    final diff = corrida.inicioMs - quandoMs;
    if (diff < -60000 || diff > 10 * 60 * 1000) continue;
    // Card novo visto com a corrida já em andamento (sinal
    // posterior ao aceite) é oferta encadeada/recusada, não
    // OCR atrasado do card aceito: não aplica na anterior.
    if (corrida.atualizadaMs > corrida.inicioMs + 120000 &&
        quandoMs > corrida.atualizadaMs) {
      continue;
    }
    // Tempo NÃO inicia pontuação: proximidade temporal é só
    // janela e penalidade. Sem evidência de identidade
    // comparável (captura, categoria, destino, embarque, km
    // ou valor iguais), candidato único também é recusado —
    // era o card de outra corrida entrando pelo relógio.
    var pontos = 0.0;
    // Identidade forte: captura, ou >=2 evidências
    // independentes (destino/embarque/km/valor). Categoria
    // sozinha NÃO aprova (reauditoria 2 item 1): corridas
    // sucessivas da mesma categoria são o caso comum.
    var evidencias = 0;
    var capturaIgual = false;
    if (leitura.captureId.isNotEmpty &&
        corrida.captureId.isNotEmpty &&
        leitura.captureId == corrida.captureId) {
      pontos += 100;
      capturaIgual = true;
    }
    if (leitura.categoria.isNotEmpty && corrida.categoria.isNotEmpty) {
      if (leitura.categoria.toLowerCase() == corrida.categoria.toLowerCase()) {
        pontos += 30;
      } else {
        // Conflito de categoria no retroativo é evidência
        // forte contra: só destino/km comparáveis vencem.
        pontos -= 80;
      }
    }
    bool mesmoLocal(String a, String b) =>
        a.isNotEmpty &&
        b.isNotEmpty &&
        a.trim().toLowerCase() == b.trim().toLowerCase();
    bool localConflita(String a, String b) =>
        a.isNotEmpty &&
        b.isNotEmpty &&
        a.trim().toLowerCase() != b.trim().toLowerCase();
    if (mesmoLocal(leitura.bairroDestino, corrida.bairroDestino)) {
      pontos += 50;
      evidencias++;
    }
    if (localConflita(leitura.bairroDestino, corrida.bairroDestino)) {
      pontos -= 50;
    }
    if (mesmoLocal(leitura.bairroEmbarque, corrida.bairroEmbarque)) {
      pontos += 35;
      evidencias++;
    }
    if (localConflita(leitura.bairroEmbarque, corrida.bairroEmbarque)) {
      pontos -= 35;
    }
    final kmCard = leitura.kmIda + leitura.kmDestino;
    final kmCorrida = corrida.kmIda + corrida.kmDestino;
    if (kmCard > 0 && kmCorrida > 0) {
      pontos -= (kmCard - kmCorrida).abs() * 2;
      if ((kmCard - kmCorrida).abs() < 0.2) {
        pontos += 35;
        evidencias++;
      }
    }
    if (corrida.valor > 0 && leitura.valor > 0) {
      final d = (corrida.valor - leitura.valor).abs();
      pontos -= d;
      if (d < 0.01) {
        pontos += 70;
        evidencias++;
      }
    }
    final temIdentidade = capturaIgual || evidencias >= 2;
    if (!temIdentidade) {
      temporaisSemIdentidade++;
      continue;
    }
    if (leitura.tipoOferta == 'lista' ||
        leitura.tipoOferta == 'radar' ||
        leitura.tipoOferta == 'desconhecida') {
      pontos -= 30;
    }
    if (leitura.extracaoAmbigua) pontos -= 20;
    if (leitura.cardAmbiguo) pontos -= 20;
    // Recência é só penalidade proporcional: separa candidatas
    // com a mesma identidade quando a distância é grande;
    // segundos de diferença não decidem.
    final distanciaSeg = diff.abs() / 1000;
    final penalidadeRecencia = distanciaSeg / 10;
    pontos -= penalidadeRecencia > 60 ? 60 : penalidadeRecencia;
    candidatos.add(
      PontuadoCasamento<Corrida>(
        item: corrida,
        pontos: pontos,
        quandoMs: corrida.inicioMs,
        temValor: leitura.valor > 0,
      ),
    );
  }
  if (candidatos.isEmpty && temporaisSemIdentidade > 0) {
    return const DecisaoRetroativo(ambiguo: true, motivo: 'sem-identidade');
  }
  final decisao = decidirCasamentoPontuado<Corrida>(candidatos);
  return DecisaoRetroativo(
    corrida: decisao.escolhido,
    ambiguo: decisao.ambiguo,
    motivo: decisao.motivo,
  );
}

/// Pontuação de identidade de agendada (card ou compromisso)
/// contra a tela de aceite/cancelamento: horário, valor,
/// categoria, destino/embarque e captura comparáveis. Sem
/// identidade, pontos não nascem do relógio nem da posição
/// na fila — agendada também passa pelo motor único, nunca
/// "primeiro que couber na janela".
({double pontos, bool identidade, bool forte}) _pontuarAgendada({
  required LeituraTela leitura,
  required int horarioMs,
  required double valor,
  required String categoria,
  required String bairroDestino,
  required String bairroEmbarque,
  required String captureId,
}) {
  var pontos = 0.0;
  var identidade = false;
  // Forte: captura, horário exato, destino, embarque ou
  // valor exato. Categoria sozinha e horário perto pontuam,
  // mas não são identidade (reauditoria 2 itens 1/9).
  var forte = false;
  if (leitura.captureId.isNotEmpty && leitura.captureId == captureId) {
    pontos += 100;
    identidade = true;
    forte = true;
  }
  if (leitura.horarioAgendadoMs > 0 && horarioMs > 0) {
    final diffMin = (leitura.horarioAgendadoMs - horarioMs).abs() / 60000;
    if (diffMin == 0) {
      pontos += 70;
      identidade = true;
      forte = true;
    } else if (diffMin <= 15) {
      pontos += 50;
      identidade = true;
    } else if (diffMin <= 60) {
      pontos += 30;
      identidade = true;
    } else if (diffMin <= 120) {
      pontos += 10;
    } else {
      pontos -= 70;
    }
  }
  final valorLeitura = leitura.valor;
  if (valor > 0 && valorLeitura > 0) {
    if ((valor - valorLeitura).abs() < 0.01) {
      pontos += 50;
      identidade = true;
      forte = true;
    } else {
      pontos -= (valor - valorLeitura).abs() > 50
          ? 50
          : (valor - valorLeitura).abs();
    }
  }
  if (categoria.isNotEmpty && leitura.categoria.isNotEmpty) {
    if (categoria.toLowerCase() == leitura.categoria.toLowerCase()) {
      pontos += 30;
      identidade = true;
    } else {
      pontos -= 40;
    }
  }
  bool mesmo(String a, String b) =>
      a.isNotEmpty &&
      b.isNotEmpty &&
      a.trim().toLowerCase() == b.trim().toLowerCase();
  bool conflita(String a, String b) =>
      a.isNotEmpty &&
      b.isNotEmpty &&
      a.trim().toLowerCase() != b.trim().toLowerCase();
  if (mesmo(bairroDestino, leitura.bairroDestino)) {
    pontos += 60;
    identidade = true;
    forte = true;
  }
  if (conflita(bairroDestino, leitura.bairroDestino)) pontos -= 60;
  if (mesmo(bairroEmbarque, leitura.bairroEmbarque)) {
    pontos += 40;
    identidade = true;
    forte = true;
  }
  if (conflita(bairroEmbarque, leitura.bairroEmbarque)) pontos -= 40;
  return (pontos: pontos, identidade: identidade, forte: forte);
}

/// Compatibilidade: mesma decisão, só a corrida (null se
/// ambíguo/sem candidato). Sem [leitura], monta leitura
/// mínima dos campos legados — evidência menor, mesmo motor.
Corrida? selecionarCorridaParaCardAtrasado({
  required List<Corrida> corridas,
  required String app,
  required String categoria,
  required int quandoMs,
  LeituraTela? leitura,
}) {
  final efetiva =
      leitura ??
      LeituraTela(
        app: app,
        fase: FaseCorrida.oferta,
        categoria: categoria,
        valor: 1,
        tipoOferta: 'desconhecida',
      );
  return decidirCorridaParaCardAtrasado(
    corridas: corridas,
    leitura: efetiva,
    quandoMs: quandoMs,
  ).corrida;
}

/// Detecta um aceite forte já representado por corrida encerrada.
/// Exige que o instante do evento esteja dentro da vida registrada da
/// corrida; uma nova corrida aceita depois do fim não é suprimida.
bool aceiteJaRepresentadoPorCorridaEncerrada({
  required List<Corrida> corridas,
  required String app,
  required String categoria,
  required int eventoMs,
}) {
  return corridas.any((corrida) {
    if (!corrida.automatica ||
        corrida.origem != app ||
        corrida.rascunho ||
        corrida.cancelada ||
        corrida.inicioMs <= 0 ||
        corrida.fimMs <= 0) {
      return false;
    }
    final desdeInicio = eventoMs - corrida.inicioMs;
    if (desdeInicio.abs() > const Duration(minutes: 2).inMilliseconds) {
      return false;
    }
    if (eventoMs > corrida.fimMs) return false;
    return categoria.isEmpty ||
        corrida.categoria.isEmpty ||
        categoria.toLowerCase() == corrida.categoria.toLowerCase();
  });
}

/// Evento de fase mais antigo que o último sinal persistido da corrida
/// não pode regredir estado, horário ou fechamento. OCR de oferta é
/// tratado antes desta guarda, pois pode chegar atrasado legitimamente.
bool eventoDeCicloObsoleto({required Corrida corrida, required int eventoMs}) =>
    corrida.atualizadaMs > 0 && eventoMs < corrida.atualizadaMs;

/// Uma tela final antiga não pode reescrever uma corrida cujo
/// encerramento persistido ocorreu depois do timestamp do evento.
bool eventoAnteriorAoFechamento({
  required Corrida corrida,
  required int eventoMs,
}) => corrida.fimMs > 0 && eventoMs < corrida.fimMs;

/// Evento de andamento sem alvo nao pode criar uma corrida antiga
/// quando ja existe um ciclo conhecido do mesmo app iniciado depois.
bool andamentoAtrasadoSemAlvo({
  required List<Corrida> corridas,
  required String app,
  required int eventoMs,
}) {
  return corridas.any(
    (corrida) =>
        corrida.automatica &&
        corrida.origem == app &&
        !corrida.agendada &&
        !corrida.agendadaVencida &&
        !corrida.cancelada &&
        corrida.inicioMs > eventoMs &&
        corrida.atualizadaMs >= corrida.inicioMs,
  );
}

/// Um evento de embarque antigo sem alvo também não pode abrir um
/// segundo rascunho quando um ciclo posterior do mesmo app já foi salvo.
/// Aceites fortes sem sinal de embarque não passam por esta guarda.
bool embarqueAtrasadoSemAlvo({
  required List<Corrida> corridas,
  required String app,
  required int eventoMs,
}) {
  return corridas.any(
    (corrida) =>
        corrida.automatica &&
        corrida.origem == app &&
        !corrida.agendada &&
        !corrida.agendadaVencida &&
        !corrida.cancelada &&
        corrida.inicioMs > eventoMs &&
        corrida.atualizadaMs >= corrida.inicioMs,
  );
}

/// Identifica OCR repetido de um card já consumido por uma corrida.
/// Evita que a leitura duplicada volte à fila e seja casada com
/// um aceite futuro depois de o primeiro vínculo já ter sido feito.
bool cardRetroativoJaAssociado({
  required List<Corrida> corridas,
  required String app,
  required String categoria,
  required double valor,
  required int quandoMs,
}) {
  return corridas.any((corrida) {
    if (!corrida.automatica ||
        corrida.origem != app ||
        !corrida.valorDoCard ||
        corrida.valor <= 0 ||
        corrida.agendada ||
        corrida.cancelada ||
        corrida.inicioMs <= 0) {
      return false;
    }
    final diff = corrida.inicioMs - quandoMs;
    if (diff < -60000 || diff > 10 * 60 * 1000) return false;
    if ((corrida.valor - valor).abs() >= 0.01) return false;
    return categoria.isEmpty ||
        corrida.categoria.isEmpty ||
        categoria.toLowerCase() == corrida.categoria.toLowerCase();
  });
}

/// v75 (Marcus 28/12, regra do cronômetro): "embarque a cinco
/// minutos, passageiro nem embarcou e já está tocando outra
/// corrida, aquela não existe mais, foi cancelada, anotação no
/// lixo". Aceite novo FORTE no mesmo app muito antes do
/// embarque plausível (início + tempo de ida do card, com
/// folga pra estimativa errada), sem sinal de andamento/
/// embarque, só é possível se a anterior morreu: vira
/// `cancelada` (fora do bruto pela regra existente de
/// valorConfirmado, valor mantido no registro pra auditoria e
/// reversão na aba Corridas — nunca delete físico).
/// Encadeada legítima (janela final ~10 min do fim previsto,
/// passageiro a bordo) e zona cinzenta (entre embarque
/// plausível e janela final) fecham provisórias como hoje.
/// Sem tempo de ida o relógio sozinho não condena. Taxa de
/// cancelamento paga se mantém `fechada` marcada.
/// Limitação declarada: não há marca persistida de embarque;
/// sinal de andamento é inferido de `atualizadaMs` (última
/// tela vista) ter alcançado a janela plausível de embarque —
/// navegação até o passageiro atualizando perto do embarque
/// bloqueia o cancelamento (conservador, cai no provisório).
enum DecisaoAceiteNovo {
  canceladaAntesEmbarque,
  encadeadaJanelaFinal,
  zonaCinza,
  semTempoIda,
  sinalAndamento,
  taxaCancelamento,
  aceiteNaoForte,
}

DecisaoAceiteNovo decidirFechamentoPorAceiteNovo({
  required Corrida anterior,
  required int aceiteNovoMs,
  required bool aceiteForte,
}) {
  if (!aceiteForte) return DecisaoAceiteNovo.aceiteNaoForte;
  if (anterior.valor > 0 && anterior.categoria.contains('cancelamento')) {
    return DecisaoAceiteNovo.taxaCancelamento;
  }
  if (anterior.inicioMs <= 0 || anterior.tempoIdaMin <= 0) {
    return DecisaoAceiteNovo.semTempoIda;
  }
  final embarqueMs = anterior.inicioMs + anterior.tempoIdaMin * 60000;
  // Folga: um terço do tempo de ida, teto de 2 min — aceite
  // colado no embarque estimado não condena (pode ter chegado
  // antes e embarcado sem a tela contar).
  final folgaMs = anterior.tempoIdaMin * 20000 > 120000
      ? 120000
      : anterior.tempoIdaMin * 20000;
  // Encadeada: aceite novo na janela final do fim previsto.
  if (anterior.tempoEstimadoMin > 0) {
    final fimPrevistoMs =
        anterior.inicioMs + anterior.tempoTotalEstimadoMin * 60000;
    if (aceiteNovoMs >= embarqueMs &&
        aceiteNovoMs >= fimPrevistoMs - 10 * 60000) {
      return DecisaoAceiteNovo.encadeadaJanelaFinal;
    }
  }
  if (anterior.atualizadaMs >= embarqueMs - folgaMs) {
    return DecisaoAceiteNovo.sinalAndamento;
  }
  if (aceiteNovoMs < embarqueMs - folgaMs) {
    return DecisaoAceiteNovo.canceladaAntesEmbarque;
  }
  return DecisaoAceiteNovo.zonaCinza;
}

/// Fecha a anterior quando um aceite novo a substitui,
/// aplicando a regra do cronômetro (v75). Fora do caso
/// cancelada/taxa, é o fechamento provisório de sempre:
/// valor do card fora do bruto até confirmar.
Corrida fecharAnteriorPorAceiteNovo(
  Corrida anterior, {
  required int aceiteNovoMs,
  required bool aceiteForte,
}) {
  final decisao = decidirFechamentoPorAceiteNovo(
    anterior: anterior,
    aceiteNovoMs: aceiteNovoMs,
    aceiteForte: aceiteForte,
  );
  return switch (decisao) {
    DecisaoAceiteNovo.canceladaAntesEmbarque => anterior.copiarCom(
      status: 'cancelada',
      fimMs: aceiteNovoMs,
      reajusteAConfirmar: false,
      valorLidoDaTela: false,
    ),
    DecisaoAceiteNovo.taxaCancelamento => anterior.copiarCom(
      status: 'fechada',
      fimMs: anterior.fimMs > 0 ? anterior.fimMs : anterior.atualizadaMs,
      reajusteAConfirmar: false,
      valorLidoDaTela: false,
    ),
    _ => anterior.copiarCom(
      status: anterior.valor > 0 ? 'fechada' : 'pendente-valor',
      fimMs: anterior.fimMs > 0 ? anterior.fimMs : anterior.atualizadaMs,
      reajusteAConfirmar: anterior.reajusteAConfirmar || anterior.valor > 0,
    ),
  };
}

/// Aplica eventos de tela sobre as corridas existentes e devolve as
/// corridas automáticas criadas/atualizadas (para gravar). Regras:
/// - aceita cria rascunho; andamento atualiza o mesmo registro;
/// - encerrada fecha com o valor final (mesmo se mudou por parada);
/// - parada/reabertura de tela nunca duplica: mesma sessão;
/// - tela final reaberta atualiza a corrida fechada recente em vez
///   de criar outra.
List<Corrida> processarEventosLeitura({
  required List<Corrida> existentes,
  required List<EventoLeitura> eventos,
}) => processarEventosLeituraDetalhado(
  existentes: existentes,
  eventos: eventos,
).tocadas;

ResultadoProcessamento processarEventosLeituraDetalhado({
  required List<Corrida> existentes,
  required List<EventoLeitura> eventos,
  Map<String, CardPendente> cardsPendentes = const {},
  List<TombstoneDecisao> tombstonesIniciais = const [],
}) {
  final trabalho = List<Corrida>.of(existentes);
  final tocadas = <String, Corrida>{};
  // v70: duas filas, dois relógios. Oferta (retratos,
  // segundos, descartável) separada do ciclo (aceite→fim).
  // Drenagem na ordem global: separação nunca reordena.
  final filaOfertas = FilaOfertas(cardsPendentes, tombstonesIniciais);
  final cards = filaOfertas;
  final filaCiclo = FilaCiclo();
  const detector = DetectorOferta();
  var eventosSemFarejo = 0;
  final divergencias = <String>[];
  final avisos = <String>[];
  // v71: emissão de sigla com dedupe por lote (mesma falha
  // repetida na drenagem nasce uma vez). Só etiqueta.
  final falhas = <FalhaEtiquetada>[];
  final falhasVistas = <String>{};
  void emitirFalha(
    SiglaFalha sigla,
    String app,
    bool ocr,
    String motivo,
    DateTime quando,
    String assinatura,
  ) {
    final f = FalhaEtiquetada(
      quando: quando,
      sigla: sigla,
      pkg: app == 'Uber' ? 'uber' : '99',
      ocr: ocr,
      motivo: motivo,
      assinatura: assinatura,
    );
    final chave = '${sigla.name}|$motivo|${f.pkg}|${sigCurto(assinatura)}';
    if (falhasVistas.add(chave)) falhas.add(f);
  }

  // 30/12 rastreio: transicao explicita por ciclo, dedupe
  // por linha. So etiqueta; nenhuma decisao muda.
  final ciclosVistos = <String>{};
  // Vínculo captura-ciclo na trilha: cada transição sai com
  // a captura do evento que a gerou.
  var captureAtual = '';
  void emitirCiclo(
    String cycleId,
    DateTime quando,
    EtapaCiclo etapa,
    ResultadoCiclo resultado,
    String motivo,
  ) {
    final t = TransicaoCiclo(
      id: cycleId,
      quando: quando,
      etapa: etapa,
      resultado: resultado,
      motivo: motivo,
      captureId: captureAtual,
    );
    if (ciclosVistos.add(t.linha())) avisos.add(t.linha());
  }

  var valoresDoCard = 0;
  var valoresLidosDaTela = 0;
  // Continuidade de sessão no lote: andamento logo após
  // aceita/andamento do mesmo app, sem oferta interveniente,
  // é a mesma sessão (identidade de sequência). Andamento
  // isolado (lote novo) sem identidade forte não associa.
  final ultimaFasePorApp = <String, FaseCorrida>{};
  FaseCorrida? faseAnteriorEvento;
  for (final evento in ordenarEventosLeitura(eventos)) {
    captureAtual = evento.captureId.isNotEmpty
        ? evento.captureId
        : novoCaptureId(appDoPacote(evento.pacote) ?? '99');
    // O relógio da oferta avança em TODO evento enfileirado,
    // inclusive os que o detector barato descarta do parser pesado.
    // Isso evita reter retratos vencidos só porque a tela atual
    // não contém sinal suficiente para uma leitura completa.
    filaOfertas.expirar(evento.quando.millisecondsSinceEpoch);
    for (final candidato in filaOfertas.retratosExpiradosUltimaChamada) {
      if (candidato.tipoOferta != 'estrutural') continue;
      emitirFalha(
        SiglaFalha.cls,
        candidato.app,
        candidato.lidoDaTela,
        'card-estrutural-expirado-sem-aceite',
        evento.quando,
        '${candidato.app}|${candidato.quandoMs}|estrutural',
      );
      emitirCiclo(
        candidato.cycleIdEfetivo,
        evento.quando,
        EtapaCiclo.oferta,
        ResultadoCiclo.expirado,
        'retrato-expirado',
      );
    }
    // Etapas iniciais aguardam a identidade do ciclo (retrato
    // ou registro) para sair com o MESMO cycleId do resto.
    final etapasPendentes = <(EtapaCiclo, ResultadoCiclo, String)>[];
    void flushCiclo(String cycleId) {
      for (final (etapa, resultado, motivo) in etapasPendentes) {
        emitirCiclo(cycleId, evento.quando, etapa, resultado, motivo);
      }
      etapasPendentes.clear();
    }

    final captureIdEvento = captureAtual;
    String idEvento() => idCiclo(
      appDoPacote(evento.pacote) ?? '99',
      evento.quando,
      evento.textos.join('|'),
    );
    // v70 detector barato: sem farejo, a leitura pesada
    // (parser completo) dorme. Ciclo forte e oferta provável
    // sempre acordam — sinal forte nunca cai no portão.
    if (!detector.acordaLeituraPesada(evento.textos)) {
      eventosSemFarejo++;
      emitirCiclo(
        idEvento(),
        evento.quando,
        EtapaCiclo.capturado,
        ResultadoCiclo.descartado,
        'sem-farejo',
      );
      // v71 CLS: contexto conhecido descartado pelo portão
      // barato ganha sigla sem acordar o parser pesado.
      final motivoCls = motivoClassificacaoDescartada(evento.textos);
      if (motivoCls != null) {
        emitirFalha(
          SiglaFalha.cls,
          appDoPacote(evento.pacote) ?? '99',
          evento.textos.any((t) => _norm(t) == 'valor lido da tela'),
          motivoCls,
          evento.quando,
          evento.textos.join('|'),
        );
      }
      continue;
    }
    var leitura = interpretarTela(
      evento.pacote,
      evento.textos,
      quando: evento.quando,
      captureId: captureIdEvento,
      origemIdentidade: evento.origemIdentidade,
    );
    etapasPendentes.add((EtapaCiclo.capturado, ResultadoCiclo.ok, 'farejado'));
    if (leitura == null) {
      etapasPendentes.add((
        EtapaCiclo.interpretado,
        ResultadoCiclo.descartado,
        'parser-null',
      ));
      flushCiclo(idEvento());
      // v71 CLS: descarte de contexto que o parser já fazia
      // ganha sigla; sem-fase genérica não vira falha (seria
      // ruído no placar). Decisão inalterada: continua null.
      final motivoCls = motivoClassificacaoDescartada(evento.textos);
      if (motivoCls != null) {
        emitirFalha(
          SiglaFalha.cls,
          appDoPacote(evento.pacote) ?? '99',
          evento.textos.any((t) => _norm(t) == 'valor lido da tela'),
          motivoCls,
          evento.quando,
          evento.textos.join('|'),
        );
      }
      continue;
    }

    faseAnteriorEvento = ultimaFasePorApp[leitura.app];
    ultimaFasePorApp[leitura.app] = leitura.fase;
    etapasPendentes.add((
      EtapaCiclo.interpretado,
      leitura.valor > 0 ? ResultadoCiclo.ok : ResultadoCiclo.semValor,
      'farejado',
    ));
    // v72 (item A): parcela de deslocamento descartada num
    // card válido ganha sigla CLS no placar (decisão já tomada
    // no parser; aqui só etiqueta, sem PII).
    if (leitura.fase == FaseCorrida.oferta &&
        evento.textos.any(
          (t) => _norm(t).contains('deslocamento') && t.contains('R\$'),
        )) {
      emitirFalha(
        SiglaFalha.cls,
        leitura.app,
        leitura.lidoDaTela,
        'taxa-deslocamento',
        evento.quando,
        evento.textos.join('|'),
      );
    }
    // v40: primeiro card vira pendente (substitui card anterior
    // do mesmo app, que foi recusado/expirou) e NÃO registra.
    if (leitura.fase == FaseCorrida.oferta) {
      // OCR pode concluir depois do aceite. Se o captureId exato
      // já foi herdado por uma corrida, completar SOMENTE lacunas
      // desse registro é seguro mesmo após o tombstone de consumo:
      // não é um novo casamento nem uma ressurreição do card.
      final captureIdLeitura = leitura.captureId;
      final appLeitura = leitura.app;
      if (captureIdLeitura.isNotEmpty) {
        final indiceCaptura = trabalho.indexWhere(
          (c) =>
              c.automatica &&
              !c.agendada &&
              c.origem == appLeitura &&
              c.captureId == captureIdLeitura,
        );
        if (indiceCaptura >= 0) {
          final atual = trabalho[indiceCaptura];
          var conflitoOcr = leitura.extracaoAmbigua || leitura.cardAmbiguo;
          double completarNumero(
            double existente,
            double novo, {
            double tolerancia = 0.01,
          }) {
            if (existente <= 0) return novo;
            if (novo > 0 && (existente - novo).abs() >= tolerancia) {
              conflitoOcr = true;
            }
            return existente;
          }
          int completarInteiro(
            int existente,
            int novo, {
            int tolerancia = 0,
          }) {
            if (existente <= 0) return novo;
            if (novo > 0 && (existente - novo).abs() > tolerancia) {
              conflitoOcr = true;
            }
            return existente;
          }
          String completarTexto(String existente, String novo) {
            if (existente.isEmpty) return novo;
            if (novo.isNotEmpty &&
                existente.trim().toLowerCase() != novo.trim().toLowerCase()) {
              conflitoOcr = true;
            }
            return existente;
          }
          final valorCompletado =
              completarNumero(atual.valor, leitura.valor);
          final kmIdaCompletado =
              completarNumero(atual.kmIda, leitura.kmIda, tolerancia: 0.2);
          final kmDestinoCompletado = completarNumero(
            atual.kmDestino,
            leitura.kmDestino,
            tolerancia: 0.2,
          );
          final tempoCompletado = completarInteiro(
            atual.tempoEstimadoMin,
            leitura.tempoMin,
            tolerancia: 2,
          );
          final tempoIdaCompletado = completarInteiro(
            atual.tempoIdaMin,
            leitura.tempoIdaMin,
            tolerancia: 2,
          );
          final paradasCompletadas =
              completarInteiro(atual.paradas, leitura.paradas);
          final categoriaCompletada =
              completarTexto(atual.categoria, leitura.categoria);
          final bairrosParadasCompletados = atual.bairrosParadas.isEmpty
              ? leitura.bairrosParadas
              : atual.bairrosParadas;
          if (atual.bairrosParadas.isNotEmpty &&
              leitura.bairrosParadas.isNotEmpty &&
              atual.bairrosParadas.join('|') !=
                  leitura.bairrosParadas.join('|')) {
            conflitoOcr = true;
          }
          // F6 (investigação 31/12): OCR tardio do mesmo
          // captureId que completa o valor de uma corrida JÁ
          // encerrada sem valor (pendente-valor), com valor
          // plausível e sem conflito, promove pra
          // fechada/CONFIRMADA — identidade da captura +
          // encerramento visto + plausibilidade é a prova;
          // preso em conferir exigia toque manual por valor
          // já provado. Implausível/ambíguo/conflitante fecha
          // marcado conferir, fora do bruto, editável. Sem
          // duplicar nem sobrescrever valor já presente
          // (divergente mantém o atual e marca conferir).
          // Invariante V3: km0 nao promove a confirmada;
          // confirmada provada nao rebaixa por conflito OCR.
          final promoveConfirmada = ocrTardioPodePromoverConfirmada(
            atual: atual,
            valorCompletado: valorCompletado,
            kmDestinoCompletado: kmDestinoCompletado,
            conflitoOcr: conflitoOcr,
            valorImplausivel: leitura.valorImplausivel,
          );
          final conflitoEfetivo =
              conflitoOcr && !confirmadaImutavelContraOcr(atual);
          final atualizada = atual.copiarCom(
            status: atual.valorPendente && valorCompletado > 0
                ? 'fechada'
                : atual.status,
            valor: valorCompletado,
            valorDoCard: atual.valorDoCard || leitura.valor > 0,
            valorLidoDaTela: promoveConfirmada
                ? false
                : atual.valor <= 0 && leitura.valor > 0 && leitura.lidoDaTela
                ? true
                : atual.valorLidoDaTela,
            valorAmbiguo: promoveConfirmada
                ? false
                : atual.valorAmbiguo || conflitoEfetivo,
            reajusteAConfirmar: promoveConfirmada
                ? false
                : atual.reajusteAConfirmar || conflitoEfetivo,
            reajusteMotivo: promoveConfirmada
                ? ''
                : conflitoEfetivo
                ? 'extracao-ambigua'
                : atual.reajusteMotivo,
            kmIda: kmIdaCompletado,
            kmDestino: kmDestinoCompletado,
            tempoEstimadoMin: tempoCompletado,
            tempoIdaMin: tempoIdaCompletado,
            paradas: paradasCompletadas,
            categoria: categoriaCompletada,
            bairroEmbarque: completarTexto(
              atual.bairroEmbarque,
              leitura.bairroEmbarque,
            ),
            cidadeEmbarque: completarTexto(
              atual.cidadeEmbarque,
              leitura.cidadeEmbarque,
            ),
            ufEmbarque: completarTexto(atual.ufEmbarque, leitura.ufEmbarque),
            bairroDestino: completarTexto(
              atual.bairroDestino,
              leitura.bairroDestino,
            ),
            cidadeDestino: completarTexto(
              atual.cidadeDestino,
              leitura.cidadeDestino,
            ),
            ufDestino: completarTexto(atual.ufDestino, leitura.ufDestino),
            bairrosParadas: bairrosParadasCompletados,
            valorAnunciadoCard: atual.valorAnunciadoCard > 0
                ? atual.valorAnunciadoCard
                : leitura.valor,
            atualizadaMs: evento.quando.millisecondsSinceEpoch >
                    atual.atualizadaMs
                ? evento.quando.millisecondsSinceEpoch
                : atual.atualizadaMs,
          );
          trabalho[indiceCaptura] = atualizada;
          tocadas[atualizada.id] = atualizada;
          flushCiclo(atualizada.cycleId);
          emitirCiclo(
            atualizada.cycleId,
            evento.quando,
            EtapaCiclo.oferta,
            ResultadoCiclo.ok,
            conflitoOcr ? 'ocr-com-conflito' : 'ocr-complementou-aceite',
          );
          emitirCiclo(
            atualizada.cycleId,
            evento.quando,
            EtapaCiclo.persistida,
            ResultadoCiclo.ok,
            'registro-atualizado-por-captura',
          );
          if (conflitoOcr) {
            emitirFalha(
              SiglaFalha.cas,
              leitura.app,
              leitura.lidoDaTela,
              'extracao-ambigua',
              evento.quando,
              evento.textos.join('|'),
            );
          }
          continue;
        }
      }
      // v70: card vira RETRATO FECHADO na fila da oferta.
      // Agendada coexiste (chave própria); retratos coexistem
      // e o aceite casa um inteiro. NÃO registra corrida.
      // v64: OCR conclui depois do aceite ja processado
      // (180 ms + OCR + retry) — candidato chega atrasado e
      // o contador de valor no aceite ficava 0. Casamento
      // retroativo: registro do mesmo app nascido logo apos
      // o card, ainda sem valor do card, recebe valor/km do
      // candidato; contador reflete.
      if (!leitura.agendada && leitura.valor > 0) {
        // Tombstone primeiro: valor recusado por ambiguidade
        // no aceite, ou retrato já consumido/expirado, não
        // volta pela porta retroativa (integridade v90).
        final retratoCandidato = RetratoOferta.deLeitura(
          leitura,
          evento.quando,
        );
        final tombRetro = filaOfertas.tombstonePara(retratoCandidato);
        if (tombRetro != null) {
          emitirFalha(
            SiglaFalha.cas,
            leitura.app,
            leitura.lidoDaTela,
            'retroativo-tombstone',
            evento.quando,
            evento.textos.join('|'),
          );
          flushCiclo(
            tombRetro.cycleId.isNotEmpty
                ? tombRetro.cycleId
                : retratoCandidato.cycleIdEfetivo,
          );
          emitirCiclo(
            tombRetro.cycleId.isNotEmpty
                ? tombRetro.cycleId
                : retratoCandidato.cycleIdEfetivo,
            evento.quando,
            EtapaCiclo.oferta,
            ResultadoCiclo.descartado,
            'retroativo-tombstone',
          );
          continue;
        }
        final decisaoRetro = decidirCorridaParaCardAtrasado(
          corridas: trabalho,
          leitura: leitura,
          quandoMs: evento.quando.millisecondsSinceEpoch,
        );
        final retro = decisaoRetro.corrida;
        if (decisaoRetro.ambiguo) {
          // Motor recusou: não aplica, não registra candidato
          // para aceite futuro casar no chute; decisão fica
          // em tombstone ambíguo.
          emitirFalha(
            SiglaFalha.cas,
            leitura.app,
            leitura.lidoDaTela,
            'retroativo-ambiguo',
            evento.quando,
            evento.textos.join('|'),
          );
          filaOfertas.registrarTombstone(
            TombstoneDecisao.deRetrato(
              retratoCandidato,
              decisao: 'ambiguo',
              agoraMs: evento.quando.millisecondsSinceEpoch,
            ),
          );
          flushCiclo(retratoCandidato.cycleIdEfetivo);
          emitirCiclo(
            retratoCandidato.cycleIdEfetivo,
            evento.quando,
            EtapaCiclo.oferta,
            ResultadoCiclo.ambiguo,
            'retroativo-ambiguo',
          );
          continue;
        }
        if (retro == null &&
            cardRetroativoJaAssociado(
              corridas: trabalho,
              app: leitura.app,
              categoria: leitura.categoria,
              valor: leitura.valor,
              quandoMs: evento.quando.millisecondsSinceEpoch,
            )) {
          // OCR repetido de retrato já consumido: não reabre
          // candidato na fila para um aceite posterior.
          continue;
        }
        if (retro != null) {
          final kmCardRetro = leitura.kmIda + leitura.kmDestino;
          final tempoCardRetro = leitura.tempoMin + leitura.tempoIdaMin;
          final kmOk =
              !leitura.extracaoAmbigua &&
              kmCardRetro > 0 &&
              (tempoCardRetro <= 0 ||
                  kmCardRetro / (tempoCardRetro / 60) <= 120);
          // Um retrato só: candidato, registro e tombstone
          // compartilham captura; ciclo é o da corrida.
          final retratoRetro = retratoCandidato;
          final atualizadaRetro = retro.copiarCom(
            cycleId: retro.cycleId.isNotEmpty
                ? retro.cycleId
                : retratoRetro.cycleIdEfetivo,
            valor: retro.valor > 0 ? retro.valor : leitura.valor,
            valorDoCard: true,
            valorLidoDaTela: leitura.lidoDaTela && retro.valor <= 0
                ? true
                : retro.valorLidoDaTela,
            kmIda: kmOk && retro.kmIda <= 0 ? leitura.kmIda : retro.kmIda,
            kmDestino: kmOk && retro.kmDestino <= 0
                ? leitura.kmDestino
                : retro.kmDestino,
            tempoEstimadoMin: retro.tempoEstimadoMin > 0
                ? retro.tempoEstimadoMin
                : leitura.tempoMin,
            tempoIdaMin: retro.tempoIdaMin > 0
                ? retro.tempoIdaMin
                : leitura.tempoIdaMin,
            categoria: retro.categoria.isNotEmpty
                ? retro.categoria
                : leitura.categoria,
            reajusteAConfirmar:
                retro.reajusteAConfirmar ||
                leitura.valorImplausivel ||
                leitura.cardAmbiguo ||
                leitura.extracaoAmbigua,
            valorAmbiguo:
                retro.valorAmbiguo ||
                leitura.cardAmbiguo ||
                leitura.extracaoAmbigua,
            captureId: leitura.captureId.isNotEmpty
                ? leitura.captureId
                : retro.captureId,
            valorAnunciadoCard: leitura.valor,
            reajusteMotivo: leitura.valorImplausivel
                ? 'valor-implausivel'
                : leitura.extracaoAmbigua
                ? 'extracao-ambigua'
                : leitura.cardAmbiguo
                ? 'card-ambiguo'
                : retro.reajusteMotivo,
            atualizadaMs:
                evento.quando.millisecondsSinceEpoch > retro.atualizadaMs
                ? evento.quando.millisecondsSinceEpoch
                : retro.atualizadaMs,
          );
          final iRetro = trabalho.indexWhere((c) => c.id == retro.id);
          if (iRetro >= 0) trabalho[iRetro] = atualizadaRetro;
          tocadas[atualizadaRetro.id] = atualizadaRetro;
          flushCiclo(atualizadaRetro.cycleId);
          emitirCiclo(
            atualizadaRetro.cycleId,
            evento.quando,
            EtapaCiclo.oferta,
            ResultadoCiclo.ok,
            'retrato-registrado',
          );
          emitirCiclo(
            atualizadaRetro.cycleId,
            evento.quando,
            EtapaCiclo.aceite,
            ResultadoCiclo.ok,
            'aceite-casado',
          );
          emitirCiclo(
            atualizadaRetro.cycleId,
            evento.quando,
            EtapaCiclo.persistida,
            ResultadoCiclo.ok,
            'registro-tocado',
          );
          filaOfertas.registrarTombstone(
            TombstoneDecisao.deRetrato(
              retratoRetro.comCycleId(atualizadaRetro.cycleId),
              decisao: 'retroativo-consumido',
              agoraMs: evento.quando.millisecondsSinceEpoch,
            ),
          );
          valoresDoCard++;
          if (leitura.lidoDaTela) valoresLidosDaTela++;
          avisos.add(
            'card casado retroativo (${leitura.app}): '
            '${_brl(leitura.valor)} aplicado ao registro do aceite',
          );
          continue;
        }
      }
      // v71 CAS: vários candidatos de valor no mesmo card =
      // conflito de casamento registrado, decisão igual.
      if (leitura.cardAmbiguo) {
        emitirFalha(
          SiglaFalha.cas,
          leitura.app,
          leitura.lidoDaTela,
          'card-ambiguo-varios-candidatos',
          evento.quando,
          evento.textos.join('|'),
        );
      }
      // Registrar congela o retrato, remove placeholder da
      // mesma aparição (v67), deduplica relido e conta a
      // aparição na fonte única (contador de retratos).
      if (leitura.tipoOferta == 'desconhecida') {
        emitirFalha(
          SiglaFalha.cas,
          leitura.app,
          leitura.lidoDaTela,
          'tipo-desconhecido',
          evento.quando,
          evento.textos.join('|'),
        );
      }
      if (leitura.extracaoAmbigua) {
        emitirFalha(
          SiglaFalha.cas,
          leitura.app,
          leitura.lidoDaTela,
          'extracao-ambigua',
          evento.quando,
          evento.textos.join('|'),
        );
      }
      // Item 8: tela com vários cards delimitados registra
      // UM retrato por segmento, cada um com identidade
      // estrutural própria; aceite casa por identidade ou
      // recusa por margem — nunca o primeiro por posição.
      if (leitura.cardsSegmentados.length >= 2) {
        var registrouAlgum = false;
        for (final seg in leitura.cardsSegmentados) {
          final retratoSeg = RetratoOferta.deLeitura(seg, evento.quando);
          if (filaOfertas.registrar(retratoSeg)) {
            registrouAlgum = true;
            flushCiclo(retratoSeg.cycleIdEfetivo);
            emitirCiclo(
              retratoSeg.cycleIdEfetivo,
              evento.quando,
              EtapaCiclo.oferta,
              ResultadoCiclo.ok,
              'retrato-segmentado-registrado',
            );
          }
        }
        if (registrouAlgum) {
          avisos.add(
            'cards segmentados capturados (${leitura.app}): '
            '${leitura.cardsSegmentados.length} cards, '
            'valores ${leitura.cardsSegmentados.map((c) => _brl(c.valor)).join(' / ')} '
            '— aceite decide por identidade',
          );
        }
        continue;
      }
      final retrato = RetratoOferta.deLeitura(leitura, evento.quando);
      final registrouRetrato = filaOfertas.registrar(retrato);
      if (filaOfertas.ultimoRegistroTombstone) {
        emitirFalha(
          SiglaFalha.cas,
          leitura.app,
          leitura.lidoDaTela,
          'retroativo-tombstone',
          evento.quando,
          evento.textos.join('|'),
        );
      }
      if (filaOfertas.placeholdersRemovidosUltimoRegistro > 0) {
        emitirFalha(
          SiglaFalha.cas,
          leitura.app,
          leitura.lidoDaTela,
          'placeholder-vs-pontuado',
          evento.quando,
          evento.textos.join('|'),
        );
      }
      final cycleIdOferta = registrouRetrato
          ? retrato.cycleIdEfetivo
          : (filaOfertas.buscarMesmaIdentidade(retrato)?.cycleIdEfetivo ??
                retrato.cycleIdEfetivo);
      flushCiclo(cycleIdOferta);
      emitirCiclo(
        cycleIdOferta,
        evento.quando,
        EtapaCiclo.oferta,
        registrouRetrato ? ResultadoCiclo.ok : ResultadoCiclo.descartado,
        registrouRetrato ? 'retrato-registrado' : 'retrato-dedupe',
      );
      if (!registrouRetrato) continue;
      final kmCard = leitura.kmIda + leitura.kmDestino;
      final rotuloTipo = switch (leitura.tipoOferta) {
        'radar' => 'radar',
        'lista' => 'lista',
        'estrutural' => 'estrutural (não confirmada)',
        'agendada' => 'agendada',
        'exclusiva' => 'exclusiva',
        _ => 'desconhecida',
      };
      avisos.add(
        // ignore: prefer_interpolation_to_compose_strings
        '[${_hora(evento.quando)}] ' +
            (leitura.lidoDaTela && leitura.valor <= 0
                ? 'card $rotuloTipo lido da tela (${leitura.app}): nenhum valor '
                      'reconhecido — valor pendente ao aceitar'
                : leitura.lidoDaTela && leitura.cardAmbiguo
                ? 'card $rotuloTipo lido da tela (${leitura.app}): '
                      '${leitura.valoresCandidatos.length} candidatos '
                      '${leitura.valoresCandidatos.map(_brl).join(' / ')}'
                      '${kmCard > 0 ? ', ${rotuloKmPernas(leitura.kmIda, leitura.kmDestino)}' : ''}'
                      '${leitura.tempoMin > 0 ? ', ${leitura.tempoMin} min' : ''}'
                      ' — provisório ${_brl(leitura.valor)}, confirmar qual foi'
                : leitura.lidoDaTela
                ? 'card $rotuloTipo lido da tela (${leitura.app}): '
                      '${_brl(leitura.valor)}'
                      '${kmCard > 0 ? ', ${rotuloKmPernas(leitura.kmIda, leitura.kmDestino)}' : ''}'
                      '${leitura.tempoMin > 0 ? ', ${leitura.tempoMin} min' : ''}'
                : leitura.cardSemTexto && leitura.valor <= 0
                ? 'card $rotuloTipo visto (${leitura.app}): tela sem valor '
                      'exposto — valor pendente ao aceitar'
                : leitura.cardAmbiguo
                ? 'card $rotuloTipo capturado (${leitura.app}): '
                      '${leitura.valoresCandidatos.length} candidatos '
                      '${leitura.valoresCandidatos.map(_brl).join(' / ')}'
                      '${kmCard > 0 ? ', ${rotuloKmPernas(leitura.kmIda, leitura.kmDestino)}' : ''} — provisório '
                      '${_brl(leitura.valor)}, confirmar qual foi'
                : 'card $rotuloTipo capturado (${leitura.app}): '
                      '${leitura.valor > 0 ? _brl(leitura.valor) : 'sem valor'}'
                      '${kmCard > 0 ? ', ${rotuloKmPernas(leitura.kmIda, leitura.kmDestino)}' : ''}'
                      '${leitura.tempoMin > 0 ? ', ${leitura.tempoMin} min' : ''}'),
      );
      continue;
    }
    // Consulta ao histórico/ganhos não é desfecho da corrida
    // que está acontecendo agora. Com corrida aberta do mesmo
    // app, não deixar uma tela antiga fechá-la ou aplicar taxa.
    final historicoComMarcadorCancelamento = evento.textos.any((texto) {
      final n = texto.toLowerCase();
      return n.contains('corrida cancelada') ||
          n.contains('viagem cancelada') ||
          n.contains('taxa de cancelamento') ||
          n.contains('agendamento cancelado') ||
          n.contains('reserva cancelada');
    });
    if (leitura.encerradaConsulta && historicoComMarcadorCancelamento) {
      final appConsulta = leitura.app;
      var temCorridaAberta = false;
      for (final c in trabalho) {
        if (c.automatica &&
            c.origem == appConsulta &&
            (c.rascunho || c.emAndamento)) {
          temCorridaAberta = true;
          break;
        }
      }
      if (temCorridaAberta) {
        emitirFalha(
          SiglaFalha.fch,
          appConsulta,
          leitura.lidoDaTela,
          'historico-nao-fecha-corrida-aberta',
          evento.quando,
          evento.textos.join('|'),
        );
        continue;
      }
    }
    // v70: não é oferta = evento do ciclo. Entra na fila do
    // ciclo e drena na ordem global (separação de relógio e
    // armazenamento, nunca reordenação).
    filaCiclo.enfileirar(evento);
    filaCiclo.drenarUm();
    // v61 agendada (Marcus 26/12 08:31): aceite grava
    // AGENDAMENTO visível (data/hora, valor previsto, km,
    // categoria, bairros) — nunca corrida feita, fora de
    // bruto/km/meta. Ganho só confirma no horário com
    // embarque real (promoção abaixo), não no aceite e não
    // só por chegar a hora.
    if (leitura.agendadaAceita || leitura.agendadaCancelada) {
      // Card agendado pelo MOTOR ÚNICO: identidade pontuada,
      // piso e margem — nunca o primeiro da janela de 2 h.
      // Sem identidade/margem, nenhum card é herdado: o
      // agendamento nasce só da tela do aceite.
      String? chaveAgendada;
      CardPendente? cardAgendada;
      final pontuadosAgendada =
          <PontuadoCasamento<MapEntry<String, CardPendente>>>[];
      for (final e in cards.entries) {
        final c = e.value;
        if (!c.agendada || c.app != leitura.app) continue;
        final p = _pontuarAgendada(
          leitura: leitura,
          horarioMs: c.horarioAgendadoMs,
          valor: c.valor,
          categoria: c.categoria,
          bairroDestino: c.bairroDestino,
          bairroEmbarque: c.bairroEmbarque,
          captureId: c.captureId,
        );
        pontuadosAgendada.add(
          PontuadoCasamento(
            item: e,
            pontos: p.pontos,
            quandoMs: c.quandoMs,
            temValor: p.forte,
          ),
        );
      }
      final decisaoAgendada = decidirCasamentoPontuado(pontuadosAgendada);
      if (decisaoAgendada.escolhido != null) {
        chaveAgendada = decisaoAgendada.escolhido!.key;
        cardAgendada = decisaoAgendada.escolhido!.value;
      } else if (pontuadosAgendada.isNotEmpty) {
        emitirFalha(
          SiglaFalha.cas,
          leitura.app,
          leitura.lidoDaTela,
          'agendada-ambigua',
          evento.quando,
          evento.textos.join('|'),
        );
      }
      final horarioMs = leitura.horarioAgendadoMs > 0
          ? leitura.horarioAgendadoMs
          : (cardAgendada?.horarioAgendadoMs ?? 0);
      final quandoAgendada = horarioMs > 0
          ? DateTime.fromMillisecondsSinceEpoch(horarioMs)
          : evento.quando;
      // Compromisso existente também pelo motor: horário/
      // valor/categoria/destino pontuados, sem primeiro.
      Corrida? existente;
      final leituraExistente = LeituraTela(
        app: leitura.app,
        fase: leitura.fase,
        categoria: cardAgendada?.categoria ?? leitura.categoria,
        valor: cardAgendada?.valor ?? leitura.valor,
        bairroEmbarque: cardAgendada?.bairroEmbarque ?? leitura.bairroEmbarque,
        bairroDestino: cardAgendada?.bairroDestino ?? leitura.bairroDestino,
        captureId: cardAgendada?.captureId ?? leitura.captureId,
        horarioAgendadoMs: horarioMs,
      );
      final pontuadosExistente = <PontuadoCasamento<Corrida>>[];
      for (final c in trabalho) {
        if (!c.automatica || c.origem != leitura.app || !c.agendada) {
          continue;
        }
        final p = _pontuarAgendada(
          leitura: leituraExistente,
          horarioMs: c.inicioMs,
          valor: c.valor,
          categoria: c.categoria,
          bairroDestino: c.bairroDestino,
          bairroEmbarque: c.bairroEmbarque,
          captureId: c.captureId,
        );
        pontuadosExistente.add(
          PontuadoCasamento(
            item: c,
            pontos: p.pontos,
            quandoMs: c.inicioMs,
            temValor: p.forte,
          ),
        );
      }
      existente = decidirCasamentoPontuado(pontuadosExistente).escolhido;
      // F3 (investigação 31/12): "Reserva cancelada" PURO (sem
      // horário/valor/destino na tela) não pontua identidade e
      // criava cancelada vazia ao lado da agendada original
      // viva — promoção futura confirmava ganho de reserva
      // cancelada. Puro casa na ÚNICA agendada existente do
      // app; com zero ou duas+, não casa em nenhuma (não sabe
      // qual morreu) e nada nasce. Taxa inequívoca sem
      // existente continua nascendo marcada (v61): é ganho
      // real provado, não chute de identidade.
      final canceladaPura =
          leitura.agendadaCancelada &&
          leitura.valor <= 0 &&
          leitura.horarioAgendadoMs <= 0 &&
          leitura.bairroDestino.isEmpty &&
          leitura.bairroEmbarque.isEmpty;
      if (canceladaPura && existente == null) {
        final leituraF3 = leitura;
        final agendadasDoApp = trabalho
            .where(
              (c) =>
                  c.automatica &&
                  c.origem == leituraF3.app &&
                  c.agendada &&
                  (leituraF3.categoria.isEmpty ||
                      c.categoria.isEmpty ||
                      leituraF3.categoria.toLowerCase() ==
                          c.categoria.toLowerCase()),
            )
            .toList();
        if (agendadasDoApp.length == 1) {
          existente = agendadasDoApp.single;
          // Retrato agendado único do app morre junto: aceite
          // posterior não casa card de reserva cancelada.
          final retratosAgendados = cards.entries
              .where((e) => e.value.agendada && e.value.app == leituraF3.app)
              .toList();
          if (retratosAgendados.length == 1) {
            cards.remove(retratosAgendados.single.key);
          }
        } else {
          emitirFalha(
            SiglaFalha.cas,
            leitura.app,
            leitura.lidoDaTela,
            'agendada-cancelada-sem-identidade',
            evento.quando,
            evento.textos.join('|'),
          );
          avisos.add(
            'reserva cancelada sem identidade (${leitura.app}): '
            '${agendadasDoApp.length} agendada(s) do app — '
            'nenhum registro criado nem cancelado no chute',
          );
          continue;
        }
      }
      if (leitura.agendadaCancelada) {
        final taxa = leitura.valor;
        final appAgendadaCancelada = leitura.app;
        // A mesma tela de cancelamento pode ser relida em lote
        // posterior. A taxa da reserva já fechada não pode nascer
        // de novo; horário do compromisso evita colidir reservas.
        final taxaAgendadaJaRegistrada = taxa > 0 &&
            trabalho.any(
              (c) =>
                  c.automatica &&
                  c.origem == appAgendadaCancelada &&
                  c.categoria.contains('cancelamento') &&
                  (c.valor - taxa).abs() < 0.01 &&
                  (horarioMs <= 0 || c.inicioMs == horarioMs) &&
                  c.atualizadaMs > 0 &&
                  (evento.quando.millisecondsSinceEpoch - c.atualizadaMs)
                          .abs() <=
                      const Duration(minutes: 45).inMilliseconds,
            );
        if (taxaAgendadaJaRegistrada) {
          if (chaveAgendada != null) cards.remove(chaveAgendada);
          avisos.add(
            'agendada cancelada revisitada (${leitura.app}): taxa '
            '${_brl(taxa)} já registrada — nenhum registro novo',
          );
          continue;
        }
        final baseCancelada =
            existente ??
            Corrida(
              data: _isoData(evento.quando),
              hora: _hora(evento.quando),
              valor: 0,
              origem: leitura.app,
              categoria: leitura.categoria,
              id: 'auto-agendada-${evento.quando.millisecondsSinceEpoch}-${leitura.app}',
              automatica: true,
              status: 'cancelada',
              sessaoId:
                  's-agendada-${evento.quando.millisecondsSinceEpoch}-${leitura.app}',
              inicioMs: horarioMs,
              atualizadaMs: evento.quando.millisecondsSinceEpoch,
            );
        final cancelada = taxa > 0
            ? baseCancelada.copiarCom(
                data: _isoData(evento.quando),
                hora: _hora(evento.quando),
                valor: taxa,
                status: 'fechada',
                categoria:
                    '${baseCancelada.categoria.isEmpty ? leitura.categoria : baseCancelada.categoria} • cancelamento'
                        .trim(),
                reajusteAConfirmar: false,
                valorLidoDaTela: false,
                atualizadaMs: evento.quando.millisecondsSinceEpoch,
              )
            : baseCancelada.copiarCom(
                valor: 0,
                status: 'cancelada',
                atualizadaMs: evento.quando.millisecondsSinceEpoch,
              );
        final i = trabalho.indexWhere((c) => c.id == cancelada.id);
        if (i >= 0) {
          trabalho[i] = cancelada;
        } else {
          trabalho.add(cancelada);
        }
        tocadas[cancelada.id] = cancelada;
        if (chaveAgendada != null) cards.remove(chaveAgendada);
        avisos.add(
          'agendada cancelada (${leitura.app})'
          '${taxa > 0 ? ': taxa de cancelamento ${_brl(taxa)}' : ': sem valor'}',
        );
        continue;
      }
      // v70: com retrato agendado, campos vêm dele inteiro;
      // sem retrato, a tela do aceite é a única fonte.
      final agendada = Corrida(
        data: _isoData(quandoAgendada),
        hora: _hora(quandoAgendada),
        valor:
            cardAgendada?.valor ??
            (leitura.valor > 0 ? leitura.valor : (existente?.valor ?? 0)),
        origem: leitura.app,
        categoria:
            cardAgendada?.categoria ??
            (leitura.categoria.isNotEmpty
                ? leitura.categoria
                : (existente?.categoria ?? '')),
        id:
            existente?.id ??
            'auto-agendada-${horarioMs > 0 ? horarioMs : evento.quando.millisecondsSinceEpoch}-${leitura.app}',
        automatica: true,
        status: 'agendada',
        sessaoId:
            existente?.sessaoId ??
            's-agendada-${horarioMs > 0 ? horarioMs : evento.quando.millisecondsSinceEpoch}-${leitura.app}',
        kmIda: cardAgendada?.kmIda ?? leitura.kmIda,
        kmDestino: cardAgendada?.kmDestino ?? leitura.kmDestino,
        tempoMin: cardAgendada?.tempoMin ?? leitura.tempoMin,
        paradas: cardAgendada?.paradas ?? leitura.paradas,
        bairroEmbarque: cardAgendada?.bairroEmbarque ?? leitura.bairroEmbarque,
        cidadeEmbarque: cardAgendada?.cidadeEmbarque ?? leitura.cidadeEmbarque,
        ufEmbarque: cardAgendada?.ufEmbarque ?? leitura.ufEmbarque,
        bairroDestino: cardAgendada?.bairroDestino ?? leitura.bairroDestino,
        cidadeDestino: cardAgendada?.cidadeDestino ?? leitura.cidadeDestino,
        ufDestino: cardAgendada?.ufDestino ?? leitura.ufDestino,
        bairrosParadas: existente?.bairrosParadas ?? leitura.bairrosParadas,
        inicioMs: horarioMs,
        atualizadaMs: evento.quando.millisecondsSinceEpoch,
        valorDoCard: true,
        tempoEstimadoMin: cardAgendada?.tempoMin ?? leitura.tempoMin,
        tempoIdaMin: cardAgendada?.tempoIdaMin ?? leitura.tempoIdaMin,
        valorLidoDaTela: cardAgendada?.lidoDaTela ?? leitura.lidoDaTela,
        cycleId: existente?.cycleId.isNotEmpty == true
            ? existente!.cycleId
            : (cardAgendada?.cycleIdEfetivo ?? novoCycleId(leitura.app)),
        captureId: existente?.captureId.isNotEmpty == true
            ? existente!.captureId
            : (cardAgendada?.captureId ?? leitura.captureId),
        valorAnunciadoCard:
            cardAgendada?.valor ?? (leitura.valor > 0 ? leitura.valor : 0),
      );
      final i = trabalho.indexWhere((c) => c.id == agendada.id);
      if (i >= 0) {
        trabalho[i] = agendada;
      } else {
        trabalho.add(agendada);
      }
      tocadas[agendada.id] = agendada;
      if (chaveAgendada != null) cards.remove(chaveAgendada);
      avisos.add(
        'agendamento registrado (${leitura.app}): '
        '${_isoData(quandoAgendada)} ${_hora(quandoAgendada)}'
        '${agendada.valor > 0 ? ', ${_brl(agendada.valor)} previsto' : ''}'
        ' — ganho só confirma no embarque',
      );
      continue;
    }
    // 30/12 (Harley): cancelamento/no-show de corrida comum.
    // Só a taxa é ganho real: rascunho aberto fecha com a
    // taxa (nunca o valor integral do card, km de destino
    // zerado porque a viagem não aconteceu); sem taxa vista,
    // cancelada fora do bruto. Sem rascunho aberto, taxa
    // inequívoca nasce sozinha marcada (ganho real sem
    // inventar corrida) e sem taxa nada nasce. Card pendente
    // do app é descartado: cancelamento não casa o próximo
    // aceite (fantasma).
    if (leitura.cancelamento) {
      final taxa = leitura.valor;
      final appCancelamento = leitura.app;
      Corrida? aberta;
      for (final c in trabalho.reversed) {
        if (!c.automatica || c.origem != leitura.app || !c.rascunho) {
          continue;
        }
        final quando = quandoCorrida(c);
        if (quando != null &&
            !evento.quando.isBefore(quando) &&
            evento.quando.difference(quando) <= const Duration(hours: 4)) {
          aberta = c;
          break;
        }
      }
      // Revisitar histórico/ganhos não duplica a taxa já
      // registrada do mesmo app/valor na janela curta.
      final taxaJaRegistrada =
          aberta == null &&
          taxa > 0 &&
          trabalho.any(
            (c) =>
                c.automatica &&
                c.origem == appCancelamento &&
                c.categoria.contains('cancelamento') &&
                (c.valor - taxa).abs() < 0.01 &&
                c.atualizadaMs > 0 &&
                (evento.quando.millisecondsSinceEpoch - c.atualizadaMs).abs() <=
                    const Duration(minutes: 45).inMilliseconds,
          );
      filaOfertas.descartarImediatosDoApp(leitura.app);
      if (taxaJaRegistrada) {
        avisos.add(
          'cancelamento revisitado (${leitura.app}): taxa '
          '${_brl(taxa)} já registrada — nenhum registro novo',
        );
        continue;
      }
      if (aberta == null && taxa <= 0) {
        avisos.add(
          'cancelamento sem corrida aberta (${leitura.app}): '
          'sem taxa vista — nenhum registro novo',
        );
        continue;
      }
      final base =
          aberta ??
          Corrida(
            data: _isoData(evento.quando),
            hora: _hora(evento.quando),
            valor: 0,
            origem: leitura.app,
            categoria: leitura.categoria,
            id: 'auto-cancelamento-${evento.quando.millisecondsSinceEpoch}-${leitura.app}',
            automatica: true,
            status: 'cancelada',
            sessaoId:
                's-cancelamento-${evento.quando.millisecondsSinceEpoch}-${leitura.app}',
            inicioMs: evento.quando.millisecondsSinceEpoch,
            atualizadaMs: evento.quando.millisecondsSinceEpoch,
          );
      final categoriaBase = base.categoria.isEmpty
          ? leitura.categoria
          : base.categoria;
      final fechada = taxa > 0
          ? base.copiarCom(
              valor: taxa,
              status: 'fechada',
              categoria: categoriaBase.contains('cancelamento')
                  ? categoriaBase
                  : '$categoriaBase • cancelamento'.trim(),
              kmDestino: 0,
              tempoMin: 0,
              reajusteAConfirmar: false,
              valorLidoDaTela: false,
              valorAmbiguo: false,
              fimMs: evento.quando.millisecondsSinceEpoch,
              atualizadaMs: evento.quando.millisecondsSinceEpoch,
            )
          : base.copiarCom(
              // Valor do card fica no registro pra reverter,
              // fora do bruto (status cancelada não confirma).
              status: 'cancelada',
              kmDestino: 0,
              reajusteAConfirmar: false,
              fimMs: evento.quando.millisecondsSinceEpoch,
              atualizadaMs: evento.quando.millisecondsSinceEpoch,
            );
      final i = trabalho.indexWhere((c) => c.id == fechada.id);
      if (i >= 0) {
        trabalho[i] = fechada;
      } else {
        trabalho.add(fechada);
      }
      tocadas[fechada.id] = fechada;
      avisos.add(
        'cancelamento/no-show (${leitura.app})'
        '${taxa > 0 ? ': taxa ${_brl(taxa)} confirmada, valor do card fora' : ': sem taxa, fora do bruto — reversível na aba Corridas'}',
      );
      continue;
    }
    // Retorno à espera sem corrida aberta: card
    // recusado/expirado é descartado, nunca vira registro.
    // v66: com corrida aberta do mesmo app, NÃO apagar — a
    // espera que fecha a pendente casa o candidato nascido
    // junto do início (99 12:54→13:25).
    final appLeitura = leitura.app;
    if (leitura.fraca && leitura.fase == FaseCorrida.encerrada) {
      final temAberta = trabalho.any(
        (c) => c.automatica && c.origem == appLeitura && c.rascunho,
      );
      if (!temAberta) {
        cards.removeWhere((k, c) => c.app == appLeitura && !c.agendada);
      }
    }
    // Valor final realmente visto na tela pós-corrida (antes de
    // mesclar com o card): é o que desmarca reajuste.
    final valorFinalVisto = leitura.fase == FaseCorrida.encerrada
        ? leitura.valor
        : 0.0;
    // Card velho demais não confirma corrida nenhuma.
    // Oferta expira em segundos: aceite muito depois do card
    // não é daquele card. Mas andamento/encerrada confirmam
    // mesmo 1h depois — a corrida dura, o card espera.
    if (leitura.fase == FaseCorrida.aceita) {
      cards.removeWhere(
        (k, c) =>
            c.app == appLeitura &&
            !c.agendada &&
            evento.quando.millisecondsSinceEpoch - c.quandoMs >
                const Duration(minutes: 10).inMilliseconds,
      );
    }

    Corrida? alvo;
    // Rascunho ativo do mesmo app nas últimas 4 horas.
    final alvosCandidatos = <Corrida>[];
    for (final c in trabalho.reversed) {
      if (!c.automatica || c.origem != leitura.app || !c.rascunho) continue;
      final quando = quandoCorrida(c);
      if (quando != null &&
          !evento.quando.isBefore(quando) &&
          evento.quando.difference(quando) <= const Duration(hours: 4)) {
        alvosCandidatos.add(c);
        // Fora de andamento, o alvo é contexto (corrida
        // anterior ao aceite/final): o mais recente basta e
        // a busca para aqui (volume).
        if (leitura.fase != FaseCorrida.andamento) break;
      }
    }
    final continuidadeSessao =
        leitura.fase == FaseCorrida.andamento &&
        (leitura.fraca ||
            faseAnteriorEvento == FaseCorrida.aceita ||
            faseAnteriorEvento == FaseCorrida.andamento);
    if (alvosCandidatos.length == 1 &&
        (leitura.fase != FaseCorrida.andamento || continuidadeSessao)) {
      alvo = alvosCandidatos.single;
    } else if (alvosCandidatos.isNotEmpty &&
        leitura.fase == FaseCorrida.andamento) {
      // Andamento: alvo só por identidade forte, MESMO com um
      // único rascunho aberto (reauditoria 2 item 4). Único
      // aberto não é prova de que o andamento é dele;
      // categoria sozinha também não. Sem identidade/margem,
      // andamento não toca corrida nenhuma.
      final pontuadosAlvo = <PontuadoCasamento<Corrida>>[];
      for (final c in alvosCandidatos) {
        var pontos = 0.0;
        var identidade = false;
        if (leitura.captureId.isNotEmpty && leitura.captureId == c.captureId) {
          pontos += 100;
          identidade = true;
        }
        var evidenciasAlvo = 0;
        if (leitura.categoria.isNotEmpty && c.categoria.isNotEmpty) {
          if (leitura.categoria.toLowerCase() == c.categoria.toLowerCase()) {
            pontos += 30;
          } else {
            pontos -= 40;
          }
        }
        bool mesmo(String a, String b) =>
            a.isNotEmpty &&
            b.isNotEmpty &&
            a.trim().toLowerCase() == b.trim().toLowerCase();
        bool conflita(String a, String b) =>
            a.isNotEmpty &&
            b.isNotEmpty &&
            a.trim().toLowerCase() != b.trim().toLowerCase();
        if (mesmo(leitura.bairroDestino, c.bairroDestino)) {
          pontos += 30;
          evidenciasAlvo++;
        }
        if (conflita(leitura.bairroDestino, c.bairroDestino)) pontos -= 30;
        if (mesmo(leitura.bairroEmbarque, c.bairroEmbarque)) {
          pontos += 20;
          evidenciasAlvo++;
        }
        if (conflita(leitura.bairroEmbarque, c.bairroEmbarque)) pontos -= 20;
        if (leitura.valor > 0 && c.valor > 0) {
          if ((leitura.valor - c.valor).abs() < 0.01) {
            pontos += 50;
            evidenciasAlvo++;
          } else {
            pontos -= 20;
          }
        }
        if (leitura.kmDestino > 0 &&
            c.kmDestino > 0 &&
            (leitura.kmDestino - c.kmDestino).abs() < 0.2) {
          pontos += 20;
          evidenciasAlvo++;
        }
        // Forte: captura igual, ou destino + outra evidência,
        // ou >=2 evidências independentes.
        if (evidenciasAlvo >= 2) identidade = true;
        pontuadosAlvo.add(
          PontuadoCasamento(
            item: c,
            pontos: pontos,
            quandoMs: c.inicioMs,
            temValor: identidade,
          ),
        );
      }
      alvo = decidirCasamentoPontuado(pontuadosAlvo).escolhido;
    }
    // Corrida em andamento deixa de ser rascunho e, portanto,
    // não aparece na busca de alvo. Um toast de aceite repetido
    // sem identidade conflitante não pode abrir outra corrida nem
    // cancelar a que já está em andamento.
    if (alvo == null &&
        leitura.fase == FaseCorrida.aceita &&
        leitura.aceiteForte) {
      final appAtivo = leitura.app;
      final eventoMs = evento.quando.millisecondsSinceEpoch;
      var aceiteRepetidoDaAtiva = false;
      for (final c in trabalho) {
        if (!c.automatica ||
            c.origem != appAtivo ||
            !c.emAndamento ||
            c.inicioMs <= 0 ||
            eventoMs < c.inicioMs ||
            eventoMs - c.inicioMs >
                const Duration(hours: 4).inMilliseconds) {
          continue;
        }
        final conflitoValor = leitura.valor > 0 &&
            c.valor > 0 &&
            (leitura.valor - c.valor).abs() > 0.01;
        final conflitoKm = leitura.kmDestino > 0 &&
            c.kmDestino > 0 &&
            (leitura.kmDestino - c.kmDestino).abs() > 0.1;
        final conflitoDestino = leitura.bairroDestino.isNotEmpty &&
            c.bairroDestino.isNotEmpty &&
            leitura.bairroDestino != c.bairroDestino;
        if (!conflitoValor && !conflitoKm && !conflitoDestino) {
          aceiteRepetidoDaAtiva = true;
          break;
        }
      }
      if (aceiteRepetidoDaAtiva) {
        emitirFalha(
          SiglaFalha.cas,
          appAtivo,
          leitura.lidoDaTela,
          'aceite-repetido-ciclo-em-andamento',
          evento.quando,
          evento.textos.join('|'),
        );
        continue;
      }
    }
    // Callbacks de fase podem chegar depois de um sinal mais novo.
    // Não deixar um evento antigo regredir a corrida já atualizada.
    // Oferta/OCR retroativo já foi processado acima e não passa por aqui.
    if (alvo != null &&
        eventoDeCicloObsoleto(
          corrida: alvo,
          eventoMs: evento.quando.millisecondsSinceEpoch,
        )) {
      emitirFalha(
        SiglaFalha.cas,
        leitura.app,
        leitura.lidoDaTela,
        'evento-de-ciclo-obsoleto',
        evento.quando,
        evento.textos.join('|'),
      );
      continue;
    }
    // Aceite duplicado pode chegar depois de a corrida já ter sido
    // encerrada. Como ela não é mais rascunho, a busca de alvo acima
    // não a encontra; reconhecer o evento pelo intervalo início/fim.
    if (leitura.fase == FaseCorrida.aceita &&
        leitura.aceiteForte &&
        alvo == null &&
        aceiteJaRepresentadoPorCorridaEncerrada(
          corridas: trabalho,
          app: leitura.app,
          categoria: leitura.categoria,
          eventoMs: evento.quando.millisecondsSinceEpoch,
        )) {
      emitirFalha(
        SiglaFalha.cas,
        leitura.app,
        leitura.lidoDaTela,
        'aceite-repetido-de-corrida-encerrada',
        evento.quando,
        evento.textos.join('|'),
      );
      continue;
    }
    // v72: andamento atrasado entre lotes pode chegar depois de
    // uma corrida mais nova. Sem alvo, nao deve nascer um segundo
    // registro com inicio anterior ao ciclo ja persistido.
    if (leitura.fase == FaseCorrida.andamento &&
        alvo == null &&
        andamentoAtrasadoSemAlvo(
          corridas: trabalho,
          app: leitura.app,
          eventoMs: evento.quando.millisecondsSinceEpoch,
        )) {
      emitirFalha(
        SiglaFalha.cas,
        leitura.app,
        leitura.lidoDaTela,
        'andamento-atrasado-sem-alvo',
        evento.quando,
        evento.textos.join('|'),
      );
      continue;
    }
    // Embarque sem alvo pode ser um callback atrasado de um ciclo
    // anterior. Não o converter em novo rascunho se já existe corrida
    // posterior persistida; aceite forte sem embarque segue intacto.
    if (leitura.fase == FaseCorrida.aceita &&
        leitura.embarque &&
        alvo == null &&
        embarqueAtrasadoSemAlvo(
          corridas: trabalho,
          app: leitura.app,
          eventoMs: evento.quando.millisecondsSinceEpoch,
        )) {
      emitirFalha(
        SiglaFalha.cas,
        leitura.app,
        leitura.lidoDaTela,
        'embarque-atrasado-sem-alvo',
        evento.quando,
        evento.textos.join('|'),
      );
      continue;
    }
    // v61 promoção da agendada: só embarque/andamento real
    // na janela do horário (online 40–60 min antes; margem
    // -60 min a +3 h) promove o compromisso a corrida.
    // Chegar a hora sem embarque não confirma ganho.
    var promovendoAgendada = false;
    if (alvo == null &&
        (leitura.embarque || leitura.fase == FaseCorrida.andamento) &&
        !leitura.fraca) {
      // Promoção pelo motor único: janela do horário é o
      // vínculo do compromisso (penalidade por distância),
      // identidade da tela (categoria/destino/valor) separa
      // duas agendadas na mesma janela. Sem margem, não
      // promove no chute — ganho só com prova.
      final pontuadasPromocao = <PontuadoCasamento<Corrida>>[];
      for (final c in trabalho) {
        if (!c.automatica || c.origem != leitura.app || !c.agendada) {
          continue;
        }
        if (c.inicioMs <= 0) continue;
        final diff = evento.quando.millisecondsSinceEpoch - c.inicioMs;
        if (diff < -const Duration(minutes: 60).inMilliseconds ||
            diff > const Duration(hours: 3).inMilliseconds) {
          continue;
        }
        // Tempo NÃO é identidade (reauditoria 2 item 9):
        // janela só filtra; pontos nascem da identidade da
        // tela, distância temporal só penaliza.
        final diffMin = diff.abs() / 60000;
        var pontos = -(diffMin > 75 ? 75.0 : diffMin);
        final identidade = _pontuarAgendada(
          leitura: LeituraTela(
            app: leitura.app,
            fase: leitura.fase,
            categoria: leitura.categoria,
            valor: leitura.valor,
            bairroEmbarque: leitura.bairroEmbarque,
            bairroDestino: leitura.bairroDestino,
            captureId: leitura.captureId,
          ),
          horarioMs: 0,
          valor: c.valor,
          categoria: c.categoria,
          bairroDestino: c.bairroDestino,
          bairroEmbarque: c.bairroEmbarque,
          captureId: c.captureId,
        );
        pontos += identidade.pontos;
        pontuadasPromocao.add(
          PontuadoCasamento(
            item: c,
            pontos: pontos,
            quandoMs: c.inicioMs,
            temValor: identidade.forte,
          ),
        );
      }
      final decisaoPromocao = decidirCasamentoPontuado(pontuadasPromocao);
      Corrida? candidata = decisaoPromocao.escolhido;
      if (candidata == null && pontuadasPromocao.isNotEmpty) {
        emitirFalha(
          SiglaFalha.cas,
          leitura.app,
          leitura.lidoDaTela,
          'agendada-ambigua',
          evento.quando,
          evento.textos.join('|'),
        );
        avisos.add(
          'embarque com duas agendadas plausíveis (${leitura.app}): '
          'promoção recusada por ambiguidade — conferir',
        );
      }
      if (candidata != null) {
        alvo = candidata;
        promovendoAgendada = true;
        // v70: agendamento promovido entra inteiro; do ciclo
        // vêm só fase/embarque/aceite.
        leitura = LeituraTela(
          app: leitura.app,
          fase: leitura.fase,
          fraca: leitura.fraca,
          categoria: candidata.categoria,
          valor: candidata.valor,
          kmIda: candidata.kmIda,
          kmDestino: candidata.kmDestino,
          tempoMin: candidata.tempoMin,
          tempoIdaMin: candidata.tempoIdaMin,
          paradas: candidata.paradas,
          bairroEmbarque: candidata.bairroEmbarque,
          cidadeEmbarque: candidata.cidadeEmbarque,
          ufEmbarque: candidata.ufEmbarque,
          bairroDestino: candidata.bairroDestino,
          cidadeDestino: candidata.cidadeDestino,
          ufDestino: candidata.ufDestino,
          embarque: leitura.embarque,
          aceiteForte: leitura.aceiteForte,
          lidoDaTela: candidata.valorLidoDaTela,
          captureId: leitura.captureId,
        );
        avisos.add(
          'agendada promovida no embarque (${leitura.app}): '
          'valor previsto ${candidata.valor > 0 ? _brl(candidata.valor) : 'pendente'}'
          ' provisório até o valor final',
        );
      }
    }
    // v39 (rua 24/12): rascunho preso sem fim detectado não
    // pode absorver as próximas corridas por 4h. Aceite forte
    // novo após 20 min sem sinal da corrida aberta = corrida
    // nova; a anterior fecha como valor pendente editável,
    // com fim no último sinal visto.
    final alvoParaRegra20Min = alvo;
    // F1 (investigação 31/12): toast PURO "Corrida aceita"
    // repetido (sem valor/km/destino/categoria/embarque) é
    // indistinguível do toast da MESMA corrida — nunca
    // cancela corrida boa nem cria rascunho. Cancelar exige
    // evidência positiva de corrida nova: card pendente
    // confirmado abaixo (fecha a anterior e nasce a nova) ou
    // aceite com campos conflitantes com o alvo. Toast puro
    // com alvo aberto só atualiza o relógio dele (idempotente).
    final toastPuro =
        leitura.aceiteForte &&
        leitura.fase == FaseCorrida.aceita &&
        !leitura.embarque &&
        leitura.valor <= 0 &&
        leitura.kmIda <= 0 &&
        leitura.kmDestino <= 0 &&
        leitura.categoria.isEmpty &&
        leitura.bairroDestino.isEmpty &&
        leitura.bairroEmbarque.isEmpty;
    final aceiteMesmoAlvo = alvoParaRegra20Min != null &&
        ((leitura.captureId.isNotEmpty &&
                leitura.captureId == alvoParaRegra20Min.captureId) ||
            (leitura.valor > 0 &&
                alvoParaRegra20Min.valor > 0 &&
                (leitura.valor - alvoParaRegra20Min.valor).abs() <= 0.01 &&
                leitura.kmDestino > 0 &&
                alvoParaRegra20Min.kmDestino > 0 &&
                (leitura.kmDestino - alvoParaRegra20Min.kmDestino).abs() <=
                    0.1) ||
            (leitura.bairroDestino.isNotEmpty &&
                leitura.bairroDestino == alvoParaRegra20Min.bairroDestino &&
                leitura.valor > 0 &&
                (leitura.valor - alvoParaRegra20Min.valor).abs() <= 0.01));
    // Se o alvo já saiu do estado rascunho, só a mesma
    // captureId pode provar que este aceite é releitura do ciclo.
    // A busca é restrita a eventos com identidade; fluxo sem
    // captureId não faz varredura adicional da lista.
    if (!promovendoAgendada &&
        alvo == null &&
        leitura.fase == FaseCorrida.aceita &&
        leitura.aceiteForte &&
        leitura.captureId.isNotEmpty) {
      final appAceite = leitura.app;
      final captureAceite = leitura.captureId;
      var mesmoAceiteEmAberta = false;
      for (final c in trabalho) {
        if (c.automatica &&
            c.origem == appAceite &&
            c.captureId == captureAceite &&
            c.fimMs <= 0 &&
            !c.cancelada &&
            !c.agendada &&
            !c.agendadaVencida) {
          mesmoAceiteEmAberta = true;
          break;
        }
      }
      if (mesmoAceiteEmAberta) {
        emitirFalha(
          SiglaFalha.cas,
          appAceite,
          leitura.lidoDaTela,
          'aceite-repetido-ciclo-em-andamento',
          evento.quando,
          evento.textos.join('|'),
        );
        continue;
      }
    }
    if (!promovendoAgendada &&
        alvo != null &&
        leitura.fase == FaseCorrida.aceita &&
        !leitura.fraca &&
        // 20 min sem sinal não provam, sozinhos, uma corrida nova.
        // Só separar quando o aceite também traz identidade
        // positiva conflitante com a corrida que já está aberta.
        !aceiteMesmoAlvo &&
        !(toastPuro && alvo.valor > 0) &&
        alvo.atualizadaMs > 0 &&
        evento.quando.millisecondsSinceEpoch - alvo.atualizadaMs >
            const Duration(minutes: 20).inMilliseconds) {
      // v75: aceite novo forte muito antes do embarque
      // plausível = anterior cancelada (regra do cronômetro);
      // senão, fechamento provisório de sempre (v40).
      final expirada = fecharAnteriorPorAceiteNovo(
        alvo,
        aceiteNovoMs: evento.quando.millisecondsSinceEpoch,
        aceiteForte: leitura.aceiteForte,
      );
      final i = trabalho.indexWhere((c) => c.id == expirada.id);
      if (i >= 0) trabalho[i] = expirada;
      tocadas[expirada.id] = expirada;
      alvo = null;
    }
    // v79 (revisão de Imediato): aceite forte novo SEM card
    // com a anterior ainda antes do embarque plausível era o
    // buraco da regra do cronômetro — anterior com <5 min de
    // vida fundia com a nova num registro só. Se a decisão do
    // cronômetro diz cancelada e o aceite é distinto (não é
    // toast duplicado do mesmo aceite: vida >= 90 s e campos
    // presentes não idênticos aos da anterior), separa:
    // anterior cancelada reversível, nova nasce sozinha.
    if (!promovendoAgendada &&
        alvo != null &&
        leitura.aceiteForte &&
        !(toastPuro && alvo.valor > 0) &&
        alvo.inicioMs > 0 &&
        !aceiteMesmoAlvo &&
        evento.quando.millisecondsSinceEpoch - alvo.inicioMs >=
            const Duration(seconds: 90).inMilliseconds &&
        decidirFechamentoPorAceiteNovo(
              anterior: alvo,
              aceiteNovoMs: evento.quando.millisecondsSinceEpoch,
              aceiteForte: true,
            ) ==
            DecisaoAceiteNovo.canceladaAntesEmbarque &&
        !((leitura.valor > 0 &&
                (leitura.valor - alvo.valor).abs() <= 0.01 &&
                leitura.kmDestino > 0 &&
                (leitura.kmDestino - alvo.kmDestino).abs() <= 0.1) ||
            (leitura.bairroDestino.isNotEmpty &&
                leitura.bairroDestino == alvo.bairroDestino &&
                leitura.valor > 0 &&
                (leitura.valor - alvo.valor).abs() <= 0.01))) {
      final expirada = fecharAnteriorPorAceiteNovo(
        alvo,
        aceiteNovoMs: evento.quando.millisecondsSinceEpoch,
        aceiteForte: true,
      );
      final i = trabalho.indexWhere((c) => c.id == expirada.id);
      if (i >= 0) trabalho[i] = expirada;
      tocadas[expirada.id] = expirada;
      avisos.add(
        'aceite novo sem card antes do embarque: anterior '
        'cancelada (${leitura.app}), fora do bruto — '
        'reversível na aba Corridas',
      );
      alvo = null;
    }
    // v43 (rua 24/12 17:42→18:05): aceite forte novo com a
    // anterior já em andamento (sinais depois do início) é
    // encadeamento mesmo sem card capturado e sem 20 min de
    // silêncio — a anterior fecha marcada (valor final não
    // visto) e a nova nasce separada. Toast duplicado do
    // mesmo aceite (segundos depois) não separa: exige
    // anterior com pelo menos 5 min de vida e sinal posterior
    // ao início.
    if (!promovendoAgendada &&
        alvo != null &&
        leitura.aceiteForte &&
        !(toastPuro && alvo.valor > 0) &&
        !aceiteMesmoAlvo &&
        alvo.inicioMs > 0 &&
        evento.quando.millisecondsSinceEpoch - alvo.inicioMs >
            const Duration(minutes: 5).inMilliseconds &&
        alvo.atualizadaMs - alvo.inicioMs >
            const Duration(minutes: 2).inMilliseconds) {
      final expirada = fecharAnteriorPorAceiteNovo(
        alvo,
        aceiteNovoMs: evento.quando.millisecondsSinceEpoch,
        aceiteForte: leitura.aceiteForte,
      );
      final i = trabalho.indexWhere((c) => c.id == expirada.id);
      if (i >= 0) trabalho[i] = expirada;
      tocadas[expirada.id] = expirada;
      avisos.add(
        expirada.cancelada
            ? 'aceite novo antes do embarque: anterior cancelada '
                  '(${leitura.app}), fora do bruto — reversível na '
                  'aba Corridas'
            : 'aceite novo fechou a anterior (${leitura.app}): '
                  'fim ${_hora(DateTime.fromMillisecondsSinceEpoch(expirada.fimMs))}'
                  '${expirada.valor > 0 ? ', valor ${_brl(expirada.valor)} provisório (reajuste a confirmar)' : ', valor pendente'}',
      );
      alvo = null;
    }
    // v55 (rua 25/12 19:29→19:49, dump): encadeada Uber sem
    // card capturado e sem toast — o aceite da próxima é só
    // "Aguardando usuário" no embarque dela, minutos depois do
    // andamento da anterior chegar ao destino (telas de
    // navegação até o embarque são sem-fase e não entram na
    // fila, daí o silêncio). Sem isto as duas fundiam num
    // registro só. Guardas: anterior já em andamento
    // (kmDestino visto), vida > 5 min, silêncio > 45 s e sem
    // valor do card (com card, quem separa é o card, abaixo).
    // "Solicitações pausadas" em andamento (19:55, mesma
    // corrida) não é embarque e não separa.
    if (!promovendoAgendada &&
        alvo != null &&
        leitura.fase == FaseCorrida.aceita &&
        leitura.embarque &&
        alvo.kmDestino > 0 &&
        alvo.valor <= 0 &&
        !alvo.valorDoCard &&
        alvo.inicioMs > 0 &&
        evento.quando.millisecondsSinceEpoch - alvo.inicioMs >
            const Duration(minutes: 5).inMilliseconds &&
        alvo.atualizadaMs - alvo.inicioMs >
            const Duration(minutes: 2).inMilliseconds &&
        evento.quando.millisecondsSinceEpoch - alvo.atualizadaMs >
            const Duration(seconds: 45).inMilliseconds) {
      final expirada = alvo.copiarCom(
        status: 'pendente-valor',
        fimMs: alvo.fimMs > 0 ? alvo.fimMs : alvo.atualizadaMs,
      );
      final i = trabalho.indexWhere((c) => c.id == expirada.id);
      if (i >= 0) trabalho[i] = expirada;
      tocadas[expirada.id] = expirada;
      avisos.add(
        'embarque novo fechou a anterior (${leitura.app}): '
        'fim ${_hora(DateTime.fromMillisecondsSinceEpoch(expirada.fimMs))}'
        ', valor pendente',
      );
      alvo = null;
    }
    // v40: aceite/fase seguinte confirma o card pendente — o
    // registro nasce com valor/km/tempo/destino do primeiro
    // card. Com corrida aberta do mesmo app, o card é da
    // próxima: só confirma em aceite novo posterior ao último
    // sinal da aberta (que fecha como pendente/fechada), nunca
    // mistura as duas. Sinal fraco de andamento (overlay da
    // 99) também confirma: ele só existe com corrida ativa.
    CardPendente? cardConfirmado;
    // v70: casamento escolhe UM retrato inteiro da fila da
    // oferta (pontuação em FilaOfertas.escolherCasamento).
    final card = filaOfertas.escolherCasamento(
      leitura,
      evento.quando.millisecondsSinceEpoch,
    );
    // v66 (feedback 13:58): 99 12:54 — OCR leu o card
    // exclusiva (R$ 11,40) no mesmo minuto do aceite, mas o
    // toast não veio e quem fechou foi a espera 31 min
    // depois; candidato nunca casou e o valor ficou pendente.
    // Fechamento por espera com alvo pendente aplica o
    // candidato do mesmo app nascido junto do início.
    final fechaEsperaComCandidato =
        leitura.fraca &&
        leitura.fase == FaseCorrida.encerrada &&
        alvo != null &&
        alvo.valor <= 0 &&
        card != null &&
        card.valor > 0 &&
        alvo.inicioMs > 0 &&
        (card.quandoMs - alvo.inicioMs).abs() <=
            const Duration(minutes: 10).inMilliseconds;
    if (card != null &&
        (!(leitura.fraca && leitura.fase == FaseCorrida.encerrada) ||
            fechaEsperaComCandidato)) {
      // v59 (rua 26/12 05:38→05:52, dump): corrida 99 acabou,
      // lista voltou 05:48, toast de aceite da segunda nao
      // veio e o andamento-fraco (km/h) dela foi absorvido
      // pela primeira presa — o fraco atualizava atualizadaMs
      // e o card nunca era "posterior ao ultimo sinal".
      // Aceite forte confirma sempre; andamento-fraco >= 60 s
      // depois de um card visto com a anterior ja com 5+ min
      // de vida e corrida nova (overlay da anterior nao volta
      // minutos depois da lista), fecha a anterior marcada.
      // 30/12 (Harley, fantasmas confirmando): encerrada de
      // CONSULTA (ganhos/"última viagem" revisitada) sem
      // corrida aberta NÃO confirma card pendente — card
      // recusado/expirado + abrir ganhos nascia fechado com
      // valor de outra corrida. Valor do card confirma no
      // aceite/embarque/andamento; consulta só fecha quem já
      // existe (alvo/pendente). Encerrada de desfecho
      // (finalizada/como foi) segue confirmando (v40).
      // Integridade v90: andamento forte com corrida aberta
      // é sinal DA anterior — não confirma card novo nem a
      // fecha (card recusado/encadeado visto durante a
      // corrida não vira corrida pelo andamento dela).
      // Quem separa é aceite forte ou embarque; andamento
      // fraco mantém a exceção v59 abaixo.
      // Identidade card × alvo: mesmo ciclo/captura, ou valor
      // igual com categoria/destino iguais. Andamento só
      // confirma card do PRÓPRIO alvo; andamento sem alvo
      // nunca confirma card nem cria registro (aceite perdido
      // espera aceite/embarque/final, valor não nasce do
      // sinal de corrida em curso de outra pessoa).
      bool mesmoLocalGate(String a, String b) =>
          a.isNotEmpty &&
          b.isNotEmpty &&
          a.trim().toLowerCase() == b.trim().toLowerCase();
      // Feedback 13 (31/12, Uber Comfort 11:51 R$ 36,18):
      // aceite sem card nasceu fragmento só-embarque (11:52,
      // R$ 0, 4,1 km/11 min, Sao Bento); o card sem valor
      // pousou depois e o aceite forte (11:55) confirmou o
      // retrato como corrida NOVA porque identidade exigia
      // captureId igual ou valor > 0 igual — valor 0 dos dois
      // lados era "sem identidade" e o fragmento fechou
      // pendente-valor ao lado do principal. Identidade sem
      // dinheiro do fragmento: mesmo app (alvo já é do app),
      // fragmento rascunho sem valor/kmDestino/valorDoCard,
      // bairro de embarque igual, kmIda igual (tolerância
      // 0,2), sem conflito de categoria/destino, card e
      // aceite dentro de 10 min do início do fragmento e
      // nenhuma outra corrida do app fechada entre o início
      // e a captura (guarda anti-encadeada: card da próxima
      // com a anterior já fechada não funde). Fundir =
      // aplicar o retrato NO fragmento, mantendo inicioMs.
      bool localConflitaGate(String a, String b) =>
          a.isNotEmpty &&
          b.isNotEmpty &&
          a.trim().toLowerCase() != b.trim().toLowerCase();
      final alvoFragmento = alvo;
      final fusaoFragmento =
          alvoFragmento != null &&
          !card.semDadosDeIdentidade &&
          alvoFragmento.rascunho &&
          !alvoFragmento.agendada &&
          alvoFragmento.valor <= 0 &&
          !alvoFragmento.valorDoCard &&
          alvoFragmento.kmDestino <= 0 &&
          alvoFragmento.fimMs <= 0 &&
          alvoFragmento.inicioMs > 0 &&
          mesmoLocalGate(card.bairroEmbarque, alvoFragmento.bairroEmbarque) &&
          card.kmIda > 0 &&
          alvoFragmento.kmIda > 0 &&
          (card.kmIda - alvoFragmento.kmIda).abs() <= 0.2 &&
          !localConflitaGate(card.categoria, alvoFragmento.categoria) &&
          !localConflitaGate(card.bairroDestino, alvoFragmento.bairroDestino) &&
          card.quandoMs >= alvoFragmento.inicioMs &&
          card.quandoMs - alvoFragmento.inicioMs <=
              const Duration(minutes: 10).inMilliseconds &&
          evento.quando.millisecondsSinceEpoch >= alvoFragmento.inicioMs &&
          evento.quando.millisecondsSinceEpoch - alvoFragmento.inicioMs <=
              const Duration(minutes: 10).inMilliseconds &&
          !trabalho.any(
            (c) =>
                c.id != alvoFragmento.id &&
                c.automatica &&
                c.origem == leitura!.app &&
                c.fimMs > alvoFragmento.inicioMs &&
                c.fimMs <= card.quandoMs,
          );
      final identidadeCardAlvo =
          alvo != null &&
          (fusaoFragmento ||
              (card.cycleId.isNotEmpty && card.cycleId == alvo.cycleId) ||
              (card.captureId.isNotEmpty && card.captureId == alvo.captureId) ||
              (card.valor > 0 &&
                  alvo.valor > 0 &&
                  (card.valor - alvo.valor).abs() < 0.01 &&
                  (mesmoLocalGate(card.categoria, alvo.categoria) ||
                      mesmoLocalGate(card.bairroDestino, alvo.bairroDestino))));
      // Exceção v59 sem dinheiro: placeholder/lista sem valor
      // + andamento-fraco tardio só SEPARA a segunda corrida
      // (registro nasce sem valor, pendente) — placeholder
      // nunca confirma valor, cycleId ou captureId.
      final separacaoV59 =
          card.semDadosDeIdentidade &&
          leitura.fraca &&
          leitura.fase == FaseCorrida.andamento &&
          alvo != null &&
          alvo.inicioMs > 0 &&
          card.quandoMs - alvo.inicioMs >
              const Duration(minutes: 5).inMilliseconds &&
          evento.quando.millisecondsSinceEpoch - card.quandoMs >=
              const Duration(seconds: 60).inMilliseconds;
      final confirma =
          !promovendoAgendada &&
          (separacaoV59 ||
              (!card.semDadosDeIdentidade &&
                  (fechaEsperaComCandidato ||
                      (leitura.fase == FaseCorrida.andamento
                          ? identidadeCardAlvo
                          : leitura.encerradaConsulta
                          ? false
                          : leitura.aceiteForte ||
                                (alvo == null
                                    ? leitura.fase == FaseCorrida.aceita ||
                                          leitura.fase == FaseCorrida.encerrada
                                    : identidadeCardAlvo ||
                                          (leitura.fase == FaseCorrida.aceita &&
                                              card.quandoMs >
                                                  alvo.atualizadaMs))))));
      if (confirma) {
        if (alvo != null && !fechaEsperaComCandidato && !identidadeCardAlvo) {
          // v75: card novo confirmado por aceite forte muito
          // antes do embarque plausível da anterior = ela
          // cancelou; senão terminou já com outra aceita e o
          // valor final não foi visto (reajuste, Marcus 24/12).
          final expirada = fecharAnteriorPorAceiteNovo(
            alvo,
            aceiteNovoMs: evento.quando.millisecondsSinceEpoch,
            aceiteForte: leitura.aceiteForte,
          );
          final i = trabalho.indexWhere((c) => c.id == expirada.id);
          if (i >= 0) trabalho[i] = expirada;
          tocadas[expirada.id] = expirada;
          alvo = null;
        }
        cardConfirmado = card;
        if (fusaoFragmento) {
          avisos.add(
            'fragmento sem valor fundido com card (${leitura.app}): '
            'retrato aplicado no registro do aceite, início mantido',
          );
          emitirFalha(
            SiglaFalha.cas,
            leitura.app,
            leitura.lidoDaTela,
            'fragmento-fundido-card',
            evento.quando,
            evento.textos.join('|'),
          );
        }
        flushCiclo(card.cycleIdEfetivo);
        emitirCiclo(
          card.cycleIdEfetivo,
          evento.quando,
          EtapaCiclo.aceite,
          ResultadoCiclo.ok,
          'aceite-casado',
        );
        // Escolhido casou: retratos do app morrem aqui
        // (nota/selos junto, nunca persistem).
        filaOfertas.descartarImediatosDoApp(
          card.app,
          agoraMs: evento.quando.millisecondsSinceEpoch,
        );
        // v70 retrato inteiro: campos da oferta vêm TODOS do
        // retrato escolhido; do ciclo vêm só fase/embarque/
        // aceite e, no fechamento, valor/tempo finais
        // inequívocos (regra do valor anunciado). Nada de
        // completar campo vazio com outra tela.
        leitura = LeituraTela(
          app: leitura.app,
          fase: leitura.fase,
          fraca: leitura.fraca,
          categoria: card.categoria,
          // Valor do card manda; pós-corrida só troca se mostrar
          // valor final inequívoco (divergência vai pro log).
          valor: leitura.fase == FaseCorrida.encerrada && leitura.valor > 0
              ? leitura.valor
              : (card.valor > 0 ? card.valor : leitura.valor),
          kmIda: card.kmIda,
          // Encerrada traz o km final (lista de ganhos);
          // sem ele, fica o estimado do card.
          kmDestino:
              leitura.fase == FaseCorrida.encerrada && leitura.kmDestino > 0
              ? leitura.kmDestino
              : card.kmDestino,
          // Tempo estimado do card; encerrada traz o tempo final.
          tempoMin:
              leitura.fase == FaseCorrida.encerrada && leitura.tempoMin > 0
              ? leitura.tempoMin
              : (card.tempoMin > 0 ? card.tempoMin : leitura.tempoMin),
          tempoIdaMin: card.tempoIdaMin,
          paradas: card.paradas,
          bairroEmbarque: card.bairroEmbarque,
          cidadeEmbarque: card.cidadeEmbarque,
          ufEmbarque: card.ufEmbarque,
          bairroDestino: card.bairroDestino,
          cidadeDestino: card.cidadeDestino,
          ufDestino: card.ufDestino,
          embarque: leitura.embarque,
          aceiteForte: leitura.aceiteForte,
          lidoDaTela: card.lidoDaTela,
          tipoOferta: card.tipoOferta,
          exclusivaProvada: card.exclusivaProvada,
          captureId: card.captureId,
          extracaoAmbigua: card.extracaoAmbigua || leitura.extracaoAmbigua,
          valorFinalInequivoco: leitura.valorFinalInequivoco,
        );
      }
    }
    // v71 CAS: aceite forte sem retrato casado (card não
    // capturado ou expirado) — registro nasce sem valor do
    // card, como já nascia; só a etiqueta é nova. Recusa por
    // ambiguidade (30/12) etiqueta aceite-ambiguo: havia
    // candidato, faltou confiança — não herda cycleId.
    if (leitura.fase == FaseCorrida.aceita &&
        leitura.aceiteForte &&
        cardConfirmado == null &&
        alvo == null &&
        !promovendoAgendada) {
      final ambiguo = filaOfertas.ultimoCasamentoAmbiguo;
      emitirFalha(
        SiglaFalha.cas,
        leitura.app,
        leitura.lidoDaTela,
        ambiguo ? 'aceite-ambiguo' : 'aceite-sem-retrato',
        evento.quando,
        evento.textos.join('|'),
      );
      flushCiclo(idEvento());
      emitirCiclo(
        idEvento(),
        evento.quando,
        EtapaCiclo.aceite,
        ambiguo ? ResultadoCiclo.ambiguo : ResultadoCiclo.pendente,
        ambiguo ? 'aceite-ambiguo' : 'aceite-sem-retrato',
      );
    }
    // Andamento sem identidade havendo rascunho aberto do
    // app: não confirma dinheiro, não confirma card pendente
    // nem cria segundo registro (duplicação Harley; reauditoria
    // 2 item 4). Fusão v91 com o furo 7 do Claude: com UMA
    // única corrida aberta do mesmo app, sem conflito de
    // categoria e dentro de 2h do início, o andamento atualiza
    // SÓ o relógio (atualizadaMs) dela — motorista não tem duas
    // corridas do mesmo app ao mesmo tempo, e guardas que
    // decidem sobre relógio velho erram. Valor/km/categoria/
    // bairro da tela sem identidade nunca entram.
    if (leitura.fase == FaseCorrida.andamento &&
        !leitura.fraca &&
        alvo == null &&
        alvosCandidatos.isNotEmpty &&
        !promovendoAgendada) {
      final unica = alvosCandidatos.length == 1
          ? alvosCandidatos.single
          : null;
      final conflitoCategoria =
          unica != null &&
          leitura.categoria.isNotEmpty &&
          unica.categoria.isNotEmpty &&
          leitura.categoria.toLowerCase() != unica.categoria.toLowerCase();
      final dentroJanela =
          unica != null &&
          unica.inicioMs > 0 &&
          evento.quando.millisecondsSinceEpoch >= unica.inicioMs &&
          evento.quando.millisecondsSinceEpoch - unica.inicioMs <=
              const Duration(hours: 2).inMilliseconds;
      final semCardPendenteDoApp = !filaOfertas.mapa.values.any(
        (c) => c.app == leitura!.app,
      );
      if (unica != null &&
          !conflitoCategoria &&
          dentroJanela &&
          semCardPendenteDoApp) {
        // Feedback 13 (T13-5): sem card, o fragmento só tem o
        // trecho de embarque; andamento da MESMA corrida é a
        // única fonte do km/destino da viagem antes do fim.
        // Guardas estreitas: única aberta, fragmento sem
        // valor/kmDestino/destino, categoria igual provada
        // (ambos presentes), destino+kmDestino presentes no
        // andamento e janela de 45 min do início. Só
        // kmDestino/destino/tempo entram — valor, categoria
        // e embarque da tela sem identidade continuam fora,
        // e encerrada com km corrige o restante estimado.
        final completaFragmento =
            unica.valor <= 0 &&
            !unica.valorDoCard &&
            unica.kmDestino <= 0 &&
            unica.bairroDestino.isEmpty &&
            leitura.categoria.isNotEmpty &&
            unica.categoria.isNotEmpty &&
            leitura.categoria.toLowerCase() ==
                unica.categoria.toLowerCase() &&
            leitura.bairroDestino.isNotEmpty &&
            leitura.kmDestino > 0 &&
            evento.quando.millisecondsSinceEpoch - unica.inicioMs <=
                const Duration(minutes: 45).inMilliseconds;
        final relogio = unica.copiarCom(
          kmDestino: completaFragmento ? leitura.kmDestino : unica.kmDestino,
          bairroDestino: completaFragmento
              ? leitura.bairroDestino
              : unica.bairroDestino,
          cidadeDestino: completaFragmento
              ? leitura.cidadeDestino
              : unica.cidadeDestino,
          ufDestino: completaFragmento ? leitura.ufDestino : unica.ufDestino,
          tempoMin: completaFragmento && leitura.tempoMin > unica.tempoMin
              ? leitura.tempoMin
              : unica.tempoMin,
          atualizadaMs:
              evento.quando.millisecondsSinceEpoch > unica.atualizadaMs
              ? evento.quando.millisecondsSinceEpoch
              : unica.atualizadaMs,
        );
        final i = trabalho.indexWhere((c) => c.id == unica.id);
        if (i >= 0) trabalho[i] = relogio;
        tocadas[relogio.id] = relogio;
        emitirFalha(
          SiglaFalha.cas,
          leitura.app,
          leitura.lidoDaTela,
          completaFragmento
              ? 'andamento-completou-fragmento'
              : 'andamento-sem-identidade-relogio',
          evento.quando,
          evento.textos.join('|'),
        );
        continue;
      }
      emitirFalha(
        SiglaFalha.cas,
        leitura.app,
        leitura.lidoDaTela,
        'andamento-sem-identidade',
        evento.quando,
        evento.textos.join('|'),
      );
      continue;
    }
    // v27: sinal fraco (km/h, gravação) sem corrida aberta na
    // sessão não cria registro — só atualiza quem já existe
    // (ou confirma card pendente, v40, acima).
    if (alvo == null && leitura.fraca && cardConfirmado == null) continue;
    // Andamento forte sem alvo anota pendente SEM valor
    // (v20/v21: corrida existe, valor não capturado, fora do
    // bruto) — mas nunca confirma card pendente: confirmação
    // financeira exige aceite/embarque/final ou identidade
    // card×alvo, acima.
    // v28: retorno à espera só fecha corrida com pelo menos
    // 2 min de vida — abrir o menu logo após aceitar não encerra.
    if (leitura.fraca &&
        leitura.fase == FaseCorrida.encerrada &&
        alvo != null &&
        alvo.inicioMs > 0 &&
        evento.quando.millisecondsSinceEpoch - alvo.inicioMs <
            const Duration(minutes: 2).inMilliseconds) {
      continue;
    }
    // v27: tela de ganhos ("ÚLTIMA VIAGEM") fecha o pendente de
    // valor mais recente do mesmo app, mesmo depois da janela
    // curta de reabertura — sem duplicar nem usar total do dia.
    if (alvo == null &&
        leitura.fase == FaseCorrida.encerrada &&
        leitura.valor > 0) {
      // Feedback 13: sobrando fragmento só-embarque e o
      // registro da viagem, a encerrada com valor fecha o da
      // viagem (destino/kmDestino), não o fragmento mais
      // próximo no relógio. Faixas: destino igual ao da tela
      // > tem destino/km de viagem > fragmento; dentro da
      // faixa, o menor atraso decide como antes.
      Corrida? pendenteMaisProximo;
      var menorAtrasoMs = const Duration(hours: 4).inMilliseconds + 1;
      var melhorFaixa = -1;
      for (final c in trabalho) {
        if (!c.automatica || c.origem != leitura.app) continue;
        if (!c.valorPendente) continue;
        // v64: ultima viagem UberX nao fecha pendente Comfort.
        if (leitura.categoria.isNotEmpty &&
            c.categoria.isNotEmpty &&
            leitura.categoria != c.categoria) {
          continue;
        }
        final quando = c.fimMs > 0
            ? DateTime.fromMillisecondsSinceEpoch(c.fimMs)
            : quandoCorrida(c);
        if (quando == null || evento.quando.isBefore(quando)) continue;
        final atrasoMs = evento.quando.difference(quando).inMilliseconds;
        final faixa =
            (leitura.bairroDestino.isNotEmpty &&
                c.bairroDestino.trim().toLowerCase() ==
                    leitura.bairroDestino.trim().toLowerCase())
            ? 2
            : (c.kmDestino > 0 && c.bairroDestino.isNotEmpty)
            ? 1
            : 0;
        if (atrasoMs <= const Duration(hours: 4).inMilliseconds &&
            (faixa > melhorFaixa ||
                (faixa == melhorFaixa && atrasoMs < menorAtrasoMs))) {
          melhorFaixa = faixa;
          menorAtrasoMs = atrasoMs;
          pendenteMaisProximo = c;
        }
      }
      alvo = pendenteMaisProximo;
    }
    // Tela final reaberta: escolhe a corrida temporalmente mais próxima,
    // não simplesmente a primeira da lista reversa. Com corridas
    // consecutivas do mesmo app/categoria, a ordem da lista pode não
    // coincidir com a proximidade do evento de captura.
    if (alvo == null && leitura.fase == FaseCorrida.encerrada) {
      Corrida? corridaMaisProxima;
      var menorDistanciaMs = const Duration(minutes: 45).inMilliseconds + 1;
      for (final c in trabalho) {
        if (!c.automatica || c.origem != leitura.app || c.rascunho) continue;
        if (leitura.categoria.isNotEmpty &&
            c.categoria.isNotEmpty &&
            leitura.categoria != c.categoria) {
          continue;
        }
        // v19: janela a partir do FIM detectado (corrida longa
        // reaberta depois não duplica); sem fim, do início.
        final quando = c.fimMs > 0
            ? DateTime.fromMillisecondsSinceEpoch(c.fimMs)
            : quandoCorrida(c);
        if (quando == null) continue;
        final distanciaMs = evento.quando
            .difference(quando)
            .inMilliseconds
            .abs();
        if (distanciaMs <= const Duration(minutes: 45).inMilliseconds &&
            distanciaMs < menorDistanciaMs) {
          menorDistanciaMs = distanciaMs;
          corridaMaisProxima = c;
        }
      }
      alvo = corridaMaisProxima;
    }
    // A busca de tela final reaberta usa janela absoluta; bloquear
    // explicitamente callbacks cuja captura antecede o fim já salvo.
    if (alvo != null &&
        !alvo.rascunho &&
        eventoAnteriorAoFechamento(
          corrida: alvo,
          eventoMs: evento.quando.millisecondsSinceEpoch,
        )) {
      emitirFalha(
        SiglaFalha.fch,
        leitura.app,
        leitura.lidoDaTela,
        'tela-final-anterior-ao-fechamento',
        evento.quando,
        evento.textos.join('|'),
      );
      continue;
    }
    // v63 (rua 26/12 09h54): abrir ganhos do dia/última
    // corrida disparava "Corrida anotada — valor nao
    // capturado • encerrada" sem corrida nova. Tela de
    // ganhos/última viagem NÃO é encerramento novo: sem
    // aceite/candidato confirmado e sem pendente existente
    // do mesmo app/janela, não cria registro nem notifica.
    // Valor final só fecha pendente que já existe (acima).
    if (leitura.fase == FaseCorrida.encerrada &&
        alvo == null &&
        cardConfirmado == null) {
      avisos.add(
        'ganhos revisitado (${leitura.app}) ${_hora(evento.quando)}: '
        'sem pendente/candidato — nenhum registro novo',
      );
      emitirFalha(
        SiglaFalha.fch,
        leitura.app,
        leitura.lidoDaTela,
        'ganhos-revisitado-sem-pendente',
        evento.quando,
        evento.textos.join('|'),
      );
      continue;
    }
    // v21: corrida nova logo após fechar a anterior é o normal na
    // rua (log real: encerrou 08:00, próxima aceita 08:01) — a
    // guarda antiga de 10 min bloquearia a segunda corrida.
    // Registro sem valor é válido (Uber não mostra R$ na tela):
    // nasce rascunho e, ao encerrar sem valor capturado, vira
    // 'pendente-valor', fora do bruto até corrigir/capturar.

    final alvoExistia = alvo != null;
    // Confirmação só na tela encerrada: início é o do card,
    // não o do fim (duração não pode nascer zerada).
    final inicioNovo =
        cardConfirmado != null && leitura.fase == FaseCorrida.encerrada
        ? DateTime.fromMillisecondsSinceEpoch(cardConfirmado.quandoMs)
        : evento.quando;
    final base =
        alvo ??
        Corrida(
          data: _isoData(inicioNovo),
          hora: _hora(inicioNovo),
          valor: 0,
          origem: leitura.app,
          id: 'auto-${evento.quando.millisecondsSinceEpoch}-${leitura.app}',
          automatica: true,
          status: 'rascunho',
          sessaoId: 's${evento.quando.millisecondsSinceEpoch}-${leitura.app}',
          // v19: aceite detectado = início do relógio da corrida.
          inicioMs: inicioNovo.millisecondsSinceEpoch,
          atualizadaMs: evento.quando.millisecondsSinceEpoch,
        );

    // v40: valor final diferente do card é registrado e a
    // divergência vai pro log mascarado (só app e valores).
    final valorCard =
        cardConfirmado?.valor ?? (base.valorDoCard ? base.valor : 0);
    if (leitura.fase == FaseCorrida.encerrada &&
        valorCard > 0 &&
        leitura.valor > 0 &&
        (leitura.valor - valorCard).abs() >= 0.01) {
      divergencias.add(
        'valor divergiu do card (${leitura.app}): '
        'card ${_brl(valorCard)}, final ${_brl(leitura.valor)}',
      );
    }
    // v64 faixas de divergencia card/existente x final:
    // pequena (<=R$0,50 e <=5%) final vence sem desfianca
    // (13,26 x 13,39); grande (>R$1 e >10%) NAO aplica sem
    // confirmar (total do dia 25,61 sobre 12,22); media
    // aplica marcado reajuste. OCR parcial e excecao.
    var valorAplicado = leitura.valor;
    var finalAplicado = valorFinalVisto > 0;
    if (leitura.fase == FaseCorrida.encerrada && valorFinalVisto > 0) {
      final referencia = valorCard > 0 ? valorCard : base.valor;
      final cardEraOcrDiv =
          base.valorLidoDaTela || (cardConfirmado?.lidoDaTela ?? false);
      // Excesso provado contra o card (tempo/km finais >20%
      // acima do estimado) libera a divergência grande;
      // seção forte sozinha não libera (Marcus 30/12 12:06).
      final estimadoGate = base.tempoEstimadoMin > 0
          ? base.tempoEstimadoMin
          : (cardConfirmado?.tempoMin ?? 0);
      final kmEstimadoGate = base.kmDestino > 0
          ? base.kmDestino
          : (cardConfirmado?.kmDestino ?? 0);
      final excessoProvado =
          (estimadoGate > 0 && leitura.tempoMin > estimadoGate * 1.2) ||
          (kmEstimadoGate > 0 && leitura.kmDestino > kmEstimadoGate * 1.2);
      if (referencia > 0 &&
          !cardEraOcrDiv &&
          !leitura.valorFinalInequivoco &&
          !excessoProvado) {
        final diff = (valorFinalVisto - referencia).abs();
        if (diff > 1.00 && diff > referencia * 0.10) {
          valorAplicado = referencia;
          finalAplicado = false;
          avisos.add(
            'valor final nao aplicado (${leitura.app}): '
            '${_brl(valorFinalVisto)} diverge de '
            '${_brl(referencia)} — mantido, confirmar',
          );
          emitirFalha(
            SiglaFalha.fch,
            leitura.app,
            leitura.lidoDaTela,
            'valor-final-nao-aplicado',
            evento.quando,
            evento.textos.join('|'),
          );
        }
      }
    }
    if (cardConfirmado != null &&
        cardConfirmado.valor > 0 &&
        !base.valorDoCard) {
      valoresDoCard++;
    }
    if (cardConfirmado != null &&
        cardConfirmado.lidoDaTela &&
        cardConfirmado.valor > 0 &&
        !base.valorLidoDaTela) {
      valoresLidosDaTela++;
    }
    // v40 reajuste a confirmar: tela final com valor confirma e
    // desmarca; sem valor final e duração real muito acima da
    // estimada do card (ex. 10 min estimados, 60 reais), marca
    // com o valor do card provisório.
    var reajuste =
        base.agendada ||
        base.reajusteAConfirmar ||
        (cardConfirmado?.valorImplausivel ?? false) ||
        leitura.valorImplausivel ||
        (cardConfirmado?.ambiguo ?? false) ||
        // Extração ambígua respeitada: km/tempo sem dono na
        // captura não confirma valor sozinho.
        (cardConfirmado?.extracaoAmbigua ?? false) ||
        leitura.extracaoAmbigua ||
        // v56: valor do Radar é candidato de vitrine, não
        // aceite — nasce marcado conferir até o valor final.
        (cardConfirmado?.tipoOferta == 'radar' &&
            (cardConfirmado?.valor ?? 0) > 0);
    // Motivo fechado rastreável do conferir (sem texto livre).
    var reajusteMotivo = base.reajusteMotivo;
    if ((cardConfirmado?.valorImplausivel ?? false) ||
        leitura.valorImplausivel) {
      reajusteMotivo = 'valor-implausivel';
    } else if (cardConfirmado?.extracaoAmbigua == true ||
        leitura.extracaoAmbigua) {
      reajusteMotivo = 'extracao-ambigua';
    } else if (cardConfirmado?.ambiguo == true) {
      reajusteMotivo = 'card-ambiguo';
    } else if (cardConfirmado?.tipoOferta == 'radar') {
      reajusteMotivo = 'radar';
    }
    // v60 (rua 26/12): o mesmo valor de OCR (R$ 6,39) apareceu
    // em card da 99 e da Uber em minutos — campo fixo/
    // sobreposição pescada pela captura, não dois cards
    // iguais. Repetido entre apps nasce provisório marcado
    // (fora do bruto) até o valor final confirmar.
    if (cardConfirmado != null &&
        cardConfirmado.lidoDaTela &&
        cardConfirmado.valor > 0) {
      final valorRepetido = cardConfirmado.valor;
      final appAtual = leitura.app;
      final repetido = trabalho.any(
        (c) =>
            c.automatica &&
            c.origem != appAtual &&
            c.valorLidoDaTela &&
            (c.valor - valorRepetido).abs() < 0.01 &&
            c.inicioMs > 0 &&
            (evento.quando.millisecondsSinceEpoch - c.inicioMs).abs() <=
                const Duration(minutes: 15).inMilliseconds,
      );
      if (repetido && !reajuste) {
        reajuste = true;
        reajusteMotivo = 'ocr-repetido';
        avisos.add(
          'valor de tela repetido entre apps (${leitura.app}): '
          '${_brl(cardConfirmado.valor)} provisório até o valor final',
        );
        emitirFalha(
          SiglaFalha.cas,
          leitura.app,
          true,
          'valor-repetido-entre-apps',
          evento.quando,
          evento.textos.join('|'),
        );
      }
    }
    // v60 plausibilidade cruzada na hora do card: valor de OCR
    // com só o trecho até o embarque e R$/km do trecho alto
    // demais é leitura incompleta (km da viagem não veio) —
    // provisório marcado até o final complementar, sem
    // renotificar nem reabrir registro.
    if (cardConfirmado != null &&
        cardConfirmado.lidoDaTela &&
        cardConfirmado.valor > 0 &&
        cardConfirmado.kmDestino <= 0 &&
        cardConfirmado.kmIda > 0 &&
        cardConfirmado.valor / cardConfirmado.kmIda > 6 &&
        !reajuste) {
      reajuste = true;
      reajusteMotivo = 'km-incompleto';
      avisos.add(
        'card com km incompleto (${leitura.app}): '
        '${_brl(cardConfirmado.valor)} em trecho de '
        '${_km(cardConfirmado.kmIda)} — provisório até o valor final',
      );
      emitirFalha(
        SiglaFalha.cas,
        leitura.app,
        true,
        'km-incompleto-no-card',
        evento.quando,
        evento.textos.join('|'),
      );
    }
    final estimadoMin = base.tempoEstimadoMin > 0
        ? base.tempoEstimadoMin
        : (cardConfirmado?.tempoMin ??
              (leitura.fase == FaseCorrida.aceita ? leitura.tempoMin : 0));
    if (leitura.fase == FaseCorrida.encerrada) {
      if (valorFinalVisto > 0) {
        // v61 (Marcus 08:33): valor anunciado geralmente é o
        // recebido; só aumenta se tempo/km exceder o
        // anunciado, e nem sempre o ajuste acontece. Final
        // MAIOR que o card é reajuste a confirmar; final
        // igual confirma sem desconfiança. Exceção: valor de
        // card lido por OCR pode ser leitura parcial — final
        // maior aí confirma a leitura errada, não reajuste.
        final cardEraOcr =
            base.valorLidoDaTela || (cardConfirmado?.lidoDaTela ?? false);
        // Excedente comprovado de tempo explica o aumento e
        // confirma; sem excedente, final maior é reajuste a
        // confirmar (nem sempre o ajuste acontece).
        final realMinFinal = leitura.tempoMin > 0
            ? leitura.tempoMin
            : (base.tempoMin > 0
                  ? base.tempoMin
                  : (base.inicioMs > 0
                        ? ((evento.quando.millisecondsSinceEpoch -
                                      base.inicioMs) /
                                  60000)
                              .round()
                        : 0));
        final excedeuTempo =
            estimadoMin > 0 && realMinFinal > estimadoMin * 1.2;
        // Harley 30/12: Comfort card 12,0 km, final 18,49 km
        // na lista de ganhos — excesso de km também prova o
        // reajuste (23,00 → 33,03), igual ao de tempo.
        final kmEstimado = base.kmDestino > 0
            ? base.kmDestino
            : (cardConfirmado?.kmDestino ?? 0);
        final excedeuKm =
            kmEstimado > 0 && leitura.kmDestino > kmEstimado * 1.2;
        final referenciaDiv = valorCard > 0 ? valorCard : base.valor;
        final diffDiv = referenciaDiv > 0
            ? (valorFinalVisto - referenciaDiv).abs()
            : 0.0;
        final divergenciaPequena =
            referenciaDiv > 0 &&
            diffDiv <= 0.50 &&
            diffDiv <= referenciaDiv * 0.05;
        reajuste =
            !finalAplicado ||
            leitura.valorImplausivel ||
            (cardConfirmado?.valorImplausivel ?? false) ||
            leitura.extracaoAmbigua ||
            (!cardEraOcr &&
                !excedeuTempo &&
                !excedeuKm &&
                !divergenciaPequena &&
                referenciaDiv > 0 &&
                valorFinalVisto > referenciaDiv + 0.01);
        if (reajuste) {
          reajusteMotivo = !finalAplicado
              ? 'final-nao-aplicado'
              : leitura.extracaoAmbigua
              ? 'extracao-ambigua'
              : 'final-maior-sem-excesso';
        } else {
          reajusteMotivo = '';
        }
        if (reajuste && finalAplicado) {
          avisos.add(
            'reajuste a confirmar (${leitura.app}): final '
            '${_brl(valorFinalVisto)} diverge do anunciado '
            '${_brl(referenciaDiv)}',
          );
          emitirFalha(
            SiglaFalha.fch,
            leitura.app,
            leitura.lidoDaTela,
            'delta-em-quarentena',
            evento.quando,
            evento.textos.join('|'),
          );
        }
      } else if (base.valor > 0 ||
          (cardConfirmado != null && cardConfirmado.valor > 0)) {
        final inicio = base.inicioMs > 0
            ? base.inicioMs
            : (cardConfirmado?.quandoMs ??
                  evento.quando.millisecondsSinceEpoch);
        final realMin = leitura.tempoMin > 0
            ? leitura.tempoMin
            : ((evento.quando.millisecondsSinceEpoch - inicio) / 60000).round();
        // Reajuste nos dois sentidos: real muito maior OU
        // muito menor que o estimado muda o valor. v77: sem
        // excesso provado, a marca grudenta do aceite cai —
        // fechamento compatível confirma o valor do card sem
        // toque manual. Sem estimado, mantém o que havia.
        if (estimadoMin > 0) {
          reajuste =
              base.valorAmbiguo ||
              (cardConfirmado?.ambiguo ?? false) ||
              (cardConfirmado?.extracaoAmbigua ?? false) ||
              cardConfirmado?.tipoOferta == 'radar' ||
              !duracaoCompativelComCard(
                estimadoMin: estimadoMin + base.tempoIdaMin,
                realMin: realMin,
              );
          if (reajuste && reajusteMotivo.isEmpty) {
            reajusteMotivo = 'duracao-divergente';
          }
          if (!reajuste) reajusteMotivo = '';
        }
      }
    }
    // v79 (revisão de Imediato): retorno à espera muito antes
    // do embarque plausível, sem sinal de andamento, é a
    // corrida cancelada voltando ao menu — mesma decisão do
    // cronômetro do aceite novo. Antes fechava como concluída
    // e confirmava o valor integral no bruto. Sem tempo de
    // ida, o relógio não condena (provisório de sempre).
    final canceladaPorEspera =
        leitura.fraca &&
        leitura.fase == FaseCorrida.encerrada &&
        alvoExistia &&
        (base.rascunho || base.emAndamento) &&
        decidirFechamentoPorAceiteNovo(
              anterior: base,
              aceiteNovoMs: evento.quando.millisecondsSinceEpoch,
              aceiteForte: true,
            ) ==
            DecisaoAceiteNovo.canceladaAntesEmbarque;
    // Bruto confirmado é imutável pelo leitor: tela revisitada
    // ou reprocessada não muda valor/status nem devolve a
    // corrida pra confirmação (feedback 14: última corrida
    // voltando pra confirmação repetidas vezes). Vale também
    // pra confirmada pelo fechamento compatível sem tela
    // final vista (valorFinalVisto == 0): total do dia ou
    // final maior revisitado não tira corrida certa do bruto
    // (F9). Antes de confirmar, final provado ainda corrige
    // o card (Harley 23,00 → 33,03 com excesso de km provado,
    // base ainda rascunho). Correção de confirmada é manual,
    // na aba Corridas — nunca releitura automática.
    // Motor V3 (feedback 14 + invariante de imutabilidade):
    // - Se valorFinalVisto > 0 ja foi aplicado (ou confirmada
    //   com fechamento final real), eh 100% IMUTAVEL — nem
    //   final menor nem maior reabre para reajuste nem altera
    //   valor/valorFinalVisto (fecha o buraco do feedback 14).
    // - Se ainda esta so com estimativa de card (valorFinalVisto == 0),
    //   a PRIMEIRA tela final pode aplicar excecao provada
    //   (Harley 23->33,03 com excesso de km/tempo), divergencia
    //   pequena (13,26->13,39) ou marcar reajuste em divergencia
    //   grande/final menor — preservando feedback5 e v64.
    final excessoProvadoFinal =
        (base.kmDestino > 0 && leitura.kmDestino > base.kmDestino * 1.2) ||
        (base.tempoEstimadoMin > 0 &&
            leitura.tempoMin > base.tempoEstimadoMin * 1.2);
    final confirmadoImutavel =
        base.confirmado &&
        base.valor > 0 &&
        (base.valorFinalVisto > 0 ||
            (valorFinalVisto > base.valor * 3 && !excessoProvadoFinal));
    if (confirmadoImutavel) {
      valorAplicado = base.valor;
      finalAplicado = false;
      reajuste = false;
      reajusteMotivo = '';
    }
    // Motor V3 (feedback 17/18): encerrada com valor cheio e
    // km de viagem zero/ausente NUNCA fecha no bruto — fica em
    // Conferir (km-viagem-ausente) até completar.
    final kmFinalPrevisto = leitura.fase == FaseCorrida.encerrada &&
            leitura.kmDestino > 0
        ? leitura.kmDestino
        : (base.kmDestino > leitura.kmDestino
              ? base.kmDestino
              : leitura.kmDestino);
    final valorFinalEfetivo = valorAplicado > 0 ? valorAplicado : base.valor;
    final ehCancelamentoAtual =
        canceladaPorEspera || base.categoria.contains('cancelamento');
    if (!confirmadoImutavel &&
        leitura.fase == FaseCorrida.encerrada &&
        exigeConferirPorKmZero(
          valor: valorFinalEfetivo,
          kmDestino: kmFinalPrevisto,
          status: valorFinalEfetivo > 0 ? 'fechada' : 'pendente-valor',
          ehCancelamento: ehCancelamentoAtual,
        )) {
      reajuste = true;
      if (reajusteMotivo.isEmpty) {
        reajusteMotivo = 'km-viagem-ausente';
      }
    }
    // Motor V3 (feedback 17/18): duplicidade de mesmo valor +
    // app + janela com km divergente/ausente (R$ 16,21 real
    // de 3,39 km virando 3,5 km e 4,5 km) nasce em Conferir.
    if (!confirmadoImutavel &&
        !ehCancelamentoAtual &&
        leitura.fase == FaseCorrida.encerrada &&
        valorFinalEfetivo > 0 &&
        suspeitaDuplicidadeMesmoValor(
          candidata: base.copiarCom(
            valor: valorFinalEfetivo,
            kmDestino: kmFinalPrevisto,
            status: 'fechada',
          ),
          existentes: trabalho,
        )) {
      reajuste = true;
      if (reajusteMotivo.isEmpty) {
        reajusteMotivo = 'suspeita-duplicidade';
      }
    }
    // Motor V3 (reauditoria, parciais 1+3): invariantes
    // ligadas no fechamento, nao so testadas isoladas.
    // - Valor que nasce neste fechamento sem captureId
    //   PROVADO (card casado, registro ou carimbo nativo do
    //   evento; id gerado no Dart para rastreio nao prova
    //   identidade) nasce Conferir, fora do bruto.
    // - Missao/bonus contaminando linhas ou destino nunca
    //   confirma valor: Conferir com motivo fechado.
    // - Encerrada com identidade cunhada sem card
    //   (origemIdentidade do payload) e sem card casado
    //   nao confirma sozinha pelo valor da secao.
    final captureIdProvado =
        (cardConfirmado != null && !cardConfirmado.semDadosDeIdentidade)
        ? cardConfirmado.captureId
        : (base.captureId.isNotEmpty ? base.captureId : evento.captureId);
    if (!confirmadoImutavel &&
        !canceladaPorEspera &&
        !ehCancelamentoAtual &&
        leitura.fase == FaseCorrida.encerrada &&
        valorFinalEfetivo > 0) {
      final candidataFechamento = base.copiarCom(
        valor: valorFinalEfetivo,
        kmDestino: kmFinalPrevisto,
        status: 'fechada',
        captureId: captureIdProvado,
      );
      // Registro que ja nasceu com valor de card/aceite
      // (legado sem captureId) nao rebaixa por final provado
      // revisitado — Harley 23->33,03 e divergencia pequena
      // v64 confirmam. Sem-capture morde quando o valor
      // NASCE neste fechamento sem identidade provada.
      if (base.valor <= 0 &&
          exigeConferirSemCaptureId(candidataFechamento)) {
        reajuste = true;
        if (reajusteMotivo.isEmpty) {
          reajusteMotivo = 'sem-capture-id';
        }
      } else if (missaoContaminaRegistro(
        linhas: evento.textos,
        destinoTexto: leitura.bairroDestino.isNotEmpty
            ? leitura.bairroDestino
            : base.bairroDestino,
      )) {
        reajuste = true;
        if (reajusteMotivo.isEmpty) {
          reajusteMotivo = 'missao-contamina-registro';
        }
      } else if (leitura.origemIdentidade == 'encerrada-sem-card' &&
          cardConfirmado == null) {
        reajuste = true;
        if (reajusteMotivo.isEmpty) {
          reajusteMotivo = 'encerrada-sem-card';
        }
      }
    }
    double maior(double a, double b) => a > b ? a : b;
    final atualizada = base.copiarCom(
      // v61: promoção muda o dia pro dia da corrida real.
      data: base.agendada ? _isoData(evento.quando) : null,
      hora: base.agendada ? _hora(evento.quando) : null,
      valorDoCard:
          base.valorDoCard ||
          (cardConfirmado != null && cardConfirmado.valor > 0),
      // v44: marcado "lido da tela" pra conferir; valor final
      // visto na tela pós-corrida confirma e desmarca.
      valorLidoDaTela: confirmadoImutavel
          ? false
          : (finalAplicado ||
                (leitura.fase == FaseCorrida.encerrada &&
                    !reajuste &&
                    (valorAplicado > 0 || base.valor > 0)))
          ? false
          : (base.valorLidoDaTela ||
                (cardConfirmado != null &&
                    cardConfirmado.lidoDaTela &&
                    cardConfirmado.valor > 0)),
      tempoEstimadoMin: estimadoMin,
      tempoIdaMin: base.tempoIdaMin > 0
          ? base.tempoIdaMin
          : leitura.tempoIdaMin,
      reajusteAConfirmar: canceladaPorEspera ? false : reajuste,
      valorAmbiguo: confirmadoImutavel
          ? false
          : finalAplicado && !leitura.extracaoAmbigua
          ? false
          : (base.valorAmbiguo ||
                (cardConfirmado?.ambiguo ?? false) ||
                (cardConfirmado?.extracaoAmbigua ?? false) ||
                leitura.extracaoAmbigua ||
                cardConfirmado?.tipoOferta == 'radar'),
      valor: valorAplicado > 0 ? valorAplicado : base.valor,
      status: confirmadoImutavel
          ? 'fechada'
          : canceladaPorEspera
          ? 'cancelada'
          : leitura.fase == FaseCorrida.encerrada
          ? ((valorAplicado > 0 || base.valor > 0)
                ? 'fechada'
                : 'pendente-valor')
          : base.agendada
          ? 'rascunho'
          : (base.valorPendente && leitura.valor > 0
                ? 'fechada'
                : (base.rascunho ? 'rascunho' : base.status)),
      categoria: leitura.categoria.isNotEmpty
          ? leitura.categoria
          : base.categoria,
      kmIda: leitura.fase == FaseCorrida.aceita && leitura.kmIda > 0
          ? leitura.kmIda
          : (base.kmIda > 0 ? base.kmIda : leitura.kmIda),
      // Em andamento a tela mostra km restante: nunca encolhe o total.
      // v64: encerrada com km plausivel corrige base
      // contaminada pra baixo; andamento nunca encolhe.
      kmDestino: confirmadoImutavel
          ? base.kmDestino
          : leitura.fase == FaseCorrida.encerrada && leitura.kmDestino > 0
          ? leitura.kmDestino
          : maior(base.kmDestino, leitura.kmDestino),
      tempoMin: confirmadoImutavel
          ? base.tempoMin
          : leitura.fase == FaseCorrida.encerrada && leitura.tempoMin > 0
          ? leitura.tempoMin
          : (base.tempoMin > leitura.tempoMin
                ? base.tempoMin
                : leitura.tempoMin),
      paradas: base.paradas > leitura.paradas ? base.paradas : leitura.paradas,
      bairroEmbarque: leitura.bairroEmbarque.isNotEmpty
          ? leitura.bairroEmbarque
          : base.bairroEmbarque,
      cidadeEmbarque: leitura.cidadeEmbarque.isNotEmpty
          ? leitura.cidadeEmbarque
          : base.cidadeEmbarque,
      ufEmbarque: leitura.ufEmbarque.isNotEmpty
          ? leitura.ufEmbarque
          : base.ufEmbarque,
      bairroDestino: leitura.bairroDestino.isNotEmpty
          ? leitura.bairroDestino
          : base.bairroDestino,
      cidadeDestino: leitura.cidadeDestino.isNotEmpty
          ? leitura.cidadeDestino
          : base.cidadeDestino,
      ufDestino: leitura.ufDestino.isNotEmpty
          ? leitura.ufDestino
          : base.ufDestino,
      // Bairros de parada acumulam na ordem vista, sem repetir
      // e com teto — tela repetida não duplica a parada.
      bairrosParadas: [
        ...base.bairrosParadas,
        for (final b in leitura.bairrosParadas)
          if (!base.bairrosParadas.contains(b)) b,
      ].take(10).toList(),
      // v19 relógio: início é o primeiro aceite visto (nunca anda
      // pra frente); fim é o primeiro encerramento detectado
      // (reabrir a tela final não estica a duração); atualizada é
      // a última tela da corrida vista.
      inicioMs: base.agendada
          ? evento.quando.millisecondsSinceEpoch
          : (base.inicioMs > 0
                ? base.inicioMs
                : evento.quando.millisecondsSinceEpoch),
      fimMs: leitura.fase == FaseCorrida.encerrada && base.fimMs == 0
          ? evento.quando.millisecondsSinceEpoch
          : base.fimMs,
      atualizadaMs: evento.quando.millisecondsSinceEpoch > base.atualizadaMs
          ? evento.quando.millisecondsSinceEpoch
          : base.atualizadaMs,
      // Ligacao explicita retrato<->registro: herda do card
      // casado; sem card, o id do evento de nascimento.
      // Vínculo captura-ciclo: card identificado confirmado
      // doa cycleId/captureId ao registro (mesmo se o
      // rascunho nasceu do aceite sem card); placeholder sem
      // identidade nunca doa — registro ganha ciclo próprio.
      cycleId: (cardConfirmado != null && !cardConfirmado.semDadosDeIdentidade)
          ? cardConfirmado.cycleIdEfetivo
          : (base.cycleId.isNotEmpty ? base.cycleId : novoCycleId(leitura.app)),
      captureId:
          (cardConfirmado != null && !cardConfirmado.semDadosDeIdentidade)
          ? cardConfirmado.captureId
          : (base.captureId.isNotEmpty ? base.captureId : leitura.captureId),
      valorAnunciadoCard: cardConfirmado != null && cardConfirmado.valor > 0
          ? cardConfirmado.valor
          : base.valorAnunciadoCard,
      valorFinalVisto: confirmadoImutavel
          ? base.valorFinalVisto
          : (valorFinalVisto > 0 ? valorFinalVisto : base.valorFinalVisto),
      reajusteMotivo: canceladaPorEspera ? '' : reajusteMotivo,
    );
    final idx = trabalho.indexWhere((c) => c.id == atualizada.id);
    if (idx >= 0) {
      trabalho[idx] = atualizada;
    } else {
      trabalho.add(atualizada);
    }
    tocadas[atualizada.id] = atualizada;
    final cycleIdRegistro = atualizada.cycleId.isNotEmpty
        ? atualizada.cycleId
        : idEvento();
    flushCiclo(cycleIdRegistro);
    emitirCiclo(
      cycleIdRegistro,
      evento.quando,
      EtapaCiclo.persistida,
      ResultadoCiclo.ok,
      'registro-tocado',
    );
    if (leitura.fase == FaseCorrida.encerrada) {
      emitirCiclo(
        cycleIdRegistro,
        evento.quando,
        EtapaCiclo.confirmada,
        atualizada.reajusteAConfirmar
            ? ResultadoCiclo.pendente
            : atualizada.valor > 0
            ? ResultadoCiclo.ok
            : ResultadoCiclo.semValor,
        atualizada.reajusteAConfirmar
            ? 'reajuste-a-confirmar'
            : atualizada.valor > 0
            ? 'valor-confirmado'
            : 'valor-pendente',
      );
    }
    // v61: desfecho da encerrada-forte no log mascarado
    // (só app/valor/hora) — aplicada no registro existente,
    // criou registro, ou valor não veio. Sem isto, "valor
    // final não aplicado" não tinha rastro entre fila e parser.
    if (leitura.fase == FaseCorrida.encerrada && !leitura.fraca) {
      avisos.add(
        'encerrada-forte (${leitura.app}) ${_hora(evento.quando)}: '
        '${leitura.valor > 0 ? _brl(leitura.valor) : 'sem valor'} '
        '${alvoExistia ? 'aplicada no registro existente' : 'sem registro alvo — criou registro'}'
        ', status ${atualizada.status}'
        // v67: sem valor novo na tela, o valor do registro e
        // mantido, nao "final" (log dizia sem valor + final).
        '${leitura.valor > 0 && atualizada.valor > 0
            ? ', valor final ${_brl(atualizada.valor)}'
            : atualizada.valor > 0
            ? ', mantido ${_brl(atualizada.valor)}'
            : ', valor pendente'}',
      );
    }
    // v42: fechamento por espera também deixa rastro no log
    // mascarado (antes: parser dizia 0 e ninguém sabia se
    // fechou, se já estava fechada ou se o evento se perdeu).
    // v71 FCH: fechou sem valor (pendente-valor) — âncora
    // inequívoca não apareceu; registro igual, etiqueta nova.
    if (leitura.fase == FaseCorrida.encerrada &&
        atualizada.status == 'pendente-valor' &&
        alvoExistia) {
      emitirFalha(
        SiglaFalha.fch,
        leitura.app,
        leitura.lidoDaTela,
        'encerrada-sem-valor',
        evento.quando,
        evento.textos.join('|'),
      );
    }
    if (leitura.fraca && leitura.fase == FaseCorrida.encerrada) {
      final dur = atualizada.duracao;
      avisos.add(
        canceladaPorEspera
            ? 'espera antes do embarque: corrida cancelada '
                  '(${leitura.app}), fora do bruto — reversível '
                  'na aba Corridas'
            : 'espera fechou corrida (${leitura.app}): '
                  'fim ${_hora(evento.quando)}'
                  '${dur != null ? ', duração ${formatarDuracao(dur)}' : ''}'
                  '${atualizada.valor > 0 ? ', valor ${_brl(atualizada.valor)}${atualizada.reajusteAConfirmar ? ' provisório (reajuste a confirmar)' : ''}' : ', valor pendente'}',
      );
    }
  }
  return ResultadoProcessamento(
    tocadas: tocadas.values.toList(),
    cardsPendentes: filaOfertas.mapa,
    divergencias: divergencias,
    avisos: avisos,
    valoresDoCard: valoresDoCard,
    valoresLidosDaTela: valoresLidosDaTela,
    retratosOferta: filaOfertas.retratosContados,
    ofertasExpiradas: filaOfertas.expirados,
    eventosSemFarejo: eventosSemFarejo,
    falhas: falhas,
    tombstones: filaOfertas.tombstones,
  );
}

String _brl(double v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';
String _km(double v) => '${v.toStringAsFixed(1).replaceAll('.', ',')} km';

/// v65: pernas rotuladas — feedback 11:30, card 99 de
/// 4,3 km aparecia como 6,0 km no contador porque embarque
/// + viagem somavam sem rótulo. Total coerente, dono claro.
String rotuloKmPernas(double kmIda, double kmDestino) {
  String n(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
  if (kmIda > 0 && kmDestino > 0) {
    return 'embarque ${n(kmIda)} + viagem ${n(kmDestino)} '
        '= ${n(kmIda + kmDestino)} km';
  }
  if (kmDestino > 0) return 'viagem ${_km(kmDestino)}';
  if (kmIda > 0) return 'embarque ${_km(kmIda)}';
  return '';
}

/// v77 (Marcus 28/12 09:07): validação atualizada. O motor e
/// o leitor funcionam, mas a marca de conferir era grudenta:
/// nascia no aceite (OCR/km incompleto/radar) e o fechamento
/// sem tela final nunca desmarcava — valor já capturado ficava
/// fora do bruto exigindo toque manual (R\$ 23,10 presos no
/// print). Caso normal fecha sozinho: corrida encerrada com
/// valor do card e duração real compatível com o estimado do
/// card (sem excesso provado) confirma o valor do card.
/// Divergência real sem prova (final maior sem excesso, ou
/// duração muito fora do estimado) continua reajuste a
/// confirmar, fora do bruto, editável. Nunca inventa valor.
bool duracaoCompativelComCard({
  required int estimadoMin,
  required int realMin,
}) {
  if (estimadoMin <= 0 || realMin <= 0) return false;
  final excesso =
      (realMin >= estimadoMin * 1.4 && realMin - estimadoMin >= 10) ||
      (realMin <= estimadoMin * 0.6 && estimadoMin - realMin >= 10);
  return !excesso;
}

/// v77: destrava registro já fechado preso em conferir só pela
/// marca grudenta (fechada, valor capturado, duração real
/// compatível com o estimado do card). Sem estimado ou com
/// excesso, fica como está — divergência real não se apaga.
List<Corrida> destravarValidacaoCompativel(List<Corrida> todas) {
  final alteradas = <Corrida>[];
  for (final c in todas) {
    if (!c.automatica ||
        c.status != 'fechada' ||
        c.valor <= 0 ||
        c.kmDestino <= 0 ||
        exigeConferirSemCaptureId(c) ||
        motivoNuncaDestravaSozinho(c.reajusteMotivo) ||
        c.valorAmbiguo ||
        c.valorFinalVisto <= 0 ||
        (c.valorFinalVisto - c.valor).abs() >=
            MotorV3Regras.toleranciaValorCentavos ||
        (!c.reajusteAConfirmar && !c.valorLidoDaTela)) {
      continue;
    }
    final realMin = c.duracao?.inMinutes ?? 0;
    if (duracaoCompativelComCard(
      estimadoMin: c.tempoTotalEstimadoMin,
      realMin: realMin,
    )) {
      alteradas.add(
        c.copiarCom(reajusteAConfirmar: false, valorLidoDaTela: false),
      );
    }
  }
  return alteradas;
}

/// v39: rascunho automático sem sinal há mais de 60 min fecha
/// sozinho como "fim não detectado / valor pendente" editável
/// (fim = último sinal visto), em vez de ficar "em andamento"
/// por horas e bloquear as próximas. Devolve só as alteradas.
List<Corrida> expirarRascunhosPresos(List<Corrida> todas, DateTime agora) =>
    expirarRascunhosPresosDetalhado(todas, agora).$1;

/// v71 FCH: mesma expiração, devolvendo também os ids que
/// fecharam pelo cronômetro para etiquetar sem mudar a regra.
(List<Corrida>, Set<String>) expirarRascunhosPresosDetalhado(
  List<Corrida> todas,
  DateTime agora,
) {
  final alteradas = <Corrida>[];
  final fechadasPeloCronometro = <String>{};
  for (final c in todas) {
    // v61: agendada vencida sem embarque (>3 h do horário)
    // expira marcada pra conferir, sem valor — nunca vira
    // ganho só por chegar a hora.
    if (c.automatica &&
        c.agendada &&
        c.inicioMs > 0 &&
        agora.millisecondsSinceEpoch - c.inicioMs >
            const Duration(hours: 3).inMilliseconds) {
      alteradas.add(c.copiarCom(status: 'agendada-vencida'));
      continue;
    }
    if (!c.automatica || !c.rascunho) continue;
    final ultimoSinal = c.atualizadaMs > 0
        ? c.atualizadaMs
        : (c.inicioMs > 0
              ? c.inicioMs
              : (quandoCorrida(c)?.millisecondsSinceEpoch ?? 0));
    if (ultimoSinal == 0) continue;
    // v60 cronômetro (Marcus 26/12 07:18): ele desloga da
    // Uber no fim pra proteger a taxa de aceitação — sem
    // oferta encadeada e sem tela final, o registro fecha
    // pelo fim previsto do card (ida + viagem) + 15 min de
    // silêncio, marcado pra confirmar, sem exigir andamento.
    // Silêncio curto ou corrida ainda dentro do previsto não
    // fecha: andamento real continua mandando.
    final fimPrevistoMs = c.inicioMs > 0 && c.tempoTotalEstimadoMin > 0
        ? c.inicioMs + c.tempoTotalEstimadoMin * 60000
        : 0;
    // v68 (feedback 16:39, campanha 99): corrida 16:19 nasceu
    // com valor do card, andamento-fraco ate 16:33, retorno
    // sem-fase 16:33/16:35 e as 16:39 ainda era rascunho —
    // 15 min de silencio era longo demais com fim previsto
    // (ida+viagem) ja passado e andamento-fraco a cada ~1 min
    // enquanto a corrida vive. 5 min sem sinal apos o previsto
    // fecha marcado conferir (valor do card provisorio, fora
    // do bruto ate tela final/confirmacao manual).
    final fechouPeloCronometro =
        fimPrevistoMs > 0 &&
        agora.millisecondsSinceEpoch > fimPrevistoMs &&
        agora.millisecondsSinceEpoch - ultimoSinal >
            const Duration(minutes: 5).inMilliseconds;
    if (!fechouPeloCronometro &&
        agora.millisecondsSinceEpoch - ultimoSinal <=
            const Duration(minutes: 60).inMilliseconds) {
      continue;
    }
    final realMin = c.inicioMs > 0
        ? ((ultimoSinal - c.inicioMs) / 60000).round()
        : 0;
    if (fechouPeloCronometro) fechadasPeloCronometro.add(c.id);
    alteradas.add(
      c.copiarCom(
        status: c.valor > 0 ? 'fechada' : 'pendente-valor',
        fimMs: c.fimMs > 0 ? c.fimMs : ultimoSinal,
        // v77: fechar pelo cronômetro sem tela final, com
        // duração compatível com o card, confirma o valor do
        // card (antes marcava conferir sempre — atrito do
        // print de 28/12). Só excesso provado mantém
        // reajuste; sem estimado, mantém a marca que havia.
        reajusteAConfirmar: c.valorAmbiguo ||
                exigeConferirSemCaptureId(
                  c.copiarCom(status: 'fechada'),
                ) ||
                motivoNuncaDestravaSozinho(c.reajusteMotivo) ||
                c.kmDestino <= 0 ||
                c.valorFinalVisto <= 0 ||
                (c.valorFinalVisto - c.valor).abs() >=
                    MotorV3Regras.toleranciaValorCentavos
            ? true
            : c.tempoTotalEstimadoMin > 0 && c.valor > 0
            ? !duracaoCompativelComCard(
                estimadoMin: c.tempoTotalEstimadoMin,
                realMin: realMin,
              )
            : c.reajusteAConfirmar,
        valorLidoDaTela:
            c.valor > 0 &&
                c.captureId.isNotEmpty &&
                !motivoNuncaDestravaSozinho(c.reajusteMotivo) &&
                c.kmDestino > 0 &&
                c.valorFinalVisto > 0 &&
                (c.valorFinalVisto - c.valor).abs() <
                    MotorV3Regras.toleranciaValorCentavos &&
                duracaoCompativelComCard(
                  estimadoMin: c.tempoTotalEstimadoMin,
                  realMin: realMin,
                )
            ? false
            : c.valorLidoDaTela,
      ),
    );
  }
  return (alteradas, fechadasPeloCronometro);
}

/// v69: pendentes fora do bruto, contados sem duplicar.
/// Rua 26/12 19:43: 6 aguardando valor/fim + 8 reajuste a
/// confirmar = 14 fora do bruto, dia do app R$ 41,72 contra
/// R$ 336,44/179,7 km na rua. Causas: (1) serviço morto sem
/// aviso — corrida nem nasceu; (2) rascunho/pendente sem valor
/// capturado; (3) reajuste/OCR provisório fora do bruto por
/// desenho até confirmar. A mesma corrida pode ser rascunho E
/// reajuste: conta uma vez só, na gaveta certa.
({int semValor, int conferirComValor, int total, double totalConfirmavel})
contarPendentes(List<Corrida> corridas) {
  var semValor = 0;
  var conferirComValor = 0;
  var totalConfirmavel = 0.0;
  for (final c in corridas) {
    if (c.agendada || c.agendadaVencida || c.cancelada) continue;
    final pendente =
        c.rascunho ||
        c.valorPendente ||
        c.reajusteAConfirmar ||
        c.valorLidoDaTela;
    if (!pendente) continue;
    if (c.valor > 0) {
      conferirComValor++;
      totalConfirmavel += c.valor;
    } else {
      semValor++;
    }
  }
  return (
    semValor: semValor,
    conferirComValor: conferirComValor,
    total: semValor + conferirComValor,
    totalConfirmavel: totalConfirmavel,
  );
}

/// Texto dos pendentes do dia (home): número único, gavetas
/// separadas, caminho de um toque pra aba Corridas.
String textoPendentesHoje(List<Corrida> corridasHoje) {
  final p = contarPendentes(corridasHoje);
  if (p.total == 0) return '';
  final partes = <String>[
    if (p.semValor > 0)
      p.semValor == 1
          ? '1 aguardando valor/fim'
          : '${p.semValor} aguardando valor/fim',
    if (p.conferirComValor > 0)
      p.conferirComValor == 1
          ? '1 com valor a confirmar (${_brl(p.totalConfirmavel)})'
          : '${p.conferirComValor} com valor a confirmar '
                '(${_brl(p.totalConfirmavel)})',
  ];
  return '${partes.join(' • ')} — fora do bruto confirmado. '
      'Confirme na aba Corridas (dá pra confirmar todas com '
      'valor de uma vez).';
}

/// v69: confirmação em massa na aba Corridas. Só entra quem
/// tem valor capturado e está conferir (reajuste/OCR/rascunho
/// com valor): confirmar como está, sem inventar valor.
/// Sem valor continua pendente, editável uma a uma.
/// Agendada/cancelada/vencida nunca entram.
List<Corrida> confirmaveisEmMassa(List<Corrida> corridas) => corridas
    .where(
      (c) =>
          c.valor > 0 &&
          !c.agendada &&
          !c.agendadaVencida &&
          !c.cancelada &&
          (c.reajusteAConfirmar ||
              c.valorLidoDaTela ||
              c.rascunho ||
              c.valorPendente),
    )
    .toList();

List<Corrida> confirmarCorridasEmMassa(List<Corrida> corridas) =>
    confirmaveisEmMassa(corridas)
        .map(
          (c) => c.copiarCom(
            status: 'fechada',
            reajusteAConfirmar: false,
            valorLidoDaTela: false,
            valorAmbiguo: false,
          ),
        )
        .toList();

/// Texto curto de uma corrida anotada (notificação e confirmação
/// no app). Só valor/km/R$/km e bairro/cidade/UF.
String textoCorridaAnotada(Corrida c) {
  final partes = <String>[
    c.origem.isEmpty ? 'Corrida' : c.origem,
    if (c.categoria.isNotEmpty) c.categoria,
  ];
  if (c.valor > 0) {
    partes.add(_brl(c.valor));
  } else {
    // v75: o valor nasce no card e confirma no aceite. Sem
    // valor, a ausência é do card — nunca promessa de valor
    // ao encerrar (texto da v21, anterior ao desenho card).
    partes.add('valor do card não capturado — conferir');
  }
  // v60: trecho até o embarque sozinho não é km da corrida.
  // v75 (reconciliação A×C): o aviso nasce no aceite, com a
  // corrida ainda rascunho — kmConfirmado exige fechada e
  // esconderia o km do card. O aviso exibe o km já coletado
  // do card (kmTotal com destino); confirmado é regra do
  // dinheiro, não do aviso.
  final kmCard = c.kmDestino > 0 && c.kmTotal.isFinite ? c.kmTotal : 0.0;
  if (kmCard > 0) {
    partes.add(_km(kmCard));
  } else if (c.kmIda > 0) {
    partes.add('trecho ${_km(c.kmIda)}');
  }
  if (kmCard > 0 && c.valor > 0) {
    partes.add('${_brl(c.valor / kmCard)}/km');
  }
  final destino = [
    c.bairroDestino,
    if (c.cidadeDestino.isNotEmpty)
      c.ufDestino.isEmpty
          ? c.cidadeDestino
          : '${c.cidadeDestino}/${c.ufDestino}',
  ].where((e) => e.isNotEmpty).join(', ');
  if (destino.isNotEmpty) partes.add('→ $destino');
  final dur = c.duracao;
  if (dur != null) partes.add(formatarDuracao(dur));
  if (c.reajusteAConfirmar) partes.add('reajuste a confirmar');
  if (c.valorLidoDaTela) partes.add('valor lido da tela — conferir');
  // v49: sem 'anotada' no fim — o título da notificação já
  // diz; texto curto pra não truncar no heads-up.
  if (c.agendada) partes.add('agendada — ganho só no embarque');
  if (c.rascunho) partes.add('em andamento');
  return partes.join(' • ');
}

/// Resumo da notificação persistente / indicador: última corrida
/// anotada + contagem e total automático do dia.
String resumoLeitor(List<Corrida> todas, DateTime agora) {
  // v60: rascunho sem valor (corrida presa/em andamento) conta
  // no dia como aguardando — antes sumia do resumo e o dia
  // parecia ter 1 corrida com 3 da 99 já feitas.
  final automaticas =
      todas
          .where(
            (c) =>
                c.automatica &&
                !c.agendada &&
                !c.agendadaVencida &&
                !c.cancelada &&
                (c.valor > 0 || c.valorPendente || c.rascunho),
          )
          .toList()
        ..sort((a, b) => '${a.data}${a.hora}'.compareTo('${b.data}${b.hora}'));
  if (automaticas.isEmpty) {
    return 'Esperando a próxima corrida aceita na Uber/99.';
  }
  final hoje = _isoData(agora);
  final doDia = automaticas.where((c) => c.data == hoje).toList();
  final ultima = automaticas.last;
  final quandoUltima = ultima.data == hoje
      ? 'hoje ${ultima.hora}'
      : '${ultima.data.substring(8)}/${ultima.data.substring(5, 7)} '
            '${ultima.hora}';
  final conferirUltima =
      ultima.valor > 0 &&
      (ultima.valorLidoDaTela || ultima.reajusteAConfirmar || ultima.rascunho);
  final buffer = StringBuffer(
    'Última anotada: ${ultima.origem}'
    '${ultima.categoria.isEmpty ? '' : ' ${ultima.categoria}'} '
    '${ultima.valor > 0 ? _brl(ultima.valor) : 'valor a conferir'}'
    '${conferirUltima ? ' conferir' : ''}'
    '${ultima.kmTotal > 0 ? ' • ${_km(ultima.kmTotal)}' : ''} '
    '($quandoUltima).',
  );
  if (doDia.isNotEmpty) {
    // Provisório (reajuste/OCR) fica fora do total confirmado,
    // mas a corrida conta e o aguardando aparece.
    final total = doDia.fold(0.0, (s, c) => s + c.valorConfirmado);
    final aguardando = doDia.where((c) => c.valorConfirmado <= 0).length;
    buffer.write(
      ' Hoje: ${doDia.length} '
      '${doDia.length == 1 ? 'corrida' : 'corridas'} • ${_brl(total)}'
      '${aguardando > 0 ? ' • $aguardando aguardando valor' : ''}',
    );
    final horas = horasEmCorrida(todas, {hoje});
    if (horas.comDuracao > 0) {
      buffer.write(' • ${formatarDuracao(horas.total)} em corrida');
    }
    buffer.write('.');
  }
  return buffer.toString();
}

/// Linha da última corrida (v50, pedido do Marcus 25/12):
/// origem, quando, valor e km numa linha só de até 48
/// caracteres (limite da persistente pra não truncar).
/// Valor pendente/não capturado vira "valor a conferir",
/// nunca inventado; valor lido da tela, reajuste a confirmar
/// ou corrida em andamento ganham a marca "conferir".
/// Pra caber, a hora cai primeiro em dia anterior; em
/// valores/km grandes a marca encurta e o prefixo cai.
String linhaUltimaCorrida(Corrida ultima, DateTime agora) {
  final hoje = _isoData(agora);
  final dataCurta =
      '${ultima.data.substring(8)}/${ultima.data.substring(5, 7)}';
  final conferir =
      ultima.valor > 0 &&
      (ultima.valorLidoDaTela || ultima.reajusteAConfirmar || ultima.rascunho);
  String montar(String quando, {bool prefixo = true, bool marca = true}) {
    final valor = ultima.valor > 0
        ? '${_brl(ultima.valor)}${conferir ? (marca ? ' conferir' : '*') : ''}'
        : 'valor a conferir';
    return '${prefixo ? 'Última: ' : ''}'
        '${ultima.origem.isEmpty ? 'Corrida' : ultima.origem} $quando'
        ' • $valor'
        '${ultima.kmTotal > 0 ? ' • ${_km(ultima.kmTotal)}' : ''}';
  }

  var linha = montar(
    ultima.data == hoje ? ultima.hora : '$dataCurta ${ultima.hora}',
  );
  if (linha.length <= 48) return linha;
  if (ultima.data != hoje) {
    linha = montar(dataCurta);
    if (linha.length <= 48) return linha;
  }
  linha = montar(ultima.data == hoje ? ultima.hora : dataCurta, marca: false);
  if (linha.length <= 48) return linha;
  return montar(
    ultima.data == hoje ? ultima.hora : dataCurta,
    prefixo: false,
    marca: false,
  );
}

/// Resumo curto da persistente (v49/v50): uma linha que não
/// trunca — várias corridas hoje viram contagem + total
/// confirmado; uma só (ou nenhuma hoje) mostra a última
/// com valor e km.
String resumoLeitorCurto(List<Corrida> todas, DateTime agora) {
  final automaticas =
      todas
          .where(
            (c) =>
                c.automatica &&
                !c.agendada &&
                !c.agendadaVencida &&
                !c.cancelada &&
                (c.valor > 0 || c.valorPendente || c.rascunho),
          )
          .toList()
        ..sort((a, b) => '${a.data}${a.hora}'.compareTo('${b.data}${b.hora}'));
  if (automaticas.isEmpty) return 'Esperando a próxima corrida.';
  final hoje = _isoData(agora);
  final doDia = automaticas.where((c) => c.data == hoje).toList();
  if (doDia.length > 1) {
    final total = doDia.fold(0.0, (s, c) => s + c.valorConfirmado);
    final aguardando = doDia.where((c) => c.valorConfirmado <= 0).length;
    return 'Hoje: ${doDia.length} corridas • ${_brl(total)}'
        '${aguardando > 0 ? ' • $aguardando aguardando' : ''}';
  }
  return linhaUltimaCorrida(automaticas.last, agora);
}

/// "1h23" / "42min" para duração de corrida.
String formatarDuracao(Duration d) {
  final min = d.inMinutes;
  if (min < 60) return '${min}min';
  return '${min ~/ 60}h${(min % 60).toString().padLeft(2, '0')}';
}

/// Horas em corrida num conjunto de datas (dia ou ciclo 6+1):
/// soma só corridas automáticas com início E fim detectados.
/// [semFim] conta as que têm início mas o encerramento não foi
/// detectado — ficam fora da soma, sem inventar duração.
({Duration total, int comDuracao, int semFim}) horasEmCorrida(
  List<Corrida> todas,
  Set<String> datasIso,
) {
  var total = Duration.zero;
  var comDuracao = 0, semFim = 0;
  for (final c in todas) {
    if (!c.automatica || !datasIso.contains(c.data)) continue;
    final d = c.duracao;
    if (d != null) {
      total += d;
      comDuracao++;
    } else if (c.inicioMs > 0) {
      semFim++;
    }
  }
  return (total: total, comDuracao: comDuracao, semFim: semFim);
}

/// v75 — frescor do aviso Dart: o nativo já avisou na rua no
/// aceite; o Dart só re-alerta corrida fresca (processada logo
/// após o evento). Abrir o app horas depois não re-dispara
/// heads-up de corrida velha (auditoria 28/12, alto 1).
const janelaFrescorAviso = Duration(minutes: 2);

/// Instante de referência da corrida pro frescor: início
/// detectado; sem início, fim; sem nenhum, null (sem frescor
/// comprovável, não re-alerta).
DateTime? instanteCorridaAviso(Corrida c) {
  final ms = c.inicioMs > 0 ? c.inicioMs : c.fimMs;
  return ms > 0 ? DateTime.fromMillisecondsSinceEpoch(ms) : null;
}

bool corridaFrescaParaAviso(Corrida c, DateTime agora) {
  final instante = instanteCorridaAviso(c);
  if (instante == null) return false;
  final idade = agora.difference(instante);
  // Tolerância pequena pra relógio/evento levemente futuro.
  return idade >= const Duration(seconds: -30) && idade <= janelaFrescorAviso;
}

/// Decide se o aviso "corrida anotada" deve sair para esta corrida
/// processada agora, sem duplicar. v75: uma dona (nativo na rua),
/// Dart só atualiza o mesmo ID quando fresca; encerramento não
/// renotifica; correção 0→valor (inclusive rascunho, card
/// retroativo/OCR) atualiza o placeholder exibido.
bool deveAvisarAnotada({
  required Corrida? antes,
  required Corrida depois,
  // Decisão do motor Dart (item 12): sem aceite provado
  // (inicioMs>0) e identidade do ciclo, não avisa.
  bool exigirIdentidadeAceite = true,
  DateTime? agora,
  // false só pra lista "anotadas" do processamento (SnackBar ao
  // abrir o app): heads-up exige frescor, registro não some.
  bool exigirFrescor = true,
}) {
  // Agendamento não é corrida anotada; promoção avisa.
  if (depois.agendada || depois.cancelada || depois.agendadaVencida) {
    return false;
  }
  if (exigirIdentidadeAceite &&
      (depois.inicioMs <= 0 ||
          depois.cycleId.isEmpty ||
          depois.captureId.isEmpty ||
          depois.cycleId == depois.captureId)) {
    return false;
  }
  if (exigirFrescor &&
      !corridaFrescaParaAviso(depois, agora ?? DateTime.now())) {
    return false;
  }
  if (antes != null && antes.agendada && depois.rascunho) return true;
  // Corrida nova fresca: atualiza o aviso nativo com o registro
  // casado (valor do card), mesmo ID, sem re-alertar.
  if (antes == null) return true;
  // Correção 0→valor: placeholder "valor do card não capturado"
  // vira valor real, inclusive ainda em andamento (rascunho) —
  // antes a cláusula !rascunho calava justamente essa correção.
  if (antes.valor <= 0 && depois.valor > 0) return true;
  // Encerramento silencioso: fechar/mudar valor depois do fim
  // não renotifica (reajuste aparece no registro, não no aviso).
  return false;
}

/// Reauditoria 2 item 12: decisão do motor Dart. Notificação
/// só projeta snapshot aprovado COM identidade e aceiteMs>0;
/// nativo não decide sozinho — consome esta decisão.
enum DecisaoAvisoAnotada { avisar, suprimir, silenciosa }

DecisaoAvisoAnotada decidirAvisoAnotada({
  required String fase,
  required int quandoMs,
  // Aceite provado da captura (ms); 0 = sem aceite, nunca avisa.
  int aceiteMs = 0,
  int? snapshotCardQuandoMs,
  bool snapshotCategoriaCompativel = true,
  bool snapshotAprovadoComIdentidade = false,
  int? aceiteAnteriorMs,
  bool faseAnteriorEncerrada = false,
}) {
  if (fase == 'encerrada') return DecisaoAvisoAnotada.silenciosa;
  if (fase != 'aceita' && fase != 'embarque') {
    return DecisaoAvisoAnotada.silenciosa;
  }
  const janelaCardMs = 10 * 60 * 1000;
  const janelaAbertaMs = 4 * 60 * 60 * 1000;
  final cardCompativel =
      snapshotCardQuandoMs != null &&
      snapshotCategoriaCompativel &&
      quandoMs - snapshotCardQuandoMs <= janelaCardMs &&
      snapshotCardQuandoMs - quandoMs <= 5000;
  final aberta =
      !faseAnteriorEncerrada &&
      aceiteAnteriorMs != null &&
      quandoMs - aceiteAnteriorMs < janelaAbertaMs;
  final cardNovo =
      cardCompativel &&
      (aceiteAnteriorMs == null || snapshotCardQuandoMs > aceiteAnteriorMs);
  if (aceiteMs <= 0 || !snapshotAprovadoComIdentidade || !cardCompativel) {
    return DecisaoAvisoAnotada.silenciosa;
  }
  if (aberta && !cardNovo) return DecisaoAvisoAnotada.suprimir;
  return DecisaoAvisoAnotada.avisar;
}

/// v75 lote acumulado: várias corridas avisáveis numa drenagem
/// viram UM resumo (antes postava uma a uma no mesmo ID e só a
/// última ficava visível). Uma só mantém o texto dela.
String textoResumoAvisos(List<Corrida> avisaveis) {
  if (avisaveis.isEmpty) return '';
  if (avisaveis.length == 1) return textoCorridaAnotada(avisaveis.single);
  final total = avisaveis.fold(0.0, (soma, c) => soma + c.valor);
  final semValor = avisaveis.where((c) => c.valor <= 0).length;
  final partes = <String>[
    '${avisaveis.length} corridas anotadas',
    if (total > 0) _brl(total),
    if (semValor > 0)
      semValor == 1
          ? '1 sem valor do card — conferir'
          : '$semValor sem valor do card — conferir',
  ];
  return partes.join(' • ');
}

/// v65 reparo de histórico contaminado (feedback 11:30):
/// registros de versões anteriores com total do dia como
/// valor (R$ 25,61 em duas corridas) e km implausível
/// (103,5 km/9 min) seguiam no bruto. Na abertura, registro
/// automático implausível/divergente vira conferir
/// (reajusteAConfirmar) — fora de bruto/km, sem apagar,
/// editável na aba Corridas. Manual/importada nunca mexe;
/// quem já está conferir fica como está.
List<Corrida> repararHistoricoContaminado(List<Corrida> todas) {
  bool implausivel(Corrida c) {
    if (!c.automatica || c.agendada || c.cancelada || c.valor <= 0) {
      return false;
    }
    // 30/12: 20,3 km em 8 min (152 km/h) seguia confirmado
    // porque o tempo ESTIMADO do card, maior, mascarava o
    // tempo registrado no max(). Plausibilidade usa duração
    // real ou tempo registrado; estimativa não absolve.
    final tempo = (c.duracao?.inMinutes ?? 0) > 0
        ? c.duracao!.inMinutes
        : c.tempoMin;
    if (tempo > 0 && c.kmTotal > 0 && c.kmTotal / (tempo / 60) > 120) {
      return true;
    }
    if (c.valor < 2) return true; // taxa R$/min, nao corrida
    if (c.kmDestino > 0 &&
        (c.valor / c.kmDestino < 0.4 || c.valor / c.kmDestino > 25)) {
      return true;
    }
    return false;
  }

  final implausiveis = todas.where(implausivel).toList();
  final alteradas = <Corrida>[];
  bool temporal(String t) => const {
    'hoje',
    'amanha',
    'amanhã',
    'ontem',
    'agora',
    'mais tarde',
  }.contains(t.trim().toLowerCase());
  for (final c in todas) {
    if (!c.automatica || c.agendada || c.cancelada || c.valor <= 0) {
      continue;
    }
    // Auditoria 30/12: registro da v89 com bairro "Hoje
    // (mais tarde/SP)" não se limpa sozinho com o parser
    // novo. Limpa local temporal gravado, sem mexer valor.
    var atual = c;
    if (temporal(c.bairroDestino) || temporal(c.cidadeDestino)) {
      atual = atual.copiarCom(
        bairroDestino: '',
        cidadeDestino: '',
        ufDestino: '',
      );
    }
    if (temporal(c.bairroEmbarque) || temporal(c.cidadeEmbarque)) {
      atual = atual.copiarCom(
        bairroEmbarque: '',
        cidadeEmbarque: '',
        ufEmbarque: '',
      );
    }
    if (c.reajusteAConfirmar) {
      if (!identical(atual, c)) alteradas.add(atual);
      continue;
    }
    // Mesmo valor exato de um implausível do mesmo dia/app:
    // total do dia aplicado em mais de uma corrida (25,61 às
    // 08:07 e 09:44; 53,28 às 11:18 e 13:26). v66: mesmo
    // marcado valorDoCard — a contaminação vinha justamente
    // do "card" falso do cabeçalho, com a marca.
    final gemeoDoTotal = implausiveis.any(
      (o) =>
          o.id != c.id &&
          o.data == c.data &&
          o.origem == c.origem &&
          (o.valor - c.valor).abs() < 0.01,
    );
    if (implausivel(c) || gemeoDoTotal) {
      alteradas.add(atual.copiarCom(reajusteAConfirmar: true));
    } else if (!identical(atual, c)) {
      alteradas.add(atual);
    }
  }
  return alteradas;
}

/// v21 migração: registro lixo gravado por versões anteriores
/// (automático, valor zero, sem km e sem duração reais — ex. o
/// "Uber R$ 0,00 → Rocha Eterna, Meu Jesus" de 23/12 07:18).
/// Nunca apaga manual nem pendente de valor válido da v21
/// (que tem km/duração/categoria e status próprio).
bool ehRegistroLixo(Corrida c) =>
    c.automatica &&
    !c.agendada &&
    !c.cancelada &&
    c.valor <= 0 &&
    !c.valorPendente &&
    c.kmTotal <= 0 &&
    c.categoria.isEmpty &&
    (c.duracao == null || c.duracao == Duration.zero);
