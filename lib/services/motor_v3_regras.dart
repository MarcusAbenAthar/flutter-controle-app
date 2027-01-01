/// Motor V3 — fonte única de regras puras no lado Dart.
/// Espelho exato de `config/regras_leitor_v3.json` e
/// `android/.../RegrasV3.java`, verificado por teste de
/// paridade no CI (`test/motor_v3_paridade_test.dart`).
library;

class MotorV3Regras {
  static const String motor = 'V3';
  static const String versaoContrato = '3.0.0';
  static const String statusFiltroMissao =
      'provisorio_aguardando_foto_missao';

  /// Limites fechados do cofre de fotos (auditoria do Piloto).
  static const int maxFotosCofre = 4;
  static const List<String> slotsCofre = [
    'oferta_uber',
    'oferta_99',
    'encerrada_suspeita',
    'descarte_missao',
  ];
  static const int maxLadoFotoPx = 720;
  static const int jpegQualidadeFoto = 55;
  static const int maxBytesFoto = 60 * 1024;
  static const int maxBytesTotalCofre = 240 * 1024;
  static const int limitePacoteChars = 195000;

  static const double valorMin = 3.0;
  // Teto do card/OCR e teto da encerrada: constantes
  // nomeadas nos tres lados (Java/Dart/JSON), nenhum teto
  // solto divergente (Imediato 10).
  static const double valorMax = 600.0;
  static const double valorMaxCard = 600.0;
  static const double valorMaxEncerrada = 2000.0;
  static const int janelaDuplicidadeMs = 30 * 60 * 1000;
  static const double toleranciaKmIdentidade = 0.2;
  static const double toleranciaValorCentavos = 0.01;
  static const int falhasConsecutivasDeriva = 5;

  static const List<String> botoesAceitar = ['aceitar'];
  static const List<String> botoesSelecionar = ['selecionar', 'escolher'];
  static const List<String> missaoPalavrasChave = [
    'missao',
    'parabens',
    'bonus',
    'ganho garantido',
    'ganhos garantidos',
    'proxima fase',
    'taxa de finalizacao',
  ];
  static const List<String> sufixosParcelaExcluidos = [
    '/km',
    'por km',
    '/min',
    'por min',
    '/hora',
    'por hora',
    'por espera',
    'de espera',
    'espera',
    'de parada',
    'por parada',
    'inclusa',
    'incluso',
  ];
  static const List<String> categoriasUber = [
    'comfort',
    'uberx',
    'uber x',
    'black',
    'entrega',
  ];
  static const List<String> categorias99 = [
    '99plus',
    '99 plus',
    '99pop',
    '99 pop',
    'tipo de corrida pop',
    'tipo de corrida plus',
    'entrega',
  ];
  static const List<String> frasesCancelada = [
    'corrida cancelada',
    'viagem cancelada',
    'solicitacao cancelada',
    'reserva cancelada',
    'agendamento cancelado',
    'corrida agendada cancelada',
    'voce cancelou',
    'cancelamento confirmado',
    'passageiro cancelou',
    'cancelada pelo passageiro',
  ];
  static const List<String> frasesEncerrada = [
    'corrida concluida',
    'viagem concluida',
    'corrida finalizada',
    'viagem finalizada',
    'corrida encerrada',
    'viagem encerrada',
    'voce ganhou',
    'valor recebido',
    'pagamento recebido',
    'resumo da corrida',
    'resumo da viagem',
    'ganhos da viagem',
    'ganhos da corrida',
    'total da viagem',
    'tarifa da viagem',
    'obrigado por dirigir',
    'avalie o passageiro',
    'como foi a viagem',
    'corrida completa',
    'viagem completa',
    'ultima viagem',
    'ultima corrida',
    'atualizando ganhos',
    'detalhes da corrida',
    'detalhes da viagem',
    'seus ganhos',
  ];
  static const List<String> frasesAceita = [
    'corrida aceita',
    'viagem aceita',
    'a caminho do passageiro',
    'ir ate o passageiro',
    'buscar o passageiro',
    'buscar passageiro',
    'iniciar corrida',
    'iniciar viagem',
    'aguardando passageiro',
    'passageiro aguardando',
    'confirmar embarque',
    'aguardando usuario',
    'aguardando o passageiro',
    'a caminho do local de embarque',
    'chegou ao local',
    'embarcando passageiro',
    'chegue antes de',
    'reserva aceita',
    'agendamento confirmado',
    'reserva confirmada',
    'solicitacoes pausadas',
    'interromper novas solicitacoes',
  ];
  static const List<String> frasesAndamento = [
    'a caminho do destino',
    'encerrar corrida',
    'finalizar corrida',
    'finalizar viagem',
    'encerrar viagem',
    'confirmar chegada',
    'chegando ao destino',
    'destino final',
    'passageiro a bordo',
    'viagem em andamento',
    'corrida em andamento',
    'em corrida',
  ];

  static const List<String> telaIgnoradaSemBotao = [
    'pico de ganhos',
    'preco dinamico',
  ];

