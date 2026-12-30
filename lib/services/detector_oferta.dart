/// v70 (separação aprendida do estudo de 26/12, aprovada por
/// Marcus 20:10): detector barato e isolado.
///
/// O detector só FAREJA. Ele não classifica fase, não extrai
/// valor e não decide registro — isso continua no parser
/// completo (árvore) e no foto+OCR nativo. A função dele é
/// dizer, com custo mínimo e sem tocar em nada, se vale acordar
/// a leitura pesada:
///
/// - [Farejo.ofertaProvavel]: provável card — leitura pesada
///   da oferta pode acordar (árvore completa / foto+OCR onde a
///   árvore vem vazia de dados do card).
/// - [Farejo.cicloForte]: aceite/embarque/andamento/fechamento/
///   espera — evento do ciclo, sempre processa (fura throttle;
///   lições v65/v66: sinal forte nunca cai em portão barato).
/// - [Farejo.semFarejo]: nenhum sinal conhecido — leitura
///   pesada dorme. Tela nova de layout desconhecido que traga
///   valor/km/min/categoria fareja pelo sinal genérico, então
///   o portão não esconde card só por frase nova.
///
/// Somente leitura: nunca toca Uber/99, sem overlay, sem
/// permissão nova. Padrão/arquitetura apenas; nenhum código de
/// terceiro.
enum Farejo { ofertaProvavel, cicloForte, semFarejo }

class DetectorOferta {
  const DetectorOferta();

  /// v72 (log 27/12, item B): mesma-aparicao só pula a foto
  /// quando é o MESMO card contínuo e a captura anterior já
  /// rendeu valor. Lista 99 sem texto tem assinatura idêntica
  /// entre cards diferentes (só marcador estrutural + bounds
  /// iguais): pular por assinatura+gap<10s engolia card novo,
  /// principalmente depois de aceite/fase forte ou quando a
  /// foto anterior não rendeu valor. Espelhado em
  /// DetectorOferta.java — mudar os dois juntos.
  static bool devePularMesmaAparicao({
    required bool assinaturaIgual,
    required int gapMs,
    required bool ultimaCapturaRendeuValor,
    required bool houveFaseForteEntreCapturas,
  }) =>
      assinaturaIgual &&
      gapMs < 10000 &&
      ultimaCapturaRendeuValor &&
      !houveFaseForteEntreCapturas;

  /// Teto de linhas farejadas: card e fase moram nas linhas de
  /// sinal; varrer tela inteira é trabalho da leitura pesada.
  static const int maxLinhas = 120;

  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[áàâã]'), 'a')
      .replaceAll(RegExp(r'[éê]'), 'e')
      .replaceAll(RegExp(r'[í]'), 'i')
      .replaceAll(RegExp(r'[óôõ]'), 'o')
      .replaceAll(RegExp(r'[ú]'), 'u')
      .replaceAll('ç', 'c')
      .trim();

  // Ciclo forte primeiro: aceite/embarque/fim nunca esperam o
  // farejo de oferta nem caem em throttle (v65/v66).
  static const _ciclo = [
    'corrida aceita',
    'viagem aceita',
    'aguardando usuario',
    'aguardando o usuario',
    'aguardando passageiro',
    'aguardando o passageiro',
    'embarcando passageiro',
    'encontro com',
    'a caminho do passageiro',
    'a caminho do destino',
    'passageiro a bordo',
    'ultima viagem',
    'ultima corrida',
    'voce ganhou',
    'como foi a viagem',
    'solicitacoes pausadas',
    'interromper novas solicitacoes',
    'cheguei',
    'chegue antes de',
    'corrida encerrada',
    'viagem encerrada',
    'corrida finalizada',
    'viagem finalizada',
    'reserva aceita',
    'agendamento confirmado',
    'reserva confirmada',
    'corrida agendada aceita',
    'voce aceitou a reserva',
    'reserva cancelada',
    'agendamento cancelado',
    'corrida agendada cancelada',
    'passageiro nao apareceu',
    'passageiro nao compareceu',
    'corrida cancelada',
    'viagem cancelada',
    'taxa de cancelamento',
    'km/h',
    'a gravacao inicia',
    'gravacao por seguranca',
    'preferencias de solicitacoes',
    'definir meu destino',
    'status da solicitacao',
    'ganho garantido',
    'tendencias de ganhos',
    'corrida concluida',
    'viagem concluida',
    'corrida completa',
    'viagem completa',
    'ganhos da viagem',
    'ganhos da corrida',
    'dinheiro recebido',
    'pago pelo passageiro',
  ];

