/// Interpretação de comandos falados em pt-BR para o modo Dirigindo.
///
/// Aceita o que o reconhecedor de voz do Android costuma devolver:
/// dígitos ("mais 43 e 18", "lança 52,15 no Uber") e números por
/// extenso ("cinquenta e dois reais e quinze centavos").
enum TipoComandoVoz {
  lancarCorrida,
  lancarDespesa,
  fecharDia,
  resumoHoje,
  consultaPeriodo,
  consultaMeta,
  desfazer,
  corrigirUltimo,
  copiloto,
  confirmar,
  cancelar,
  desconhecido,
}

/// Período de uma consulta de histórico por voz (v18).
enum PeriodoConsulta {
  hoje,
  ontem,
  anteontem,
  diaSemana,
  cicloAtual,
  cicloAnterior,
  mesAtual,
  mesAnterior,
}

/// O que a consulta quer saber do período (v18).
enum MetricaConsulta {
  geral,
  liquido,
  bruto,
  km,
  rsKm,
  gastos,
  combustivel,
  alimentacao,
  outras,
  corridas,
  mediaDia,
  comparativo,
  projecao,
  pagamento,
}

class ComandoVoz {
  final TipoComandoVoz tipo;
  final double? valor; // para lancarCorrida
  final double? kmFinal; // para fecharDia
  final String origem; // 'Uber', '99', 'Particular' ou ''
  final String textoOriginal;

  /// Período consultado (resumoHoje/consultaPeriodo).
  final PeriodoConsulta periodo;

  /// Categoria da despesa: 'combustivel', 'alimentacao' ou 'outros'.
  final String categoria;

  /// Métrica da consulta (consultaPeriodo/resumoHoje).
  final MetricaConsulta metrica;

  /// Dia da semana citado (DateTime.monday..sunday), 0 se nenhum.
  final int diaSemana;

  const ComandoVoz(this.tipo,
      {this.valor,
      this.kmFinal,
      this.origem = '',
      this.textoOriginal = '',
      this.periodo = PeriodoConsulta.hoje,
      this.categoria = '',
      this.metrica = MetricaConsulta.geral,
      this.diaSemana = 0});
}

const _unidades = <String, int>{
  'zero': 0, 'um': 1, 'uma': 1, 'dois': 2, 'duas': 2, 'tres': 3,
  'quatro': 4, 'cinco': 5, 'seis': 6, 'sete': 7, 'oito': 8, 'nove': 9,
  'dez': 10, 'onze': 11, 'doze': 12, 'treze': 13, 'quatorze': 14,
  'catorze': 14, 'quinze': 15, 'dezesseis': 16, 'dezessete': 17,
  'dezoito': 18, 'dezenove': 19,
};
const _dezenas = <String, int>{
  'vinte': 20, 'trinta': 30, 'quarenta': 40, 'cinquenta': 50,
  'sessenta': 60, 'setenta': 70, 'oitenta': 80, 'noventa': 90,
};
const _centenas = <String, int>{
  'cem': 100, 'cento': 100, 'duzentos': 200, 'duzentas': 200,
  'trezentos': 300, 'trezentas': 300, 'quatrocentos': 400,
  'quatrocentas': 400, 'quinhentos': 500, 'quinhentas': 500,
  'seiscentos': 600, 'seiscentas': 600, 'setecentos': 700,
  'setecentas': 700, 'oitocentos': 800, 'oitocentas': 800,
  'novecentos': 900, 'novecentas': 900,
};