  static const List<String> prefixosParcelaExcluidos = [
    'dinamica incl',
    'taxa de parada',
    'base dinamica',
    'tarifa base',
    'deslocamento',
    'dinamico',
    'dinamica',
    'pedagio',
    'parada',
    'espera',
    'base',
    'taxa',
  ];

  static const List<String> linhasExcluidasValor = [
    'desconto',
    'pedagio',
    'promocao',
    'saldo',
    'meta',
    'dinheiro recebido',
    'pago pelo passageiro',
    'pago por esta corrida',
    'descontos passageiro',
    'metodo de pagamento',
    'taxa99',
    'tarifa base',
    'dinamica incl',
    'semanal',
    'semana',
    'bonus',
    'indicacao',
    'tendencia',
    'adicional de',
    'ganhe',
    'conclua',
    'a mais',
    'pico de ganhos',
    'garantid',
    'campanha',
    'banner',
    'missao',
    'parabens',
    'ganhos do dia',
    'total do dia',
    'ganhos de hoje',
    'total de hoje',
    'ganhos hoje',
    'ganho do dia',
    'recebido hoje',
  ];

  static const List<String> linhasExcluidasSomenteCardOferta = [
    'ultima viagem',
    'ultima corrida',
    'seus ganhos',
    'atualizando ganhos',
    'viagens concluidas',
    'voce ganhou',
  ];

  static final RegExp reXdeYViagens = RegExp(
    r'\b\d{1,2}\s*/\s*\d{1,2}\s*viagens?\b',
    caseSensitive: false,
  );

  static final RegExp reMinKm = RegExp(
    r'(\d+\s*min\b.*\d+(?:[.,]\d+)?\s*km\b|\d+(?:[.,]\d+)?\s*km\b.*\d+\s*min\b)',
    caseSensitive: false,
  );

  static final RegExp reValor = RegExp(
    r'(?<![a-z])r\s*(?:\$|§|s|5)\s*(\d{1,3}(?:\.\d{3})+(?:,\d{2})?|\d+,\d{2}|\d+\.\d{2}|\d+)',
    caseSensitive: false,
  );

  static final RegExp reSufixoParcela = RegExp(
    r'^(?:/\s*(?:km|min|hora)\b|(?:por|de)\s+(?:km|min|hora|espera|parada)\b|espera\b|inclus[ao]\b|dinamic[ao]\b)',
    caseSensitive: false,
  );

  static String norm(String s) {
    return s
        .toLowerCase()
        .replaceAll(RegExp(r'[áàâãä]'), 'a')
        .replaceAll(RegExp(r'[éèêë]'), 'e')
        .replaceAll(RegExp(r'[íìîï]'), 'i')
        .replaceAll(RegExp(r'[óòôõö]'), 'o')
        .replaceAll(RegExp(r'[úùûü]'), 'u')
        .replaceAll('ç', 'c')
        .trim();
  }

  static bool ehBotaoAceitar(String linhaNorm) {
    if (linhaNorm == 'aceitar') return true;
    if (linhaNorm.startsWith('aceitar ') &&
        !linhaNorm.startsWith('aceitar dinheiro')) {
      return true;
    }
    return RegExp(r'^aceitar\s*[•|\-]\s*r\$.*').hasMatch(linhaNorm);
  }

  static bool ehBotaoSelecionar(String linhaNorm) =>
      linhaNorm == 'selecionar' ||
      linhaNorm == 'escolher' ||
      linhaNorm.startsWith('escolher ');

  /// Filtro de missão/bônus/campanha por conjunção
  /// (PROVISÓRIO — aguardando foto/árvore real da tela de
  /// missão como fixture de regressão).
  /// Nunca bloqueia card real de oferta (Aceitar/Selecionar/
  /// Escolher + tempo/km).
  static bool ehTelaMissaoOuPromocao(List<String> linhas) {
    if (linhas.isEmpty) return false;
    var temBotaoOferta = false;
    var temMinKm = false;
    var temMissao = false;
    var temParabens = false;
    var temBonus = false;
    var temVoceGanhou = false;
    var temGanhou = false;
    var temValor = false;
    var temXdeYViagens = false;
    var temGarantido = false;
    var temProximaFase = false;
    var temTaxaFinalizacao = false;

    for (final l in linhas) {
      final n = norm(l);
      if (n.isEmpty) continue;
      if (ehBotaoAceitar(n) || ehBotaoSelecionar(n)) {
        temBotaoOferta = true;
      }
      if (reMinKm.hasMatch(l)) temMinKm = true;
      if (n.contains('missao')) temMissao = true;
      if (n.contains('parabens')) temParabens = true;
      if (n.contains('bonus')) temBonus = true;
      if (n.contains('voce ganhou')) {
        temVoceGanhou = true;
        temGanhou = true;
      } else if (n.contains('ganhou')) {
        temGanhou = true;
      }
      if (n.contains(r'r$') || reValor.hasMatch(l)) {
        temValor = true;
      }
      if (reXdeYViagens.hasMatch(n)) temXdeYViagens = true;
      if (n.contains('ganho garantido') ||
          n.contains('ganhos garantidos')) {
        temGarantido = true;
      }
      if (n.contains('proxima fase')) temProximaFase = true;
      if (n.contains('taxa de finalizacao')) {
        temTaxaFinalizacao = true;
      }
    }

    if (temBotaoOferta && temMinKm) return false;
    if (temGarantido && (temProximaFase || temTaxaFinalizacao)) {
      return true;
    }
    if (temMissao &&
        (temValor || temGanhou || temParabens || temXdeYViagens || temBonus)) {
      return true;
    }
    if (temParabens &&
        (temVoceGanhou || temBonus || temXdeYViagens || temValor)) {
      return true;
    }
    return temXdeYViagens &&
        (temVoceGanhou || temGanhou || temBonus || temValor);
  }