  static const _oferta = [
    'exclusivo',
    'radar de viagens',
    'opcoes de corridas',
    'toque para selecionar',
    'lista de corridas sem texto',
    'card uber sem texto exposto',
    'valor lido da tela',
    'nova solicitacao',
    'solicitacao de corrida',
    'viagem encontrada',
    'corrida encontrada',
    'solicitacao de agendamento',
    'nova solicitacao de agendamento',
    'solicitacao de reserva',
    'corridas agendadas',
    'corrida agendada',
    'fique online ate',
    'uber reserve',
    'corrida longa',
    'por km',
    '/km',
  ];

  static final _reValor = RegExp(r'r\$\s*\d');
  static const _categorias = [
    'comfort',
    'uberx',
    'uber x',
    '99pop',
    '99 pop',
    '99plus',
    '99 plus',
    'black',
    'entrega',
  ];

  /// Fareja as linhas (brutas, sem máscara — máscara é regra de
  /// saída). Não guarda nada: devolve só o farejo.
  Farejo farejar(List<String> textos) {
    var temValor = false;
    var temMin = false;
    var temKm = false;
    var temCategoria = false;
    final limite = textos.length < maxLinhas ? textos.length : maxLinhas;
    for (var i = 0; i < limite; i++) {
      final l = _norm(textos[i]);
      if (l.isEmpty) continue;
      // Botões do card são farejo de oferta por si; "Aceitar
      // dinheiro" (preferências) não é botão de aceite (v60).
      if (l == 'aceitar' ||
          // v82 (feedback id2): "Aceitar Comfort"/"Aceitar • R$"
          // na subárvore do evento não furava o throttle Uber.
          (l.startsWith('aceitar ') && !l.contains('dinheiro')) ||
          l == 'selecionar' ||
          l == 'escolher' ||
          l.startsWith('escolher ')) {
        return Farejo.ofertaProvavel;
      }
      if (l.startsWith('destino de ') ||
          l == 'finalizar' ||
          l == 'encerrar' ||
          l == 'iniciar' ||
          l.startsWith('iniciar uber') ||
          l.startsWith('iniciar comfort') ||
          l.startsWith('iniciar 99')) {
        return Farejo.cicloForte;
      }
      for (final c in _ciclo) {
        if (l.contains(c)) return Farejo.cicloForte;
      }
      for (final o in _oferta) {
        if (l.contains(o)) return Farejo.ofertaProvavel;
      }
      if (!temValor && _reValor.hasMatch(l)) temValor = true;
      if (!temMin && RegExp(r'\d+\s*min\b').hasMatch(l)) {
        temMin = true;
      }
      if (!temKm && RegExp(r'\d+(?:[.,]\d+)?\s*km\b').hasMatch(l)) {
        temKm = true;
      }
      if (!temCategoria && _categorias.any(l.contains)) {
        temCategoria = true;
      }
    }
    // Sinal genérico de card (layout novo): valor + tempo/km,
    // ou categoria + tempo/km, acorda a leitura pesada. Valor
    // solto (total do dia, banner) não acorda sozinho.
    final temMinKm = temMin || temKm;
    // v82: valor + categoria (sem tempo/km ainda renderizados
    // na subárvore do evento) é card com valor potencial —
    // throttle não segura. Valor solto continua sem acordar.
    if ((temValor && temMinKm) ||
        (temCategoria && temMinKm) ||
        (temValor && temCategoria)) {
      return Farejo.ofertaProvavel;
    }
    // Tempo + distancia juntos sem valor: andamento/
    // fechamento de layout desconhecido — ciclo acorda e o
    // parser decide (v20: "Corrida concluida" sem valor).
    if (temMin && temKm) return Farejo.cicloForte;
    return Farejo.semFarejo;
  }

  /// A leitura pesada (parser completo / foto+OCR) só acorda
  /// com farejo. Ciclo forte sempre acorda.
  bool acordaLeituraPesada(List<String> textos) =>
      farejar(textos) != Farejo.semFarejo;
}
