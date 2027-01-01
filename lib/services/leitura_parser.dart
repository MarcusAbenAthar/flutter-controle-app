part of 'leitura_corrida.dart';

class _Local {
  final String bairro, cidade, uf;
  const _Local(this.bairro, this.cidade, this.uf);
}

/// Trecho de bairro/cidade plausível: sem rua, sem número de
/// casa/CEP e sem palavra de tela. Bairro com número no nome
/// ("Jardim 31 de Março") entra; número solto ou longo, não.
bool _localPlausivel(String t) {
  final limpo = t.trim();
  if (limpo.isEmpty || limpo.split(' ').length > 5) return false;
  if (!RegExp(r'^[A-Za-zÀ-ÿ]').hasMatch(limpo)) return false;
  if (RegExp(r'\d{3,}').hasMatch(limpo)) return false;
  final l = _norm(limpo);
  if (MotorV3Regras.ehTextoDestinoContaminado(limpo)) {
    return false;
  }
  if (RegExp(
    r'\b(rua|avenida|av\.|rodovia|estrada|alameda|travessa)\b',
  ).hasMatch(l)) {
    return false;
  }
  return !_contem(
    [l],
    [
      'aceitar',
      'cancelar',
      'corrida',
      'viagem',
      'passageiro',
      'parada',
      'destino',
      'embarque',
      'coleta',
      'entrega',
      'ganhos',
      'tendencias',
      'spotify',
      // Print Marcus 30/12 11:53: "Hoje, mais tarde" (data da
      // tela) virou bairro destino. Palavra temporal não é
      // bairro nem cidade.
      'hoje',
      'amanha',
      'ontem',
      'agora',
      'mais tarde',
    ],
  );
}

const _ufs = {
  'AC',
  'AL',
  'AP',
  'AM',
  'BA',
  'CE',
  'DF',
  'ES',
  'GO',
  'MA',
  'MT',
  'MS',
  'MG',
  'PA',
  'PB',
  'PR',
  'PE',
  'PI',
  'RJ',
  'RN',
  'RS',
  'RO',
  'RR',
  'SC',
  'SP',
  'SE',
  'TO',
};

_Local? _extrairLocal(String linhaOriginal) {
  var linha = linhaOriginal.trim();
  // CEP e país no fim do endereço não são bairro/cidade:
  // "Rua X, 123 - Centro, Campinas, 13010-000" e
  // "Centro, Campinas, Brasil" morriam ou trocavam os campos.
  linha = linha
      .replaceAll(RegExp(r'[,\s-]*\d{5}-\d{3}\s*$'), '')
      .replaceAll(RegExp(r'[,\s-]+brasil\s*$', caseSensitive: false), '')
      .trim();
  // v75 (Marcus 28/12): trecho "Local: Bairro, Cidade" (ou só
  // bairro) extraído no nativo do endereço completo, que foi
  // usado no processo e descartado — rua/número nunca chegam
  // aqui. Sem UF porque o card da 99 nem sempre traz; a UF é
  // completada depois pelo sistema do Orçamento (Photon),
  // quando der. O prefixo é a prova de origem em endereço:
  // texto livre "Bairro, Cidade" continua fora (v20).
  // Formatos aceitos no trecho: "Bairro, Cidade",
  // "Bairro, Cidade - UF", "Bairro, Cidade/UF",
  // "Bairro - Cidade/UF" e só "Bairro".
  final trechoLocal = RegExp(
    r'^local\s*:\s*(.+)$',
    caseSensitive: false,
  ).firstMatch(linha);
  if (trechoLocal != null) {
    final resto = trechoLocal.group(1)!.trim();
    final m = RegExp(
      r'^(.+?)(?:,|\s-\s)\s*(.+?)(?:\s*[-/]\s*([A-Za-z]{2}))?$',
    ).firstMatch(resto);
    if (m != null) {
      final bairro = m.group(1)!.trim();
      final cidade = m.group(2)!.trim();
      final uf = (m.group(3) ?? '').toUpperCase();
      if (_localPlausivel(bairro) &&
          _localPlausivel(cidade) &&
          (uf.isEmpty || _ufs.contains(uf))) {
        return _Local(bairro, cidade, uf);
      }
      return null;
    }
    if (_localPlausivel(resto)) return _Local(resto, '', '');
    return null;
  }
  // Rótulo explícito: "Embarque: Centro, Campinas - SP"
  // ("Parada:" é o bairro da parada, da localização opt-in).
  final rotulo = RegExp(
    r'^(embarque|destino|coleta|entrega|parada)\s*:\s*(.+)$',
    caseSensitive: false,
  ).firstMatch(linha);
  if (rotulo != null) linha = rotulo.group(2)!.trim();
  // Endereço completo: só aproveita o trecho final "Bairro, Cidade - UF",
  // descartando rua/número. v20: sem UF validada NÃO é local — título de
  // música/texto livre com vírgula ("Rocha Eterna, Meu Jesus", do Spotify
  // na cortina de notificações) virava destino na v19. Sem destino é
  // melhor que destino lixo. Exceção com prova de endereço (rótulo
  // explícito ou cara de endereço com rua/número, igual ao nativo):
  // o rabo "Bairro, Cidade" sem UF do card da 99 entra, porque a
  // origem não é texto livre.
  final candidatos = <String>[linha];
  final partes = linha.split(' - ');
  if (partes.length >= 3) {
    candidatos.add(partes.sublist(partes.length - 2).join(' - ').trim());
  } else if (partes.length == 2) {
    candidatos.add(partes.last.trim());
  }
  for (final c in candidatos) {
    if (c.length > 70 || RegExp(r'\d{3,}').hasMatch(c)) continue;
    if (!_localPlausivel(c.replaceAll(RegExp(r'[,/ -]+'), ' '))) {
      // A checagem acima é só anti-lixo (rua/palavra de tela);
      // bairro/cidade são validados campo a campo abaixo.
      final l = _norm(c);
      if (RegExp(
        r'\b(rua|avenida|av\.|rodovia|estrada|alameda|travessa)\b',
      ).hasMatch(l)) {
        continue;
      }
      if (_contem(
        [l],
        [
          'aceitar',
          'cancelar',
          'corrida',
          'viagem',
          'passageiro',
          'parada',
          'destino',
          'embarque',
          'coleta',
          'entrega',
          'ganhos',
          'tendencias',
          'spotify',
        ],
      )) {
        continue;
      }
    }
    var m = RegExp(r'^(.+?),\s*(.+?)\s*[-/]\s*([A-Za-z]{2})$').firstMatch(c);
    m ??= RegExp(r'^(.+?)\s*-\s*(.+?)/([A-Za-z]{2})$').firstMatch(c);
    if (m == null || !_ufs.contains(m.group(3)!.toUpperCase())) {
      continue;
    }
    final bairro = m.group(1)!.trim();
    final cidade = m.group(2)!.trim();
    if (!_localPlausivel(bairro) || !_localPlausivel(cidade)) continue;
    return _Local(bairro, cidade, m.group(3)!.toUpperCase());
  }
  // Rabo sem UF, só com prova de endereço/rótulo (paridade com
  // extrairLocalTrecho nativo): "Rua X, 123 - Centro, Campinas",
  // "Rua X, 123 - Centro - Campinas", "Embarque: Centro, Campinas".
  final caraEndereco =
      rotulo != null ||
      RegExp(
        r'\b(rua|avenida|av\.|rodovia|estrada|alameda|travessa)\b',
        caseSensitive: false,
      ).hasMatch(linha) ||
      RegExp(r'\d').hasMatch(linha) ||
      linha.toLowerCase().contains('s/n');
  if (!caraEndereco) return null;
  final rabo = RegExp(r'([^,;|]{2,40}),\s*([^,;|]{2,40})$').firstMatch(linha);
  if (rabo != null) {
    final bairro = rabo
        .group(1)!
        .trim()
        .replaceAll(RegExp(r'^.*[-•|]\s*'), '')
        .trim();
    final cidade = rabo
        .group(2)!
        .trim()
        .replaceAll(RegExp(r'\s*[-•|].*$'), '')
        .trim();
    if (_localPlausivel(bairro) && _localPlausivel(cidade)) {
      return _Local(bairro, cidade, '');
    }
  }
  // Hífen no lugar da vírgula: "Rua X, 123 - Centro - Campinas"
  // (últimos dois trechos) e só bairro "Rua X, 123 - Centro".
  final trechos = linha
      .split(RegExp(r'\s+-\s+'))
      .map((t) => t.trim())
      .where((t) => t.isNotEmpty)
      .toList();
  if (trechos.length >= 3) {
    final bairro = trechos[trechos.length - 2]
        .replaceAll(RegExp(r'^.*,\s*'), '')
        .trim();
    final cidade = trechos.last;
    if (_localPlausivel(bairro) && _localPlausivel(cidade)) {
      return _Local(bairro, cidade, '');
    }
  }
  final soBairro = RegExp(r'\d\s*-\s*([^,;|]{2,40})$').firstMatch(linha);
  if (soBairro != null && _localPlausivel(soBairro.group(1)!.trim())) {
    return _Local(soBairro.group(1)!.trim(), '', '');
  }
  return null;
}