  static bool ehSufixoTaxaOuParcela(String depois) {
    final d = norm(depois);
    if (d.isEmpty) return false;
    final compacto = d.replaceAll(RegExp(r'\s+'), '');
    if (compacto.startsWith('/km') ||
        compacto.startsWith('porkm') ||
        compacto.startsWith('/min') ||
        compacto.startsWith('pormin') ||
        compacto.startsWith('/hora') ||
        compacto.startsWith('porhora') ||
        compacto.startsWith('porespera') ||
        compacto.startsWith('deespera') ||
        compacto.startsWith('porparada') ||
        compacto.startsWith('deparada')) {
      return true;
    }
    for (final s in sufixosParcelaExcluidos) {
      if (d.startsWith(s)) return true;
    }
    return reSufixoParcela.hasMatch(d);
  }

  static bool ehPrefixoParcela(String antes) {
    var a = norm(antes).replaceAll(RegExp(r'[:\-–—•·]+$'), '').trim();
    if (a.isEmpty) return false;
    final sep = [
      a.lastIndexOf('•'),
      a.lastIndexOf('·'),
      a.lastIndexOf('|'),
    ].reduce((x, y) => x > y ? x : y);
    if (sep >= 0 && sep + 1 < a.length) {
      a = a.substring(sep + 1).trim();
    }
    for (final p in prefixosParcelaExcluidos) {
      if (a == p ||
          a.endsWith(' $p') ||
          a.endsWith('de $p') ||
          a.endsWith('por $p')) {
        return true;
      }
    }
    return false;
  }

  static bool tokenValorExcluido(
    String linhaOriginal,
    int matchStart,
    int matchEnd,
  ) {
    if (matchStart > 0 && linhaOriginal[matchStart - 1] == '+') {
      return true;
    }
    final antes = linhaOriginal.substring(0, matchStart);
    final depois = linhaOriginal.substring(matchEnd);
    return ehPrefixoParcela(antes) || ehSufixoTaxaOuParcela(depois);
  }

  static bool linhaValorExcluida(String linhaNorm) {
    final n = norm(linhaNorm);
    if (n.isEmpty) return true;
    for (final t in linhasExcluidasValor) {
      if (n.contains(t)) return true;
    }
    return false;
  }

  /// Exclusao extra somente para card de oferta (nao
  /// encerrada): "voce ganhou"/ultima viagem nunca sao
  /// valor de card. Ligada no parser (candidatos de card).
  static bool linhaExcluidaCardOferta(String linhaNorm) {
    if (linhaValorExcluida(linhaNorm)) return true;
    final n = norm(linhaNorm);
    for (final t in linhasExcluidasSomenteCardOferta) {
      if (n.contains(t)) return true;
    }
    return false;
  }

  static bool _linhasContem(List<String> linhas, List<String> frases) {
    for (final l in linhas) {
      final n = norm(l);
      for (final f in frases) {
        if (n.contains(f)) return true;
      }
    }
    return false;
  }

  static bool ehTelaCancelada(List<String> linhas) =>
      _linhasContem(linhas, frasesCancelada);
  static bool ehTelaEncerrada(List<String> linhas) =>
      _linhasContem(linhas, frasesEncerrada);
  static bool ehTelaAceita(List<String> linhas) =>
      _linhasContem(linhas, frasesAceita);
  static bool ehTelaAndamento(List<String> linhas) =>
      _linhasContem(linhas, frasesAndamento);

  /// Destino contaminado por texto de missão/bônus nunca é
  /// persistido (ids 16/17/18).
  static bool ehTextoDestinoContaminado(String texto) {
    final n = norm(texto);
    if (n.isEmpty) return false;
    if (n.contains('parabens') ||
        n.contains('voce ganhou') ||
        n.contains('missao') ||
        n.contains('bonus') ||
        n.contains('ganhos garantidos') ||
        n.contains('ganho garantido') ||
        n.contains(r'r$') ||
        reXdeYViagens.hasMatch(n)) {
      return true;
    }
    return false;
  }
}