String _normalizar(String s) {
  var t = s.toLowerCase();
  const acentos = {
    'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'é': 'e', 'ê': 'e',
    'í': 'i', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ú': 'u', 'ç': 'c',
  };
  acentos.forEach((k, v) => t = t.replaceAll(k, v));
  t = t.replaceAll(RegExp(r'[^a-z0-9,\.\s]'), ' ');
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

bool _ehNumeroPalavra(String t) =>
    _unidades.containsKey(t) ||
    _dezenas.containsKey(t) ||
    _centenas.containsKey(t) ||
    t == 'mil';

/// Lê uma sequência de tokens numéricos (dígitos ou extenso) e devolve
/// o inteiro, ou null se nenhum token for número.
int? _inteiroDeTokens(List<String> tokens) {
  var total = 0;
  var atual = 0;
  var achou = false;
  for (final t in tokens) {
    if (t == 'e') continue;
    final digito = int.tryParse(t);
    if (digito != null) {
      atual += digito;
      achou = true;
    } else if (_unidades.containsKey(t)) {
      atual += _unidades[t]!;
      achou = true;
    } else if (_dezenas.containsKey(t)) {
      atual += _dezenas[t]!;
      achou = true;
    } else if (_centenas.containsKey(t)) {
      atual += _centenas[t]!;
      achou = true;
    } else if (t == 'mil') {
      total += (atual == 0 ? 1 : atual) * 1000;
      atual = 0;
      achou = true;
    } else {
      return achou ? total + atual : null;
    }
  }
  return achou ? total + atual : null;
}

/// Extrai um valor monetário do texto normalizado (sem as palavras de
/// intenção). Devolve null se não houver número aproveitável.
double? _extrairValor(String bruto) {
  // v72 (análise 27/12, item 1): ponto de milhar sai antes da
  // captura — "1.250,50" virava 250,50 e "2.000,00" virava
  // zero. Só o ponto seguido de exatamente 3 dígitos é milhar;
  // "52.15" (decimal com ponto) fica intacto.
  final t = bruto.replaceAll(RegExp(r'\.(?=\d{3}\b)'), '');
  // 1) Decimal com dígitos: "52,15" / "52.15"
  final dec = RegExp(r'(\d+)[,.](\d{1,2})\b').firstMatch(t);
  if (dec != null) {
    final inteiro = int.parse(dec.group(1)!);
    final centavos = int.parse(dec.group(2)!.padRight(2, '0'));
    return inteiro + centavos / 100;
  }
  final tokens = t.split(' ').where((e) => e.isNotEmpty).toList();

  // 2) "... reais e ... centavos" (extenso ou dígitos)
  final iReais = tokens.indexWhere((e) => e == 'reais' || e == 'real');
  final iCent = tokens.indexWhere((e) => e == 'centavos' || e == 'centavo');
  if (iReais >= 0 || iCent >= 0) {
    final reais = iReais >= 0
        ? _inteiroDeTokens(tokens.sublist(0, iReais)) ?? 0
        : 0;
    var centavos = 0;
    if (iCent >= 0) {
      final inicio = iReais >= 0 ? iReais + 1 : 0;
      centavos = _inteiroDeTokens(tokens.sublist(inicio, iCent)) ?? 0;
    } else if (iReais >= 0 && iReais + 1 < tokens.length) {
      // "quarenta e tres reais e dezoito" (sem falar "centavos")
      centavos = _inteiroDeTokens(tokens.sublist(iReais + 1)) ?? 0;
    }
    if (reais == 0 && centavos == 0) return null;
    return reais + centavos / 100;
  }

  // 3) "43 e 18" / "43 com 18": dois grupos de dígitos separados.
  final par = RegExp(r'\b(\d+)\s+(?:e|com)\s+(\d{1,2})\b').firstMatch(t);
  if (par != null) {
    return int.parse(par.group(1)!) + int.parse(par.group(2)!) / 100;
  }

  // 4) "quarenta e tres virgula dezoito"
  final iVirgula = tokens.indexOf('virgula');
  if (iVirgula > 0) {
    final reais = _inteiroDeTokens(tokens.sublist(0, iVirgula));
    final centavos = _inteiroDeTokens(tokens.sublist(iVirgula + 1));
    if (reais != null && centavos != null && centavos < 100) {
      return reais + centavos / 100;
    }
  }

  // 5) Número único (dígitos ou extenso): "mais 50", "cinquenta e dois"
  final numericos = tokens
      .where((e) => e == 'e' || _ehNumeroPalavra(e) || int.tryParse(e) != null)
      .toList();
  final inteiro = _inteiroDeTokens(numericos);
  return inteiro?.toDouble();
}

String _extrairOrigem(String t) {
  if (RegExp(r'\b(?:no|na|pelo|pela|via|do|da)\s+uber\b').hasMatch(t) ||
      t.endsWith(' uber')) {
    return 'Uber';
  }
  if (RegExp(r'\b(?:no|na|pelo|pela|via|do|da)\s+(?:99|noventa e nove)\b')
      .hasMatch(t)) {
    return '99';
  }
  if (t.contains('particular')) return 'Particular';
  return '';
}

/// Remove origem e palavras de intenção para sobrar só o valor.
String _semIntencao(String t, String origem) {
  var s = ' $t ';
  s = s.replaceAll(
      RegExp(r'\b(?:no|na|pelo|pela|via|do|da)\s+(?:uber|99|noventa e nove|particular)\b'),
      ' ');
  const remover = [
    'acabei de fazer', 'acabei', 'fazer', 'fiz', 'ganhei', 'recebi',
    'faturei', 'peguei', 'entrou', 'caiu', 'pingou', 'tocou',
    'lanca', 'lancar', 'lancamento', 'adiciona', 'adicionar', 'soma',
    'somar', 'mais', 'corrida', 'corridas', 'hoje', 'agora', 'uber',
    'particular', 'por favor', 'ai', 'o', 'a', 'de', 'em', 'conto', 'contos', 'pila', 'pilas', 'mango', 'mangos',
  ];
  for (final palavra in remover) {
    s = s.replaceAll(' $palavra ', ' ');
  }
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

ComandoVoz interpretarComando(String textoOriginal) {
  final t = _normalizar(textoOriginal);
  if (t.isEmpty) {
    return ComandoVoz(TipoComandoVoz.desconhecido,
        textoOriginal: textoOriginal);
  }
  final tokens = t.split(' ');

  // Confirmação / cancelamento (resposta à pergunta do app).
  const confirmar = {
    'confirma', 'confirmado', 'confirmar', 'sim', 'correto', 'isso',
    'pode', 'ok', 'beleza', 'certo',
  };
  const cancelar = {
    'cancela', 'cancelar', 'cancelado', 'nao', 'errado', 'errada',
    'apaga', 'desconsidera', 'esquece',
  };
  if (tokens.every((e) => confirmar.contains(e) || e == 'mesmo' || e == 'lancar')) {
    return ComandoVoz(TipoComandoVoz.confirmar, textoOriginal: textoOriginal);
  }
  if (tokens.any(cancelar.contains) && tokens.length <= 3) {
    return ComandoVoz(TipoComandoVoz.cancelar, textoOriginal: textoOriginal);
  }

  // Corrigir o último: "corrige o último pra 50", "o último foi 50",
  // "na verdade foi 50". Valor novo obrigatório; confirmação na tela.
  if (RegExp(r'\b(corrige|corrigir|correcao)\b').hasMatch(t) ||
      RegExp(r'\bultim[oa]\b.*\b(foi|era|pra|para)\b').hasMatch(t) ||
      t.contains('na verdade foi')) {
    final limpo = t
        .replaceAll(
            RegExp(
                r'\b(corrige|corrigir|correcao|o|a|ultimo|ultima|corrida|lancamento|foi|era|pra|para|na|verdade|valor|de)\b'),
            ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final novoValor = _extrairValor(limpo);
    if (novoValor != null && novoValor > 0) {
      return ComandoVoz(TipoComandoVoz.corrigirUltimo,
          valor: novoValor, textoOriginal: textoOriginal);
    }
    return ComandoVoz(TipoComandoVoz.desconhecido,
        textoOriginal: textoOriginal);
  }

  // Desfazer o último lançamento: "desfaz", "apaga a última",
  // "tira esse último lançamento". ("apaga" sozinho é cancelar,
  // tratado acima; aqui exige referência ao lançamento.)
  if (RegExp(r'\bdesfaz(er)?\b').hasMatch(t) ||
      RegExp(r'\b(apaga|tira|remove|exclui)\b.*\b(ultim[oa]|lancamento|corrida)\b')
          .hasMatch(t)) {
    return ComandoVoz(TipoComandoVoz.desfazer, textoOriginal: textoOriginal);
  }

  // Consulta de meta: "quanto falta pra meta?", "bati a meta?",
  // "como tá a meta?". Consulta não altera dados.
  if (t.contains('meta') &&
      RegExp(r'\b(quanto|falta|faltam|bati|bateu|como|ta|esta|perto)\b')
          .hasMatch(t)) {
    return ComandoVoz(TipoComandoVoz.consultaMeta,
        textoOriginal: textoOriginal);
  }

  // Pagamento do ciclo: "quando é o pagamento?", "quantos dias
  // faltam pro pagamento?", "quanto falta pra fatura/Kovi/carro?"
  if (RegExp(r'\b(pagamento|fatura|kovi|vencimento)\b').hasMatch(t) &&
      RegExp(r'\b(quando|quanto|falta|faltam|dias|dia)\b').hasMatch(t)) {
    return ComandoVoz(TipoComandoVoz.consultaPeriodo,
        periodo: PeriodoConsulta.cicloAtual,
        metrica: MetricaConsulta.pagamento,
        textoOriginal: textoOriginal);
  }

  // Período citado na frase (para consultas de histórico).
  PeriodoConsulta? periodoCitado;
  if (RegExp(r'\b(semana|ciclo) (passada|passado|anterior)\b').hasMatch(t) ||
      t.contains('semana passada')) {
    periodoCitado = PeriodoConsulta.cicloAnterior;
  } else if (RegExp(r'\bmes (passado|anterior)\b').hasMatch(t)) {
    periodoCitado = PeriodoConsulta.mesAnterior;
  } else if (RegExp(r'\b(essa|esta|nessa|nesta) (semana)\b').hasMatch(t) ||
      RegExp(r'\b(esse|este|nesse|neste) (ciclo)\b').hasMatch(t) ||
      t == 'semana' ||
      t.contains('na semana') ||
      t.contains('no ciclo')) {
    periodoCitado = PeriodoConsulta.cicloAtual;
  } else if (RegExp(r'\b(esse|este|nesse|neste) mes\b').hasMatch(t) ||
      t.contains('no mes')) {
    periodoCitado = PeriodoConsulta.mesAtual;
  } else if (t.contains('anteontem')) {
    periodoCitado = PeriodoConsulta.anteontem;
  } else if (t.contains('ontem')) {
    periodoCitado = PeriodoConsulta.ontem;
  } else if (t.contains('hoje')) {
    periodoCitado = PeriodoConsulta.hoje;
  }

  // Dia da semana citado: "quanto fiz na sexta?"
  const diasSemana = {
    'segunda': DateTime.monday,
    'terca': DateTime.tuesday,
    'quarta': DateTime.wednesday,
    'quinta': DateTime.thursday,
    'sexta': DateTime.friday,
    'sabado': DateTime.saturday,
    'domingo': DateTime.sunday,
  };
  var diaSemanaCitado = 0;
  for (final e in diasSemana.entries) {
    if (RegExp('\\b${e.key}( feira)?\\b').hasMatch(t)) {
      diaSemanaCitado = e.value;
      periodoCitado ??= PeriodoConsulta.diaSemana;
      break;
    }
  }

  // Métrica citada na consulta.
  MetricaConsulta metrica = MetricaConsulta.geral;
  if (RegExp(r'\b(comparado|comparando|comparativo|melhor que|pior que)\b')
      .hasMatch(t)) {
    metrica = MetricaConsulta.comparativo;
  } else if (RegExp(
          r'\b(projecao|projetado|se continuar|mantendo o ritmo|vou fechar|fecha com quanto)\b')
      .hasMatch(t)) {
    metrica = MetricaConsulta.projecao;
  } else if (t.contains('media')) {
    metrica = MetricaConsulta.mediaDia;
  } else if (RegExp(r'\bquantas corridas\b').hasMatch(t) ||
      RegExp(r'\b(numero|quantidade) de corridas\b').hasMatch(t)) {
    metrica = MetricaConsulta.corridas;
  } else if (RegExp(
          r'\b(por km|reais por km|rendimento|rs km|ganho por km|quanto ta meu km|quanto esta meu km)\b')
      .hasMatch(t)) {
    metrica = MetricaConsulta.rsKm;
  } else if (RegExp(r'\b(quantos km|quanto rodei|km rodados|quilometros)\b')
      .hasMatch(t)) {
    metrica = MetricaConsulta.km;
  } else if (RegExp(r'\bquanto (eu )?(gastei|foi de gasto)\b').hasMatch(t) ||
      RegExp(r'\bgastos?\b').hasMatch(t) && t.contains('quanto')) {
    if (RegExp(r'\b(combustivel|etanol|gasolina|posto)\b').hasMatch(t)) {
      metrica = MetricaConsulta.combustivel;
    } else if (RegExp(r'\b(alimentacao|almoco|comida|lanche)\b')
        .hasMatch(t)) {
      metrica = MetricaConsulta.alimentacao;
    } else {
      metrica = MetricaConsulta.gastos;
    }
  } else if (RegExp(r'\b(liquido|limpo|sobrou|na conta)\b').hasMatch(t)) {
    metrica = MetricaConsulta.liquido;
  } else if (t.contains('bruto') || t.contains('faturamento')) {
    metrica = MetricaConsulta.bruto;
  }

  // Consulta de histórico: pergunta sobre quanto fez/ganhou, com ou
  // sem período. Vem ANTES de lançar: "quanto eu fiz ontem?" nunca
  // vira lançamento, e consulta não altera dados.
  final ehPerguntaGanho =
      RegExp(r'\bquanto\b').hasMatch(t) &&
          RegExp(
                  r'\b(fiz|ganhei|faturei|rendeu|deu|entrou|caiu|ta|esta|foi|peguei|tirei|levantei|bateu|sobrou|gastei|rodei)\b')
              .hasMatch(t);
  final ehResumo = (t.contains('resumo') && periodoCitado != null) ||
      RegExp(r'\b(bruto|liquido|total|faturamento|ganho|ganhos)\b')
              .hasMatch(t) &&
          (periodoCitado != null || t.contains('quanto')) ||
      RegExp(r'\bcomo foi\b').hasMatch(t) && periodoCitado != null ||
      RegExp(r'\bdeu quanto\b').hasMatch(t) ||
      metrica != MetricaConsulta.geral &&
          (t.contains('quanto') ||
              t.contains('quantos') ||
              t.contains('quantas') ||
              periodoCitado != null ||
              metrica == MetricaConsulta.comparativo ||
              metrica == MetricaConsulta.projecao);
  if (ehPerguntaGanho || ehResumo) {
    final periodo = periodoCitado ?? PeriodoConsulta.hoje;
    return ComandoVoz(
      periodo == PeriodoConsulta.hoje
          ? TipoComandoVoz.resumoHoje
          : TipoComandoVoz.consultaPeriodo,
      periodo: periodo,
      metrica: metrica,
      diaSemana: diaSemanaCitado,
      textoOriginal: textoOriginal,
    );
  }

  // Copiloto: "como tô?" / "como estou?" / "qual meu ritmo?" /
  // "vai fechar a fatura?" / "qual meu melhor dia?"
  if (RegExp(r'\bcomo (eu )?(to|estou|ta|esta|ando|vou)\b').hasMatch(t) ||
      t.contains('copiloto') ||
      t.contains('balanco') ||
      t == 'resumo' ||
      t.contains('resumo geral') ||
      RegExp(r'\britmo\b').hasMatch(t) ||
      RegExp(r'fecha.*\b(fatura|pagamento|semana|ciclo)\b').hasMatch(t) ||
      RegExp(r'\b(melhor|pior) dia\b').hasMatch(t)) {
    return ComandoVoz(TipoComandoVoz.copiloto, textoOriginal: textoOriginal);
  }

  // Fechar o dia: "fechar o dia, km final 377" / "fecha o dia 377 km"
  // / "encerrei, rodei 377 km" / "km de hoje 377"
  final querFechar = t.contains('fecha') ||
      t.contains('fechar') ||
      t.contains('fechamento') ||
      t.contains('encerra') ||
      t.contains('encerrar') ||
      t.contains('km final') ||
      t.contains('quilometragem final') ||
      RegExp(r'\brodei\b').hasMatch(t) ||
      RegExp(r'\bkm de hoje\b').hasMatch(t) ||
      t.contains('odometro');
  if (querFechar) {
    final limpo = t
        .replaceAll(
            RegExp(
                r'\b(fecha|fechar|fechamento|encerra|encerrar|encerrei|o|dia|km|quilometros|quilometragem|final|de|hoje|com|rodei|rodados|odometro|ta|esta|em|marcando)\b'),
            ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final km = _extrairValor(limpo);
    return ComandoVoz(TipoComandoVoz.fecharDia,
        kmFinal: (km != null && km > 0) ? km : null,
        textoOriginal: textoOriginal);
  }

  // Despesa: "gastei 90 de combustível/etanol/gasolina",
  // "abasteci 90", "paguei 35 no almoço", "despesa de 20".
  // Exige palavra de gasto + valor; confirmação antes de lançar.
  String? categoria;
  if (RegExp(r'\b(combustivel|etanol|gasolina|abasteci|abastecer|posto)\b')
      .hasMatch(t)) {
    categoria = 'combustivel';
  } else if (RegExp(
          r'\b(almoco|janta|lanche|comida|alimentacao|mercado|restaurante)\b')
      .hasMatch(t)) {
    categoria = 'alimentacao';
  } else if (RegExp(r'\b(gastei|gasto|despesa|paguei|comprei)\b')
      .hasMatch(t)) {
    categoria = 'outros';
  }
  if (categoria != null) {
    final limpo = t
        .replaceAll(
            RegExp(
                r'\b(gastei|gasto|despesa|paguei|comprei|abasteci|abastecer|de|no|na|em|com|combustivel|etanol|gasolina|posto|almoco|janta|lanche|comida|alimentacao|mercado|restaurante|hoje|agora)\b'),
            ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final valorDespesa = _extrairValor(limpo);
    if (valorDespesa != null && valorDespesa > 0) {
      return ComandoVoz(TipoComandoVoz.lancarDespesa,
          valor: valorDespesa,
          categoria: categoria,
          textoOriginal: textoOriginal);
    }
    // Palavra de gasto sem valor: não inventa nem lança corrida.
    return ComandoVoz(TipoComandoVoz.desconhecido,
        textoOriginal: textoOriginal);
  }

  // Lançar corrida: qualquer valor reconhecível.
  final origem = _extrairOrigem(t);
  final valor = _extrairValor(_semIntencao(t, origem));
  if (valor != null && valor > 0) {
    return ComandoVoz(TipoComandoVoz.lancarCorrida,
        valor: valor, origem: origem, textoOriginal: textoOriginal);
  }

  return ComandoVoz(TipoComandoVoz.desconhecido,
        textoOriginal: textoOriginal);
}