/// v21: categoria da corrida na tela ("Entrega ⸱ Comfort",
/// "UberX", "99Pop"...). '' quando não aparece.
/// Motor novo (31/12, olhos separados): vocabulário de
/// categoria é por app — "99Pop" numa tela Uber (banner,
/// overlay, OCR vizinho) não vira categoria da corrida Uber,
/// e "Comfort"/"Black" numa tela 99 idem. Regra de um olho
/// nunca contamina o outro.
String _categoriaDaTela(List<String> linhasNorm, String app) {
  for (final l in linhasNorm) {
    if (app == '99') {
      if (l.contains('99plus') || l.contains('99 plus')) return '99Plus';
      if (l.contains('99pop') || l.contains('99 pop')) return '99Pop';
      if (l.contains('tipo de corrida pop')) return '99Pop';
      if (l.contains('tipo de corrida plus')) return '99Plus';
    } else {
      if (l.contains('comfort')) return 'Comfort';
      if (l.contains('uberx') || l.contains('uber x')) return 'UberX';
      if (l.contains('black')) return 'Black';
    }
    if (l.contains('entrega')) return 'Entrega';
  }
  return '';
}

/// v59: valor partido em blocos do OCR ("R$" numa linha,
/// "18,50" na seguinte; "18" + ",50") vira linha só.
List<String> _juntarPartidoOcr(List<String> linhas) {
  final saida = <String>[];
  for (var i = 0; i < linhas.length; i++) {
    final t = linhas[i].trim();
    final proxima = i + 1 < linhas.length ? linhas[i + 1].trim() : '';
    if (RegExp(r'^R\s*[\$S5§]?$', caseSensitive: false).hasMatch(t) &&
        RegExp(r'^\d{1,3}[.,]\d{2}$').hasMatch(proxima)) {
      saida.add('R\$ $proxima');
      i++;
    } else if (RegExp(
          r'^R\s*[\$S5§]?\s*\d{1,3}$',
          caseSensitive: false,
        ).hasMatch(t) &&
        RegExp(r'^[.,]\d{2}$').hasMatch(proxima)) {
      saida.add('$t$proxima');
      i++;
    } else {
      saida.add(linhas[i]);
    }
  }
  return saida;
}

/// Interpreta os textos de uma tela. `null` = não é tela de corrida
/// aceita/em andamento/encerrada (oferta, menu, mapa etc.).
LeituraTela? interpretarTela(
  String pacote,
  List<String> textosOriginais, {
  DateTime? quando,
  String captureId = '',
  String origemIdentidade = '',
}) {
  final app = appDoPacote(pacote);
  if (app == null || textosOriginais.isEmpty) return null;
  // v44: marcador nativo de captura + OCR. Normaliza os erros
  // clássicos de leitura de imagem (RS/R5 por R$, ponto decimal)
  // só nessas linhas — árvore de acessibilidade não é mexida.
  final lidoDaTela = textosOriginais.any(
    (t) => _norm(t) == 'valor lido da tela',
  );
  final textos = lidoDaTela
      ? _juntarPartidoOcr(textosOriginais)
            .map(
              (t) => t
                  // v59: RS/R5/R§/R S por R$ (rua 26/12: valor
                  // grande do card nao era reconhecido).
                  .replaceAll(RegExp(r'\bR\s*[S5§]\s*(?=\d)'), 'R\$ ')
                  .replaceAllMapped(
                    RegExp(r'R\$\s*(\d+)\.(\d{2})\b'),
                    (m) => 'R\$ ${m.group(1)},${m.group(2)}',
                  ),
            )
            .toList()
      : textosOriginais;
  final linhas = textos.map(_norm).where((l) => l.isNotEmpty).toList();
  if (linhas.isEmpty) return null;

  // v28: retorno à espera (dump real 23/12 21:07, menu da 99 com
  // "Preferências de solicitações | Definir meu destino | Status
  // da solicitação") depois de uma corrida aberta = a corrida
  // acabou sem tela de encerramento capturada. Sinal FRACO de
  // encerramento: só fecha rascunho aberto do mesmo app (ver
  // processarEventosLeitura), nunca cria registro sozinho.
  if (_contem(linhas, ['preferencias de solicitacoes']) &&
      _contem(linhas, ['definir meu destino']) &&
      _contem(linhas, ['status da solicitacao'])) {
    return LeituraTela(
      app: app,
      fase: FaseCorrida.encerrada,
      fraca: true,
      captureId: captureId,
      origemIdentidade: origemIdentidade,
    );
  }

  // v20: telas que NUNCA são corrida — cortina de notificações
  // (própria notificação do leitor, mídia), tendências de ganhos e
  // compartilhamento de status. Teste real 23/12: tudo isso entrou
  // como [sem-fase]/lixo e gerou registro zerado com destino-música.
  // Motor V3 (ids 16/17/18): missão/bônus/parabéns/X de Y
  // viagens NUNCA é encerrada nem fornece valor/destino,
  // mesmo contendo "você ganhou". Card real com botão +
  // tempo/km é protegido por ehTelaMissaoOuPromocao.
  // Status: provisório — aguardando foto/árvore real de missão.
  if (MotorV3Regras.ehTelaMissaoOuPromocao(textos)) {
    return null;
  }
  // v55 (rua 25/12 20:00): a tela inicial da Uber mistura
  // "Última viagem R$ X" com o carrossel "Tendências de
  // ganhos" — o bloqueio abaixo descartava a tela inteira e o
  // valor real da última corrida nunca chegava ao parser.
  // Encerramento forte vence o bloqueio.
  // Card real com Aceitar na tela nao vira encerrada por
  // "voce ganhou"/ultima viagem de secao vizinha; essa
  // linha e exclusao so-card nos candidatos abaixo.
  final temAceitarNaTela = linhas.any(
    (l) =>
        l == 'aceitar' ||
        l.startsWith('aceitar ') ||
        RegExp(r'^aceitar\s*[•|\-]\s*r\$').hasMatch(l),
  );
  final encerradaForte =
      !temAceitarNaTela &&
      _contem(linhas, [
        'ultima viagem',
        'ultima corrida',
        'voce ganhou',
        'como foi a viagem',
      ]);
  // v68 (feedback 16:39, campanha 99): tela "Ganho Garantido"
  // traz "Detalhes da corrida" + "Voce finalizou N corrida(s)"
  // + valores das fases (R$96/137/175) e era classificada
  // encerrada — risco de aplicar valor de campanha como valor
  // final. Campanha nao e fase de corrida; encerrada-forte
  // (voce ganhou/ultima viagem) continua vencendo.
  if (!encerradaForte &&
      _contem(linhas, [
        'ganho garantido',
        'proxima fase',
        'taxa de finalizacao',
      ])) {
    return null;
  }
  if (!encerradaForte &&
      _contem(linhas, [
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
      ])) {
    return null;
  }
  // Motor novo (31/12, imagem do pacote feedback 13): card
  // real com dinâmico exibe "Preço dinâmico 1,7x" junto do
  // botão Aceitar — bloquear a tela inteira por essa frase
  // matava o card. Pico/dinâmico só bloqueia tela SEM botão
  // de card (tendências/menu); com Aceitar/Selecionar/
  // Escolher, quem decide é a classificação de card abaixo.
  final temBotaoCardTela = linhas.any(
    (l) =>
        l == 'aceitar' ||
        l.startsWith('aceitar ') ||
        l == 'selecionar' ||
        l == 'escolher' ||
        l.startsWith('escolher '),
  );
  if (!encerradaForte &&
      !temBotaoCardTela &&
      _contem(linhas, ['pico de ganhos', 'preco dinamico'])) {
    return null;
  }
  if (_contem(linhas, [
    '99abastece',
    'preco do combustivel',
    'valor a pagar(r\$)',
    'simulador de custo',
    'gasapp',
  ])) {
    return null;
  }
  if (!encerradaForte &&
      (_contem(linhas, ['filtros de viagem']) ||
          (_contem(linhas, ['preferencias']) &&
              _contem(linhas, ['aceitar dinheiro'])))) {
    return null;
  }
  final temAceitar = linhas.any(
    (l) =>
        l == 'aceitar' ||
        l.startsWith('aceitar viagem') ||
        l.startsWith('aceitar corrida') ||
        l.startsWith('aceitar solicitacao') ||
        RegExp(r'^aceitar\s*[•|\-]\s*r\$').hasMatch(l),
  );
  final temRecusar = linhas.any(
    (l) => l == 'recusar' || l.startsWith('recusar '),
  );
  // Motor novo (31/12, olhos separados): "Selecionar" é o
  // botão do Radar Uber; "Escolher" é o da lista 99. Botão
  // do outro app na tela (overlay/banner/OCR vizinho) é
  // sinal de card, mas nunca muda o TIPO da oferta deste
  // app nem derruba a prova de exclusiva dele.
  final temSelecionarRadar =
      app == 'Uber' && linhas.any((l) => l == 'selecionar');
  final temEscolherLista =
      app == '99' &&
      linhas.any((l) => l == 'escolher' || l.startsWith('escolher '));
  final temSelecionar = linhas.any(
    (l) => l == 'selecionar' || l == 'escolher' || l.startsWith('escolher '),
  );
  // Dono único (fusão v91): união dos marcadores das duas
  // frentes, agora com dono por app (olhos separados):
  // marcador de radar só existe no olho Uber, marcador de
  // lista só no olho 99.
  final marcadorListaRadar = app == 'Uber'
      ? _contem(linhas, ['radar de viagens'])
      : _contem(linhas, [
          'opcoes de corridas',
          'toque para selecionar',
          'lista de corridas sem texto',
          'lista de corridas',
        ]);
  final sinalAgendada = _contem(linhas, [
    'solicitacao de agendamento',
    'nova solicitacao de agendamento',
    'solicitacao de reserva',
    'corridas agendadas',
    'corrida agendada',
    'fique online ate',
    'uber reserve',
    'reserva aceita',
    'agendamento confirmado',
    'reserva confirmada',
    'reserva cancelada',
    'agendamento cancelado',
    'corrida agendada cancelada',
  ]);
  // Integridade v90: botão "Aceitar • R$ X" sozinho NÃO prova
  // agendamento — card imediato também o exibe, e virar
  // agendada fazia o aceite nunca casar. Agendada exige
  // frase de reserva/agendamento na tela (acima); aceite de
  // agendada exige frase de aceite (agendadaAceita abaixo).
  final agendadaAceita = _contem(linhas, [
    'reserva aceita',
    'agendamento confirmado',
    'reserva confirmada',
    'corrida agendada aceita',
    'voce aceitou a reserva',
  ]);
  final agendadaCancelada =
      sinalAgendada &&
      _contem(linhas, [
        'reserva cancelada',
        'agendamento cancelado',
        'corrida agendada cancelada',
        'passageiro nao apareceu',
        'passageiro nao compareceu',
      ]);
  // 30/12 (Harley): no-show/cancelamento de corrida comum
  // não era reconhecido (só agendada) — a taxa se perdia e o
  // registro fechava depois com o valor integral do card.
  // Lista de motivos ("Por que você está cancelando?" com
  // "passageiro não apareceu" como opção) NÃO é desfecho:
  // exige frase de cancelada ou taxa vista na mesma tela.
  // Paridade com RegrasV3/MotorV3Regras.frasesCancelada:
  // cancelamento pelo passageiro e desfecho proprio, nao
  // aceite nem encerrada com valor integral. Reserva/
  // agendamento cancelados seguem no ramo agendada acima.
  final fraseCancelada = _contem(linhas, [
    'corrida cancelada',
    'viagem cancelada',
    'solicitacao cancelada',
    'voce cancelou',
    'cancelamento confirmado',
    'passageiro cancelou',
    'cancelada pelo passageiro',
  ]);
  final noShow = _contem(linhas, [
    'passageiro nao apareceu',
    'passageiro nao compareceu',
    'usuario nao apareceu',
    'usuario nao compareceu',
  ]);
  final temTaxaCancelamento = linhas.any(
    (l) => l.contains('taxa de cancelamento') && l.contains('r\$'),
  );
  // Uma linha histórica de corrida cancelada não é um evento
  // de cancelamento da corrida atualmente aberta.
  final telaHistoricoExplicita = linhas.any(
    (l) =>
        l == 'historico' ||
        l.startsWith('historico de ') ||
        l.contains('viagens anteriores') ||
        l.contains('corridas anteriores'),
  );
  final telaHistorico =
      telaHistoricoExplicita ||
      (_contem(linhas, ['ultima viagem', 'ultima corrida']) &&
          (fraseCancelada || temTaxaCancelamento));
  final cancelamento =
      !agendadaCancelada &&
      !telaHistorico &&
      (fraseCancelada || (noShow && temTaxaCancelamento));
  // Delimitação por card: botão Aceitar/Selecionar/Escolher
  // fecha o segmento do card. Tela com dois segmentos com
  // valor é dois cards: categoria/km/tempo/bairros/nota só
  // podem vir do PRIMEIRO segmento (o do valor provisório),
  // nunca misturados do segundo. Sem segmento claro e com
  // vários valores, campo sem dono zera mais abaixo.
  bool ehBotaoCard(String l) =>
      l == 'aceitar' ||
      l.startsWith('aceitar viagem') ||
      l.startsWith('aceitar corrida') ||
      l.startsWith('aceitar solicitacao') ||
      RegExp(r'^aceitar\s*[•|\-]\s*r\$').hasMatch(l) ||
      l == 'selecionar' ||
      l == 'escolher' ||
      l.startsWith('escolher ');
  final segmentosCard = <List<String>>[];
  var segmentoAtual = <String>[];
  for (final t in textos) {
    segmentoAtual.add(t);
    if (ehBotaoCard(_norm(t))) {
      segmentosCard.add(segmentoAtual);
      segmentoAtual = <String>[];
    }
  }
  if (segmentoAtual.isNotEmpty) segmentosCard.add(segmentoAtual);
  bool segmentoTemValor(List<String> seg) => seg.any(
    (t) =>
        RegExp(r'r\$\s*\d').hasMatch(_norm(t)) &&
        !_norm(t).contains('/km') &&
        !_norm(t).contains('por km') &&
        // Três valores no card (imagem feedback 13): taxa de
        // espera é parcela nomeada, nunca valor do segmento.
        !_norm(t).contains('por espera') &&
        !_norm(t).contains('de espera'),
  );
  final segmentosComValor = segmentosCard.where(segmentoTemValor).toList();
  final multiplosCards = segmentosComValor.length >= 2;
  final textosCard = multiplosCards ? segmentosComValor.first : textos;
  final linhasCard = textosCard.map(_norm).where((l) => l.isNotEmpty).toList();
  final categoriaCard = _categoriaDaTela(linhasCard, app);
  final temValorCard = linhas.any(
    (l) =>
        // Valor + R$/km na mesma linha ainda é valor do card;
        // só R$/km sozinho não é.
        !(l.contains('/km') &&
            RegExp(r'r\$\s*[\d.,]+\s*/km').hasMatch(l) &&
            RegExp(r'r\$').allMatches(l).length < 2) &&
        !l.contains('por km') &&
        !l.contains('/min') &&
        !l.contains('por min') &&
        !l.contains('por espera') &&
        !l.contains('de espera') &&
        !l.contains('taxa') &&
        !l.contains('garantid') &&
        !l.contains('campanha') &&
        !l.contains('promocao') &&
        RegExp(r'r\$\s*\d').hasMatch(l) &&
        !RegExp(r'\+\s*r\$').hasMatch(l),
  );
  final temMinKm =
      linhas.any(
        (l) =>
            RegExp(
              r'\d+\s*min(?:utos?)?(?:\d+s|\b).*\d+(?:[.,]\d+)?\s*km\b',
            ).hasMatch(l) ||
            RegExp(
              r'\d+(?:[.,]\d+)?\s*km\b.*\d+\s*min(?:utos?)?(?:\d+s|\b)',
            ).hasMatch(l),
      ) ||
      (linhas.any(
            (l) => RegExp(r'\d+\s*min(?:utos?)?(?:\d+s|\b)').hasMatch(l),
          ) &&
          linhas.any((l) => RegExp(r'\d+(?:[.,]\d+)?\s*km\b').hasMatch(l)));
  final temReaisKm = linhas.any(
    (l) => (l.contains('/km') || l.contains('por km')) && l.contains('r\$'),
  );
  final padroesMinKm = linhas.fold<int>(
    0,
    (n, l) =>
        n +
        RegExp(
          r'\d+\s*min\b[^0-9]*\d+(?:[.,]\d+)?\s*km\b',
        ).allMatches(l).length,
  );
  final card99SemBotao =
      temValorCard &&
      linhas.any((l) => l.contains('por km') && l.contains('r\$')) &&
      (padroesMinKm >= 2 || temMinKm);
  // v66 (feedback 26/12 13:58): o topo das telas Uber de
  // embarque/andamento mostra o TOTAL DO DIA (R$ 53,28) junto
  // de min/km da navegação — "Encontro com", "Aguardando o
  // usuário" (com "o"!), "Destino de" e "Solicitações
  // pausadas" viravam card exclusiva com o total como valor,
  // aplicado a três registros. Aceite/andamento nunca é
  // oferta, e candidato sem botão exige discriminador de
  // card (selo Exclusivo/Radar, R$/km, agendada ou o padrão
  // colado "N min (M km)") — valor+min+km soltos são o
  // cabeçalho de ganhos + navegação, não card.
  final sinalAceiteOuFim =
      _contem(linhas, [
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
        'voce ganhou',
        'como foi a viagem',
        'solicitacoes pausadas',
        'interromper novas solicitacoes',
      ]) ||
      linhas.any((l) => l.startsWith('destino de '));
  final temPadraoMinKmColado = linhas.any(
    (l) => RegExp(r'\d+\s*min\b[^0-9]*\(?\d+(?:[.,]\d+)?\s*km\b').hasMatch(l),
  );
  final temDiscriminadorCard =
      temAceitar ||
      temSelecionar ||
      temReaisKm ||
      sinalAgendada ||
      temPadraoMinKmColado ||
      _contem(linhas, [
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
      ]);
  final candidatoSemPortao =
      temValorCard && temMinKm && temDiscriminadorCard && !sinalAceiteOuFim;
  // v64: tela de aceite repete o card; sinal forte de
  // aceite/embarque vence oferta.
  final temAceiteForteTela =
      _contem(linhas, [
        'corrida aceita',
        'viagem aceita',
        'embarcando passageiro',
        'encontro com',
        'aguardando usuario',
        'aguardando o usuario',
        'aguardando passageiro',
        'aguardando o passageiro',
        'solicitacoes pausadas',
        'interromper novas solicitacoes',
      ]) ||
      linhas.any((l) => l.startsWith('destino de '));
  final ehCard =
      !encerradaForte &&
      !cancelamento &&
      !temAceiteForteTela &&
      (candidatoSemPortao ||
          card99SemBotao ||
          (temAceitar && temRecusar) ||
          (temAceitar &&
              (temValorCard ||
                  temMinKm ||
                  temReaisKm ||
                  categoriaCard.isNotEmpty)) ||
          temSelecionar ||
          (sinalAgendada && temAceitar) ||
          _contem(linhas, [
            'nova solicitacao',
            'solicitacao de corrida',
            'viagem encontrada',
            'corrida encontrada',
            'radar de viagens',
            'opcoes de corridas',
            'toque para selecionar',
            'lista de corridas sem texto',
            'card uber sem texto exposto',
            'valor lido da tela',
          ]));
  // Integridade v90: 'exclusiva' só com PROVA positiva —
  // selo Exclusivo como linha própria, sem
  // Selecionar/Escolher, sem marcador de
  // lista/radar e sem segundo card na tela. "Exclusivo" solto
  // em banner, Aceitar repetido ou lista que perdeu o
  // Escolher no OCR não prova oferta única e nunca dispensa
  // margem. Vários valores candidatos derrubam a prova mais
  // abaixo, quando os candidatos são conhecidos.
  final seloExclusivo = linhas.any(
    (l) =>
        l == 'exclusivo' ||
        l == 'exclusiva' ||
        l == 'oferta exclusiva' ||
        l == 'corrida exclusiva' ||
        l == 'viagem exclusiva',
  );
  final botoesAceitar = linhas.where(ehBotaoCard).length;
  // Reauditoria 2 item 2 + frente paralela: nem um Aceitar
  // sozinho (lista que perdeu o Escolher tem a mesma forma)
  // nem selo isolado (banner/campanha) provam oferta única.
  // Prova é a conjunção: selo Exclusivo + exatamente um CTA
  // Aceitar + valor + tempo/km, sem lista/radar/segundo card.
  // Olhos separados: selo Exclusivo é vocabulário do olho
  // Uber. Na 99, "exclusivo" em banner não prova oferta
  // única nem dispensa margem no casamento.
  var exclusivaProvada =
      app == 'Uber' &&
      ehCard &&
      !sinalAgendada &&
      !temSelecionar &&
      !marcadorListaRadar &&
      !multiplosCards &&
      seloExclusivo &&
      temAceitar &&
      botoesAceitar == 1 &&
      temValorCard &&
      temMinKm;
  var tipoOferta = !ehCard
      ? ''
      : sinalAgendada
      ? 'agendada'
      : (temSelecionarRadar || (app == 'Uber' && marcadorListaRadar))
      ? 'radar'
      : (temEscolherLista || (app == '99' && marcadorListaRadar))
      ? 'lista'
      : _contem(linhas, ['card uber sem texto exposto'])
      ? 'estrutural'
      : exclusivaProvada
      ? 'exclusiva'
      : 'desconhecida';
  final cardSemTexto =
      !lidoDaTela &&
      _contem(linhas, [
        'lista de corridas sem texto',
        'card uber sem texto exposto',
      ]);
  final categoria = categoriaCard;
  final encerrada = _contem(linhas, [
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
  ]);
  final andamentoForte =
      _contem(linhas, [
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
      ]) ||
      linhas.any((l) => l.startsWith('destino de ')) ||
      linhas.any((l) => l == 'finalizar' || l == 'encerrar');
  final andamentoFraco =
      !andamentoForte &&
      _contem(linhas, [
        'km/h',
        'a gravacao inicia',
        'pode gravar por seguranca',
        'gravacao por seguranca',
      ]);
  final andamento = andamentoForte || andamentoFraco;
  final aceita =
      agendadaAceita ||
      agendadaCancelada ||
      _contem(linhas, [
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
        'solicitacoes pausadas',
        'interromper novas solicitacoes',
        'encontro com',
      ]) ||
      linhas.any(
        (l) =>
            l == 'iniciar' ||
            l.startsWith('iniciar uber') ||
            l.startsWith('iniciar comfort') ||
            l.startsWith('iniciar 99'),
      );
  final ehEmbarque =
      _contem(linhas, [
        'embarcando passageiro',
        'encontro com',
        'chegue antes de',
        'aguardando passageiro',
        'aguardando usuario',
      ]) ||
      linhas.any((l) => l == 'cheguei' || l.startsWith('cheguei '));
  final aceiteForte = _contem(linhas, ['corrida aceita', 'viagem aceita']);
  if (!ehCard &&
      !encerrada &&
      !andamento &&
      !aceita &&
      !ehEmbarque &&
      !cancelamento) {
    return null;
  }
  final fase = encerradaForte || cancelamento
      ? FaseCorrida.encerrada
      : ehCard
      ? FaseCorrida.oferta
      : encerrada
      ? FaseCorrida.encerrada
      : andamento && !ehEmbarque
      ? FaseCorrida.andamento
      : FaseCorrida.aceita;
  final reValor = RegExp(
    r'r\$\s*(\d{1,3}(?:\.\d{3})+(?:,\d{2})?|\d+,\d{2}|\d+\.\d{2}|\d+)',
  );
  double valorRotulado = 0, valorMaior = 0, valorRotuladoCorrida = 0;
  final candidatos = <double>[];
  for (var i = 0; i < linhas.length; i++) {
    final l = linhas[i];
    final permiteTaxaCancelamento =
        (agendadaCancelada || cancelamento) &&
        l.contains('taxa de cancelamento');
    // Card: exclusao so-card (voce ganhou/ultima viagem/
    // seus ganhos) ligada; encerrada: exclusao comum, para
    // o valor final da secao continuar legivel.
    final linhaExcluida = ehCard
        ? MotorV3Regras.linhaExcluidaCardOferta(l)
        : MotorV3Regras.linhaValorExcluida(l);
    if (linhaExcluida && !permiteTaxaCancelamento) {
      continue;
    }
    if (_contem([l], ['taxa', 'deslocamento']) && !permiteTaxaCancelamento) {
      // Ainda permite valor principal se a linha tiver separador
      // com token-level exclusion abaixo — mas pula quando não
      // houver múltiplos valores ou for só taxa/deslocamento.
      if (!l.contains('•') && !l.contains('·') && !l.contains('|')) {
        continue;
      }
    }
    for (final m in reValor.allMatches(textos[i].toLowerCase())) {
      if (MotorV3Regras.tokenValorExcluido(textos[i], m.start, m.end) &&
          !permiteTaxaCancelamento) {
        continue;
      }
      final v = parseNum(m.group(1)!);
      if (v <= 0 || v > MotorV3Regras.valorMaxEncerrada) continue;
      // Teto de card (valorMaxCard) NAO apaga candidato na
      // extracao: R$ 1.234 milhar com km/tempo e valor lido
      // que nasce implausivel/conferir (plausibilidade
      // abaixo), fora do bruto e editavel — apagar virava
      // valor 0 e perdia a leitura (CI 51b351b).
      if (v > valorMaior) valorMaior = v;
      if (ehCard && !candidatos.any((c) => (c - v).abs() < 0.01)) {
        candidatos.add(v);
      }
      if (_contem(
        [l],
        [
          'ganho',
          'valor',
          'receb',
          'total',
          'tarifa',
          'preco',
          'pagamento',
          'corrida',
          'viagem',
        ],
      )) {
        if (v > valorRotulado) valorRotulado = v;
      }
      // v66: rotulo especifico da corrida ("Ganho estimado
      // R$ X") e valor da corrida mesmo em aceita; R$ solto
      // no cabecalho e total do dia.
      if (_contem(
        [l],
        [
          'ganho estimado',
          'valor estimado',
          'ganhos da viagem',
          'ganhos da corrida',
          'valor da corrida',
          'valor da viagem',
        ],
      )) {
        if (v > valorRotuladoCorrida) valorRotuladoCorrida = v;
      }
    }
    if (!l.contains('r\$') &&
        !l.contains('km') &&
        !l.contains('min') &&
        _contem(
          [l],
          ['ganho', 'valor', 'receb', 'total', 'tarifa', 'preco', 'pagamento'],
        )) {
      for (final m in RegExp(r'(\d{1,4},\d{2})\b').allMatches(l)) {
        final v = parseNum(m.group(1)!);
        if (v > 0 && v <= 2000 && v > valorRotulado) valorRotulado = v;
      }
    }
  }
  // Feedback 30/12 (Harley, Uber): componente antes do total
  // rotulado ("Ganho estimado R$ 18,20" depois de um R$ 11,30
  // de parcela) fazia o app apurar menos que a Uber — o
  // primeiro candidato vencia o rótulo específico da corrida.
  // Rótulo específico vence; candidatos ficam para a marca
  // de conferir (ambiguidade não some, valor é o do rótulo).
  var valor = valorRotuladoCorrida > 0
      ? valorRotuladoCorrida
      : ehCard && candidatos.length > 1
      ? candidatos.first
      : (valorRotulado > 0 ? valorRotulado : valorMaior);
  // v64 (dump 26/12 10:30): mesma tela trocou R$ 12,22 por
  // R$ 25,61 (total do dia) em 1 s. Valor final so de secao
  // ultima viagem/ultima corrida/voce ganhou; secao de
  // ganhos/total/hoje/semana/resumo rejeita. Encerrada sem
  // rotulo forte nao fornece valor final.
  if (fase == FaseCorrida.encerrada) {
    var valorSecao = 0.0;
    // Feedback 30/12 (Harley, Uber): detalhe da última viagem
    // lista parcela antes do total ("Tarifa R$ 11,30" /
    // "Total da viagem R$ 18,20") e o primeiro R$ da seção
    // vencia — app apurava menos que a Uber. Varre a seção
    // inteira: total/ganho rotulado vence parcela; sem
    // rótulo, fica o primeiro valor (comportamento v64).
    var valorSecaoRotulado = 0.0;
    var secaoForte = false;
    for (var i = 0; i < linhas.length; i++) {
      final l = linhas[i];
      if (_contem(
        [l],
        [
          'ultima viagem',
          'ultima corrida',
          'voce ganhou',
          'ganhos da viagem',
          'ganhos da corrida',
          'total da viagem',
        ],
      )) {
        secaoForte = true;
      } else if (_contem(
        [l],
        [
          'ganhos do dia',
          'total do dia',
          'ganhos de hoje',
          'total de hoje',
          'ganhos hoje',
          'seus ganhos',
          'atualizando ganhos',
          'viagens concluidas',
        ],
      )) {
        secaoForte = false;
      }
      if (!secaoForte) continue;
      var m = reValor.firstMatch(textos[i].toLowerCase());
      m ??= RegExp(r'(\d{1,4},\d{2})\b').firstMatch(l);
      if (m == null) continue;
      if (MotorV3Regras.tokenValorExcluido(textos[i], m.start, m.end)) {
        continue;
      }
      final v = parseNum(m.group(1)!);
      if (v <= 0 || v > 2000) continue;
      if (valorSecao == 0) valorSecao = v;
      if (_contem(
        [l],
        [
          'total da viagem',
          'total da corrida',
          'voce ganhou',
          'ganhos da viagem',
          'ganhos da corrida',
          'valor da viagem',
          'valor da corrida',
        ],
      )) {
        valorSecaoRotulado = v;
      }
    }
    valor = valorSecaoRotulado > 0 ? valorSecaoRotulado : valorSecao;
    // Marcus 30/12 12:06: seção com km+tempo NÃO confirma
    // sozinha. Final maior que o card só confirma com excesso
    // de tempo/km provado contra o card (leitura_filas);
    // sem excesso, reajuste a confirmar fora do bruto.
  }
  // v66: em aceite/embarque/andamento o R$ da tela é o total
  // do dia no cabeçalho, nunca o valor da corrida (o valor
  // mora no card candidato ou na tela final). Zerado aqui,
  // ele não entra no registro nem no casamento de candidatos.
  // Agendada aceita mantém (valor no botão "Aceitar • R$").
  if (!ehCard &&
      !agendadaAceita &&
      !agendadaCancelada &&
      fase != FaseCorrida.encerrada) {
    valor = valorRotuladoCorrida;
    candidatos.clear();
  }

  // 30/12: no cancelamento/no-show o único ganho real é a
  // taxa rotulada; qualquer outro R$ da tela (valor do card,
  // total do dia) é descartado. Sem taxa vista, valor 0 —
  // nunca inventar nem manter o integral do card.
  if (cancelamento) {
    var taxa = 0.0;
    for (var i = 0; i < linhas.length; i++) {
      if (!linhas[i].contains('taxa de cancelamento')) continue;
      final m = reValor.firstMatch(textos[i].toLowerCase());
      if (m == null) continue;
      final v = parseNum(m.group(1)!);
      if (v > 0 && v <= 2000) taxa = v;
    }
    valor = taxa;
    candidatos.clear();
  }

  // Km e tempo com contexto; sem contexto, ordem da tela.
  final reKm = RegExp(r'([\d]+(?:[.,]\d+)?)\s*km\b');
  final reMin = RegExp(r'([\d]+)\s*min(?:utos?)?\b');
  double kmIda = 0, kmDestino = 0;
  int tempo = 0, tempoIda = 0;
  // (valor, pareado com tempo/km na mesma linha do card)
  final kmsSemContexto = <(double, bool, int)>[];
  final temposSemContexto = <(int, bool, int)>[];
  for (var i = 0; i < linhasCard.length; i++) {
    final l = linhasCard[i];
    // Sem 'ida' solto: "corrida" contém "ida" e roubaria o km.
    final ehIda = _contem(
      [l],
      [
        'passageiro',
        'embarque',
        'coleta',
        'buscar',
        'km de ida',
        'ate o passageiro',
      ],
    );
    final ehDestino = _contem(
      [l],
      ['destino', 'viagem', 'corrida', 'entrega', 'total', 'distancia'],
    );
    // v19: distância curta em metros ("850 m até o passageiro").
    final kmsLinha = <double>[
      // v27: "32 km/h" é velocidade, não distância da corrida.
      for (final m in reKm.allMatches(l))
        if (!l.substring(m.end).startsWith('/h')) parseNum(m.group(1)!),
      // "504 m" no card da 99 (deslocamento em metros); o 'm'
      // de "1h18m" é minuto de duração, não metro.
      for (final m in RegExp(r'(\d{2,4})\s*m\b').allMatches(l))
        if (m.start == 0 || l[m.start - 1] != 'h') parseNum(m.group(1)!) / 1000,
    ];
    for (final km in kmsLinha) {
      if (km <= 0 || km > 500) continue;
      if (ehIda && kmIda == 0) {
        kmIda = km;
      } else if (ehDestino && kmDestino == 0) {
        kmDestino = km;
      } else {
        kmsSemContexto.add((km, reMin.hasMatch(l) || l.contains('r\$'), i));
      }
    }
    // "Duração 1h18m" / "41m39s" da tela de detalhes.
    final duracaoLinha = _contem([l], ['duracao']);
    final temposLinha = <int>[
      for (final m in RegExp(r'(\d+)h\s*(\d+)m').allMatches(l))
        (int.tryParse(m.group(1)!) ?? 0) * 60 +
            (int.tryParse(m.group(2)!) ?? 0),
      if (!RegExp(r'\d+h\s*\d+m').hasMatch(l))
        for (final m in RegExp(r'(\d+)m(?:in)?\s*\d+s').allMatches(l))
          int.tryParse(m.group(1)!) ?? 0,
      for (final m in reMin.allMatches(l)) int.tryParse(m.group(1)!) ?? 0,
    ];
    for (final min in temposLinha) {
      if (min <= 0 || min > 600) continue;
      if ((ehDestino || duracaoLinha) && tempo == 0) {
        tempo = min;
      } else if (ehIda && tempoIda == 0) {
        tempoIda = min;
      } else if (!ehIda) {
        temposSemContexto.add((min, kmsLinha.isNotEmpty, i));
      }
    }
  }
  // 30/12 (bloqueador GPT): posicao sozinha nao decide dono,
  // nem com exatamente dois valores. Contexto semantico
  // suficiente = estrutura do card: pares km+tempo na mesma
  // linha (ida e viagem na oferta/aceite; par unico no
  // fechamento). Fora disso, campo pendente e ambiguo.
  bool adjacente(int a, int b) => (a - b).abs() <= 1;
  final locaisNaTela = textosCard.where((x) => _extrairLocal(x) != null).length;
  final paresAlternados =
      kmsSemContexto.length == 2 &&
      temposSemContexto.length == 2 &&
      adjacente(kmsSemContexto[0].$3, temposSemContexto[0].$3) &&
      adjacente(kmsSemContexto[1].$3, temposSemContexto[1].$3) &&
      kmsSemContexto[0].$3 < kmsSemContexto[1].$3 &&
      locaisNaTela >= 2;
  final parOferta =
      (fase == FaseCorrida.oferta || fase == FaseCorrida.aceita) &&
      kmsSemContexto.length == 2 &&
      temposSemContexto.length == 2 &&
      ((kmsSemContexto.every((k) => k.$2) &&
              temposSemContexto.every((x) => x.$2)) ||
          paresAlternados);
  final parUnico =
      kmsSemContexto.length == 1 &&
      temposSemContexto.length == 1 &&
      adjacente(kmsSemContexto.first.$3, temposSemContexto.first.$3);
  // Km unico composto com valor/categoria na mesma linha
  // (no real Uber) e tempo final unico na tela encerrada
  // tambem tem contexto semantico suficiente.
  final kmCompostoUnico =
      kmsSemContexto.length == 1 &&
      temposSemContexto.isEmpty &&
      kmsSemContexto.first.$2 &&
      valor > 0;
  final tempoFinalUnico =
      kmsSemContexto.isEmpty &&
      temposSemContexto.length == 1 &&
      fase == FaseCorrida.encerrada;
  final parFechamento = parUnico || kmCompostoUnico || tempoFinalUnico;
  var extracaoAmbigua =
      multiplosCards ||
      (ehCard && candidatos.length > 1) ||
      ((kmsSemContexto.isNotEmpty || temposSemContexto.isNotEmpty) &&
          !parOferta &&
          !parFechamento);
  if (parOferta) {
    if (kmIda == 0) kmIda = kmsSemContexto.first.$1;
    if (kmDestino == 0) kmDestino = kmsSemContexto[1].$1;
  } else if (parFechamento && kmsSemContexto.isNotEmpty) {
    final sinalDestino = _contem(linhas, ['destino de', 'destino:']);
    if (fase == FaseCorrida.aceita && !sinalDestino) {
      if (kmIda == 0) kmIda = kmsSemContexto.first.$1;
    } else if (kmDestino == 0) {
      kmDestino = kmsSemContexto.first.$1;
    }
  }
  // v44 plausibilidade do OCR: dígito errado (6x8, vírgula
  // perdida) não vira valor. Fora da faixa sã = valor pendente
  // editável, nunca inventado. Árvore não passa por aqui.
  // v64: km absurdo cai antes da plausibilidade do valor
  // OCR — derrubar o valor por km contaminado zerava o
  // candidato e o contador de valor no aceite.
  final tempoPrePlaus = tempo > 0
      ? tempo
      : ((temposSemContexto.isEmpty || extracaoAmbigua)
            ? 0
            : temposSemContexto
                  .map((x) => x.$1)
                  .reduce((a, b) => a > b ? a : b));
  if (tempoPrePlaus > 0 &&
      kmIda + kmDestino > 0 &&
      (kmIda + kmDestino) / (tempoPrePlaus / 60) > 120) {
    kmIda = 0;
    kmDestino = 0;
  }
  if (lidoDaTela) {
    if (kmIda > 300) kmIda = 0;
    if (kmDestino > 300) kmDestino = 0;
    if (tempo > 360) tempo = 0;
    final kmTotalOcr = kmIda + kmDestino;
    // Valor alto sem km não tem base de plausibilidade: mantém
    // como pendente em vez de transformar total/erro de OCR em ganho.
    // Com km, aceita faixa maior desde que o R$/km seja plausível.
    bool valorSao(double v) =>
        v >= 3 &&
        v <= 2000 &&
        (kmTotalOcr > 0
            ? (v / kmTotalOcr >= 0.4 && v / kmTotalOcr <= 25)
            : v <= 300);
    // v60: banner de campanha na mesma tela (lista 99 com
    // "garantidos" no topo) — valor redondo alto sem centavos
    // é a meta da promoção, não card, mesmo quando o rótulo
    // veio em outra linha do OCR. Card real da lista fica.
    if (_contem(linhas, ['garantid', 'campanha', 'promocao'])) {
      candidatos.removeWhere(
        (c) => c >= 50 && (c - c.roundToDouble()).abs() < 0.001,
      );
      if (!candidatos.any((c) => (c - valor).abs() < 0.01)) {
        valor = candidatos.isEmpty ? 0 : candidatos.first;
      }
    }
    candidatos.removeWhere((c) => !valorSao(c));
    if (candidatos.isEmpty) {
      valor = 0;
    } else if (!valorSao(valor)) {
      valor = candidatos.first;
    } else if (candidatos.length > 1 && valorRotuladoCorrida == 0) {
      // Sem rótulo específico, provisório é o primeiro (v44);
      // com rótulo, o total rotulado fica (feedback 30/12).
      valor = candidatos.first;
    }
  }
  if (tempo == 0 &&
      (parOferta || parFechamento) &&
      temposSemContexto.isNotEmpty) {
    tempo = parOferta ? temposSemContexto[1].$1 : temposSemContexto.first.$1;
  }
  // v60 (desenho do Marcus): registro nasce no card com
  // valor + km dos dois trechos + tempo total (ida +
  // viagem); andamento só confirma/complementa. Sem
  // contexto, o primeiro tempo é a ida e o maior, a viagem.
  if (tempoIda == 0 && parOferta) {
    tempoIda = temposSemContexto.first.$1;
  }

  if (lidoDaTela && tempo > 360) tempo = 0;
  // v64 (feedback 26/12): km contaminado 103,5 km/9 min —
  // km/tempo sem dono, somados de candidatos/agendada
  // diferentes. Com mais de um valor candidato ou mistura
  // com agendada, km/tempo da tela nao tem dono: zeram
  // (provisorio) ate o candidato casado fornecer os seus.
  // Km/tempo da tela antes do zeramento sem-dono: a
  // plausibilidade valor×km/tempo precisa deles mesmo
  // quando o dono do km é ambíguo (total absurdo + são).
  final plausKmTela = kmIda + kmDestino;
  final plausTempoTela = tempo + tempoIda;
  if (ehCard && (candidatos.length > 1 || sinalAgendada)) {
    // Agendada sozinha mantem os seus; mistura e que contamina.
    // Segmento delimitado mantém km/tempo do primeiro card
    // (dono provado, marcado ambíguo pelo segundo valor).
    if (!multiplosCards && !(sinalAgendada && candidatos.length <= 1)) {
      kmIda = 0;
      kmDestino = 0;
      tempo = 0;
      tempoIda = 0;
    }
  }
  // Plausibilidade km x tempo: velocidade media absurda
  // (>120 km/h) derruba o KM, nunca o valor — valor OCR
  // com km contaminado era zerado e o contador ficava 0.
  final plausTempoTotal = tempo + tempoIda;
  if (plausTempoTotal > 0 &&
      kmIda + kmDestino > 0 &&
      (kmIda + kmDestino) / (plausTempoTotal / 60) > 120) {
    kmIda = 0;
    kmDestino = 0;
  }

  // v20/v21: sinal de fase sozinho não basta — mas valor também
  // não é mais exigido (a Uber não mostra R$ durante a corrida).
  // Evidência aceita: valor real, OU km+tempo, OU categoria com
  // km/tempo, OU fase forte inequívoca ("Como foi a viagem?",
  // "Aguardando usuário", "Destino de [nome]"). Menu/notificação/
  // tendências continuam fora pelos bloqueios acima.
  // v64 discriminador pos-OCR tambem no Dart: R$ solto de
  // overlay alheio nao vira candidato.
  if (lidoDaTela &&
      ehCard &&
      valor > 0 &&
      !temMinKm &&
      !temReaisKm &&
      categoria.isEmpty &&
      !temAceitar &&
      !temSelecionar &&
      !_contem(linhas, ['opcoes de corridas', 'lista de corridas'])) {
    return null;
  }
  final faseForte =
      _contem(linhas, [
        'como foi a viagem', 'aguardando usuario',
        'ultima viagem', 'atualizando ganhos',
        // v27: "Corrida aceita" da 99 é inequívoca, mesmo sem
        // km/valor na mesma tela.
        'corrida aceita', 'viagem aceita',
        // v40: aceite/fim reais podem vir só com a frase e o
        // tempo (pós-corrida é só pra ver o tempo, Marcus) —
        // frase forte de fase é evidência suficiente.
        'a caminho do passageiro', 'a caminho do destino',
        'aguardando passageiro', 'passageiro a bordo',
        'corrida finalizada', 'viagem finalizada',
        'corrida concluida', 'viagem concluida',
        'corrida encerrada', 'viagem encerrada',
        'voce ganhou', 'em corrida',
        'embarcando passageiro', 'chegue antes de',
      ]) ||
      linhas.any((l) => l.startsWith('destino de '));
  final temEvidencia =
      andamentoFraco ||
      cardSemTexto ||
      // v44: card capturado sem valor reconhecido também é
      // pendente (valor editável), com aviso no log.
      (lidoDaTela && ehCard) ||
      ehEmbarque ||
      agendadaAceita ||
      agendadaCancelada ||
      // 30/12: desfecho de cancelamento/no-show é evidência
      // por si (tela pode vir sem valor/km/tempo).
      cancelamento ||
      (ehCard && (valor > 0 || (kmIda + kmDestino > 0 && tempo > 0))) ||
      (!ehCard && valor > 0) ||
      (kmIda + kmDestino > 0 && tempo > 0) ||
      (categoria.isNotEmpty && (kmIda + kmDestino > 0 || tempo > 0)) ||
      faseForte;
  if (!temEvidencia) return null;

  // Paradas: "2 paradas", "parada 1 de 2", "uma parada".
  var paradas = 0;
  for (final l in linhasCard) {
    if (l.contains('adicionar parada')) continue;
    final deTotal = RegExp(r'parada\s*\d+\s*de\s*(\d+)').firstMatch(l);
    if (deTotal != null) {
      final n = int.tryParse(deTotal.group(1)!) ?? 0;
      if (n > paradas) paradas = n;
      continue;
    }
    final qtd = RegExp(r'(\d+)\s*paradas?\b').firstMatch(l);
    if (qtd != null) {
      final n = int.tryParse(qtd.group(1)!) ?? 0;
      if (n > paradas && n <= 10) paradas = n;
    } else if (l.contains('uma parada') && paradas == 0) {
      paradas = 1;
    }
  }

  // Locais (só bairro/cidade/UF). "Parada:" rotulada é bairro
  // de parada (localização opt-in), nunca embarque/destino.
  final locais = <_Local>[];
  final bairrosParadas = <String>[];
  _Local? embarqueRotulado, destinoRotulado;
  for (final t in textosCard) {
    final local = _extrairLocal(t);
    if (local == null) continue;
    final l = _norm(t);
    if (l.startsWith('parada:')) {
      final texto =
          '${local.bairro}'
          '${local.cidade.isEmpty ? '' : ', ${local.cidade}'}'
          '${local.uf.isEmpty ? '' : ' - ${local.uf}'}';
      if (!bairrosParadas.contains(texto) && bairrosParadas.length < 10) {
        bairrosParadas.add(texto);
      }
    } else if (l.startsWith('embarque') || l.startsWith('coleta')) {
      embarqueRotulado ??= local;
    } else if (l.startsWith('destino') || l.startsWith('entrega')) {
      destinoRotulado ??= local;
    } else if (!locais.any(
      (e) => e.bairro == local.bairro && e.cidade == local.cidade,
    )) {
      locais.add(local);
    }
  }
  final faseInicial = fase == FaseCorrida.aceita || fase == FaseCorrida.oferta;
  final embarque =
      embarqueRotulado ??
      (locais.isNotEmpty && faseInicial ? locais.first : null);
  // Local sem rótulo único: na fase inicial é o embarque do
  // card, salvo se o embarque já veio rotulado (localização) e
  // o local sem rótulo é outro — aí ele é o destino do card.
  final localUnicoEhDestino =
      locais.length == 1 &&
      (!faseInicial ||
          (embarqueRotulado != null &&
              (locais.first.bairro != embarqueRotulado.bairro ||
                  locais.first.cidade != embarqueRotulado.cidade)));
  final destino =
      destinoRotulado ??
      (locais.length > 1
          ? locais.last
          : (localUnicoEhDestino ? locais.first : null));

  // Horário do embarque agendado: data explícita, amanhã
  // HH:MM, ou HH:MM solto (hoje; passou >1h, amanhã).
  // "Fique online até" é último recurso.
  var horarioAgendadoMs = 0;
  if (sinalAgendada) {
    final base = quando ?? DateTime.now();
    DateTime? achado;
    for (final l in linhas) {
      final dm = RegExp(
        r'(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?[^0-9]*(\d{1,2}):(\d{2})',
      ).firstMatch(l);
      if (dm != null) {
        var ano = dm.group(3) == null ? base.year : int.parse(dm.group(3)!);
        if (ano < 100) ano += 2000;
        achado = DateTime(
          ano,
          int.parse(dm.group(2)!),
          int.parse(dm.group(1)!),
          int.parse(dm.group(4)!),
          int.parse(dm.group(5)!),
        );
        break;
      }
      final am = RegExp(r'amanha[^0-9]*(\d{1,2}):(\d{2})').firstMatch(l);
      if (am != null) {
        final d = base.add(const Duration(days: 1));
        achado = DateTime(
          d.year,
          d.month,
          d.day,
          int.parse(am.group(1)!),
          int.parse(am.group(2)!),
        );
        break;
      }
    }
    if (achado == null) {
      for (final l in linhas) {
        if (l.contains('fique online')) continue;
        final hm = RegExp(r'\b(\d{1,2}):(\d{2})\b').firstMatch(l);
        if (hm == null) continue;
        var cand = DateTime(
          base.year,
          base.month,
          base.day,
          int.parse(hm.group(1)!),
          int.parse(hm.group(2)!),
        );
        if (cand.isBefore(base.subtract(const Duration(hours: 1)))) {
          cand = cand.add(const Duration(days: 1));
        }
        achado = cand;
        break;
      }
    }
    if (achado == null) {
      for (final l in linhas) {
        final hm = RegExp(
          r'fique online ate\s*(\d{1,2}):(\d{2})',
        ).firstMatch(l);
        if (hm == null) continue;
        var cand = DateTime(
          base.year,
          base.month,
          base.day,
          int.parse(hm.group(1)!),
          int.parse(hm.group(2)!),
        );
        if (cand.isBefore(base.subtract(const Duration(hours: 1)))) {
          cand = cand.add(const Duration(days: 1));
        }
        achado = cand;
        break;
      }
    }
    horarioAgendadoMs = achado?.millisecondsSinceEpoch ?? 0;
  }

  // Nota/selos: comparacao candidato x aceite, descarte
  // depois (nunca registro/log/banco/nuvem).
  var notaPassageiro = 0.0;
  var viagensPassageiro = 0;
  for (final t in textosCard) {
    final m = RegExp(
      r'(?:★|nota)\s*(\d[.,]\d{1,2})(?:\s*\((\d+)\))?',
      caseSensitive: false,
    ).firstMatch(t);
    final m2 = m ?? RegExp(r'^(\d[.,]\d)\s*[·•]').firstMatch(t.trim());
    if (m2 == null) continue;
    final v = parseNum(m2.group(1)!);
    if (v >= 1 && v <= 5) {
      notaPassageiro = v;
      if (m != null && m.group(2) != null) {
        viagensPassageiro = int.tryParse(m.group(2)!) ?? 0;
      }
      break;
    }
  }
  final passageiroVerificado = _contem(linhasCard, ['verificado']);
  if (ehCard && candidatos.length > 1) {
    exclusivaProvada = false;
    if (tipoOferta == 'exclusiva') tipoOferta = 'desconhecida';
  }
  // Vários valores num segmento só (lista): categoria,
  // bairros e nota não têm dono provado — fora da identidade.
  final semDono = ehCard && candidatos.length > 1 && !multiplosCards;
  // Plausibilidade valor×km/tempo para TODA fonte (árvore e
  // OCR): R$ 370,51 em 0,5 km/2 min (Harley v90) passava
  // porque a trava só rodava no OCR. Absurdo não some nem
  // confirma: marca implausível/conferir, fora do bruto,
  // editável. Havendo candidato são na mesma tela, ele
  // vence o absurdo (total do dia) e a ambiguidade fica.
  var valorImplausivel = false;
  final kmTotalPlaus = kmIda + kmDestino > 0 ? kmIda + kmDestino : plausKmTela;
  final tempoPlausTotal = tempo + tempoIda > 0
      ? tempo + tempoIda
      : plausTempoTela;
  bool plausivel(double v) =>
      v > 0 &&
      v <= MotorV3Regras.valorMaxCard &&
      (kmTotalPlaus <= 0 ||
          (v / kmTotalPlaus >= 0.4 && v / kmTotalPlaus <= 25)) &&
      (tempoPlausTotal <= 0 || v / tempoPlausTotal <= 15);
  if (valor > 0 && !plausivel(valor)) {
    final sao = candidatos.where(plausivel).toList();
    if (sao.isNotEmpty && fase == FaseCorrida.oferta) {
      valor = sao.first;
      extracaoAmbigua = true;
    } else {
      valorImplausivel = true;
      extracaoAmbigua = true;
    }
  }
  // Item 8: vários cards delimitados viram leituras
  // segmentadas independentes; a principal não herda campo
  // do primeiro segmento.
  final cardsSegmentados = <LeituraTela>[];
  if (multiplosCards && fase == FaseCorrida.oferta) {
    for (var i = 0; i < segmentosComValor.length; i++) {
      final seg = interpretarTela(
        pacote,
        [if (lidoDaTela) 'Valor lido da tela', ...segmentosComValor[i]],
        quando: quando,
        captureId: captureId.isEmpty ? '' : '$captureId-seg${i + 1}',
        origemIdentidade: origemIdentidade,
      );
      if (seg != null && seg.fase == FaseCorrida.oferta) {
        cardsSegmentados.add(seg);
      }
    }
  }
  final segmentado = cardsSegmentados.length >= 2;
  return LeituraTela(
    app: app,
    fase: fase,
    fraca: andamentoFraco && !encerrada && !aceita,
    categoria: semDono || segmentado ? '' : categoria,
    valor: segmentado ? 0 : valor,
    kmIda: segmentado ? 0 : kmIda,
    kmDestino: segmentado ? 0 : kmDestino,
    tempoMin: segmentado ? 0 : tempo,
    tempoIdaMin: segmentado ? 0 : tempoIda,
    paradas: paradas < bairrosParadas.length ? bairrosParadas.length : paradas,
    bairroEmbarque: semDono || segmentado ? '' : (embarque?.bairro ?? ''),
    cidadeEmbarque: semDono || segmentado ? '' : (embarque?.cidade ?? ''),
    ufEmbarque: semDono || segmentado ? '' : (embarque?.uf ?? ''),
    bairroDestino: semDono || segmentado ? '' : (destino?.bairro ?? ''),
    cidadeDestino: semDono || segmentado ? '' : (destino?.cidade ?? ''),
    ufDestino: semDono || segmentado ? '' : (destino?.uf ?? ''),
    bairrosParadas: bairrosParadas,
    valoresCandidatos: ehCard ? candidatos : const [],
    embarque: ehEmbarque,
    aceiteForte: aceiteForte,
    cardSemTexto: cardSemTexto,
    lidoDaTela: lidoDaTela,
    tipoOferta: tipoOferta,
    exclusivaProvada: exclusivaProvada,
    captureId: captureId,
    origemIdentidade: origemIdentidade,
    agendada: sinalAgendada,
    agendadaAceita: agendadaAceita,
    agendadaCancelada: agendadaCancelada,
    cancelamento: cancelamento,
    encerradaConsulta:
        fase == FaseCorrida.encerrada &&
        !cancelamento &&
        _contem(linhas, [
          'ultima viagem',
          'ultima corrida',
          'seus ganhos',
          'atualizando ganhos',
        ]) &&
        !_contem(linhas, [
          'corrida finalizada',
          'viagem finalizada',
          'corrida concluida',
          'viagem concluida',
          'corrida encerrada',
          'viagem encerrada',
          'como foi a viagem',
          'voce ganhou',
        ]),
    horarioAgendadoMs: horarioAgendadoMs,
    notaPassageiro: semDono || segmentado ? 0 : notaPassageiro,
    viagensPassageiro: semDono || segmentado ? 0 : viagensPassageiro,
    passageiroVerificado: passageiroVerificado,
    valorFinalInequivoco:
        fase == FaseCorrida.encerrada &&
        _contem(linhas, [
          'voce ganhou',
          'ganhos da viagem',
          'ganhos da corrida',
          'total da viagem',
        ]),
    extracaoAmbigua: extracaoAmbigua,
    valorImplausivel: valorImplausivel,
    cardsSegmentados: cardsSegmentados,
  );
}

String _isoData(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String _hora(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
