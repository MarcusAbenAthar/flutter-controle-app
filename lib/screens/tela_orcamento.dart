part of 'telas.dart';

class TelaOrcamento extends StatefulWidget {
  final ControleRepository repo;
  final ValueNotifier<int>? versaoDados;
  const TelaOrcamento({super.key, required this.repo, this.versaoDados});

  @override
  State<TelaOrcamento> createState() => _TelaOrcamentoState();
}

class _TelaOrcamentoState extends State<TelaOrcamento> {
  final km = TextEditingController();
  final minutos = TextEditingController();
  final pedagios = TextEditingController();
  final pedagiosVolta = TextEditingController();
  final adicional = TextEditingController();
  final origem = TextEditingController();
  final destino = TextEditingController();

  /// Número da casa em campo separado, ao lado de cada
  /// endereço: entra na consulta, na geocodificação e no texto
  /// do cliente. Sugestão sem esse número guarda o digitado e
  /// avisa ponto aproximado (a coordenada é a da rua).
  final numeroOrigem = TextEditingController();
  final numeroDestino = TextEditingController();
  bool _origemAproximada = false;
  bool _destinoAproximada = false;

  /// Config salva antiga era "Carro próprio" (saiu das opções):
  /// o custo semanal dela foi mantido e o aviso explica, sem
  /// trocar por padrão silencioso.
  bool _migrouProprio = false;
  final custoSemana = TextEditingController();
  TipoCustoCarro tipoCusto = TipoCustoCarro.aluguel;
  final kmSemana = TextEditingController();
  final consumo = TextEditingController();
  final precoComb = TextEditingController();
  final valorMinuto = TextEditingController();

  SugestaoEndereco? origemSel;
  SugestaoEndereco? destinoSel;
  List<SugestaoEndereco> sugestoesOrigem = [];
  List<SugestaoEndereco> sugestoesDestino = [];

  /// Favoritos e recentes do motorista (locais, por conta):
  /// entram na busca de início e destino antes do mapa e
  /// selecionar não faz chamada de rede.
  final _lugaresStore = const LugaresOrcamentoStore();
  List<LugarOrcamento> _favoritos = [];
  List<LugarOrcamento> _recentes = [];
  List<({LugarOrcamento lugar, bool favorito})> _locaisOrigem = [];
  List<({LugarOrcamento lugar, bool favorito})> _locaisDestino = [];
  Timer? _timerOrigem;
  Timer? _timerDestino;
  int _seqOrigem = 0;
  int _seqDestino = 0;
  bool buscandoRota = false;

  /// v81: região do motorista (localização aproximada, só com
  /// permissão dele) como viés da busca — sem isso, homônimo de
  /// outra cidade vinha na frente (bug Manaus, Paulo 28/12).
  ({double lat, double lon})? _minhaRegiao;
  bool _temPermissaoRegiao = false;
  String msgRota = '';

  /// Aviso quando o nome buscado não casa com nenhum resultado
  /// (local provavelmente fora do mapa gratuito).
  String _avisoOrigem = '';
  String _avisoDestino = '';

  /// Pedágios detectados na rota escolhida (null = nenhuma rota
  /// conferida ainda).
  ResultadoPedagios? _pedagiosRota;

  /// Pedágios da volta, detectados na rota inversa (destino →
  /// origem, a mais rápida). Nunca é o dobro da ida: praça
  /// unidirecional (Paulínia A) não cobra no retorno.
  ResultadoPedagios? _pedagiosVoltaRota;

  /// "Pedágio ida e volta": ligado por padrão no particular
  /// (regra do Marcus: pedágio dos dois sentidos).
  bool _idaVolta = true;

  /// Alternativas da última busca, da mais rápida pra mais lenta,
  /// cada uma com seus pedágios. O motorista escolhe na hora;
  /// padrão pré-selecionado é a mais rápida (índice 0).
  List<({RotaResultado rota, ResultadoPedagios pedagios})> _alternativas = [];
  int _rotaEscolhida = 0;

  /// Texto que o app preencheu sozinho no campo Pedágios. Valor
  /// digitado pelo motorista é manual e nunca é sobrescrito.
  String _pedagioAutomatico = '';
  bool _pedagioManual = false;
  String _pedagioVoltaAutomatico = '';
  bool _pedagioVoltaManual = false;

  // Endereço mudou: KM/tempo e pedágio automático da rota anterior
  // saem da tela. Pedágio digitado manualmente fica.
  void _limparRotaAutomatica() {
    km.clear();
    minutos.clear();
    // Valor adicional é manual e nasce zerado em cada orçamento:
    // resto digitado de um orçamento anterior não entra no próximo
    // sem o motorista ver (print 25/12: adicional igual ao pedágio
    // era resto guardado pela tela, nunca cópia automática).
    adicional.clear();
    _pedagiosRota = null;
    _pedagiosVoltaRota = null;
    if (!_pedagioVoltaManual && pedagiosVolta.text == _pedagioVoltaAutomatico) {
      pedagiosVolta.clear();
      _pedagioVoltaAutomatico = '';
    }
    _alternativas = [];
    _rotaEscolhida = 0;
    if (!_pedagioManual && pedagios.text == _pedagioAutomatico) {
      pedagios.clear();
      _pedagioAutomatico = '';
    }
  }

  @override
  void initState() {
    super.initState();
    widget.repo.carregarConfig().then((c) {
      if (!mounted) return;
      _configCarregada = c;
      if (c.tipoCustoCarro == TipoCustoCarro.proprio) {
        // Migração do "Carro próprio" salvo: vira custo por
        // semana com o MESMO valor semanal que já valia (nada
        // de padrão silencioso) e o aviso na tela explica. O
        // custo/km não muda; salvar grava como Aluguel, ou o
        // motorista troca pra Financiamento convertido.
        tipoCusto = TipoCustoCarro.aluguel;
        custoSemana.text = fmtCampo(c.custoCarroSemana);
        _migrouProprio = true;
      } else {
        tipoCusto = c.tipoCustoCarro;
        custoSemana.text = fmtCampo(c.valorCustoInformado);
      }
      kmSemana.text = fmtCampo(c.kmSemana, casas: 0);
      consumo.text = fmtCampo(c.consumoKmL, casas: 1);
      precoComb.text = fmtCampo(c.precoCombustivel);
      valorMinuto.text = fmtCampo(c.valorMinuto);
      setState(() {});
    });
    _lugaresStore.carregar().then((lugares) {
      if (!mounted) return;
      setState(() {
        _favoritos = lugares.favoritos;
        _recentes = lugares.recentes;
      });
    });
    ServicoLocalizacao().temPermissao().then((tem) async {
      if (!mounted || !tem) return;
      final pos = await ServicoLocalizacao().ultima();
      if (!mounted) return;
      setState(() {
        _temPermissaoRegiao = true;
        _minhaRegiao = pos;
      });
    });
    // v56 desempenho: digitar NÃO reconstrói a tela inteira
    // (mapa/tiles junto). Só o bloco preço/composição/texto
    // escuta os controladores, via AnimatedBuilder no build.
  }

  @override
  void dispose() {
    _timerOrigem?.cancel();
    _timerDestino?.cancel();
    for (final controller in [
      km,
      minutos,
      pedagios,
      pedagiosVolta,
      adicional,
      origem,
      destino,
      numeroOrigem,
      numeroDestino,
      custoSemana,
      kmSemana,
      consumo,
      precoComb,
      valorMinuto,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  ConfigMotorista _configCarregada = const ConfigMotorista();

  ConfigMotorista get _config => _configCarregada.copyWith(
    tipoCustoCarro: tipoCusto,
    valorCustoInformado: parseNum(custoSemana.text),
    custoCarroSemana: custoSemanalDe(tipoCusto, parseNum(custoSemana.text)),
    kmSemana: parseNum(kmSemana.text),
    consumoKmL: parseNum(consumo.text),
    precoCombustivel: parseNum(precoComb.text),
    valorMinuto: parseNum(valorMinuto.text),
  );

  /// Endereço completo de um lado, com o número do campo
  /// separado: é o texto da consulta, da geocodificação e do
  /// cliente. O número digitado nunca fica de fora.
  String _enderecoCompleto(bool ehOrigem) => enderecoComNumero(
        (ehOrigem ? origem : destino).text,
        (ehOrigem ? numeroOrigem : numeroDestino).text,
        sugestao: ehOrigem ? origemSel : destinoSel,
      );

  /// Texto que a rota geocodifica quando não há coordenada:
  /// empresa/favorito usa só o endereço salvo, sem o nome na
  /// frente ("Henkel Jundiaí — Rua..." não geocodifica; a rua
  /// geocodifica). O nome continua no campo e no texto do
  /// cliente, via [_enderecoCompleto].
  String _enderecoParaRota(bool ehOrigem) {
    final sel = ehOrigem ? origemSel : destinoSel;
    if (sel != null && sel.ehEmpresa && sel.endereco.isNotEmpty) {
      return enderecoComNumero(
        sel.endereco,
        (ehOrigem ? numeroOrigem : numeroDestino).text,
        sugestao: sel,
      );
    }
    return _enderecoCompleto(ehOrigem);
  }

  void _persistirLugares() {
    _lugaresStore.salvar(_favoritos, _recentes);
  }

  /// Último lugar usado vai pro topo dos recentes, sem
  /// duplicar. Só o que foi digitado/selecionado aqui.
  void _registrarRecenteLugar(LugarOrcamento lugar) {
    if (lugar.endereco.trim().isEmpty) return;
    _recentes = registrarRecente(_recentes, lugar);
    _persistirLugares();
  }

  /// Lugar de um lado como está na tela (seleção ou digitado),
  /// pra recente/favorito. Null se o campo está vazio.
  LugarOrcamento? _lugarDoLado(bool ehOrigem) {
    final sel = ehOrigem ? origemSel : destinoSel;
    final numero = (ehOrigem ? numeroOrigem : numeroDestino).text;
    if (sel != null) {
      return LugarOrcamento.deSugestao(sel, numeroDigitado: numero);
    }
    final texto = (ehOrigem ? origem : destino).text.trim();
    if (texto.isEmpty) return null;
    return LugarOrcamento(endereco: texto, numero: numero.trim());
  }

  void _invalidarLado(bool ehOrigem) {
    if (ehOrigem) {
      origemSel = null;
      _origemAproximada = false;
    } else {
      destinoSel = null;
      _destinoAproximada = false;
    }
    _limparRotaAutomatica();
  }

  void _aoEditarEndereco(bool ehOrigem, String texto) {
    // Endereço mudou na mão: seleção e KM/tempo da rota
    // anterior não valem mais. (Preencher o campo ao selecionar
    // sugestão não dispara onChanged, então edição manual é
    // sempre mudança de verdade — inclusive só o número, que
    // antes mantinha a seleção antiga em silêncio.)
    _invalidarLado(ehOrigem);
    setState(() => msgRota = '');
    _agendarBusca(ehOrigem);
  }

  void _aoEditarNumero(bool ehOrigem, String numero) {
    // Número mudou: a seleção era de outro ponto (ou da rua
    // sem número). Invalida seleção e rota e busca de novo já
    // com o número novo na consulta.
    final tinhaSelecao = (ehOrigem ? origemSel : destinoSel) != null;
    _invalidarLado(ehOrigem);
    setState(() => msgRota = tinhaSelecao
        ? 'Número mudou: selecione a sugestão de novo ou toque '
            'em Buscar KM e tempo.'
        : '');
    _agendarBusca(ehOrigem);
  }

  void _agendarBusca(bool ehOrigem) {
    final texto = _enderecoCompleto(ehOrigem);
    final digitado = (ehOrigem ? origem : destino).text.trim();
    final seq = ehOrigem ? ++_seqOrigem : ++_seqDestino;
    (ehOrigem ? _timerOrigem : _timerDestino)?.cancel();
    // Favorito/recente casa na hora, sem rede: aparece mesmo
    // se o mapa demorar ou falhar (ex. buscar "Henkel").
    final locais = digitado.length >= 2
        ? buscarLugaresLocais(
            favoritos: _favoritos,
            recentes: _recentes,
            consulta: digitado,
          )
        : <({LugarOrcamento lugar, bool favorito})>[];
    setState(() {
      if (ehOrigem) {
        _locaisOrigem = locais;
      } else {
        _locaisDestino = locais;
      }
    });
    if (digitado.length < 3) {
      setState(() {
        if (ehOrigem) {
          sugestoesOrigem = [];
        } else {
          sugestoesDestino = [];
        }
      });
      return;
    }
    // Parcial imediato do cache enquanto a rede responde.
    final outro = ehOrigem ? destinoSel : origemSel;
    final ref = referenciaBusca(
      selecionado: (outro?.lat != null && outro?.lon != null)
          ? (lat: outro!.lat!, lon: outro.lon!)
          : null,
      minhaRegiao: _minhaRegiao,
    );
    final parcial = sugestoesEmCache(
      texto.trim(),
      referenciaLat: ref.lat,
      referenciaLon: ref.lon,
    );
    if (parcial != null) {
      setState(() {
        if (ehOrigem) {
          sugestoesOrigem = parcial;
        } else {
          sugestoesDestino = parcial;
        }
      });
    }
    final timer = Timer(const Duration(milliseconds: 280), () async {
      try {
        final sugestoes = await buscarSugestoes(
          texto.trim(),
          referenciaLat: ref.lat,
          referenciaLon: ref.lon,
          referenciaReal: ref.real,
        );
        if (!mounted) return;
        if (ehOrigem && seq != _seqOrigem) return;
        if (!ehOrigem && seq != _seqDestino) return;
        // Favorito/recente encontrado já resolveu pelo nome:
        // nada de aviso "não achei esse local" por cima dele.
        final temLocal =
            (ehOrigem ? _locaisOrigem : _locaisDestino).isNotEmpty;
        final semCorrespondencia =
            !temLocal &&
            sugestoes.isNotEmpty &&
            !buscaTemCorrespondenciaForte(sugestoes, texto.trim());
        setState(() {
          if (ehOrigem) {
            sugestoesOrigem = sugestoes;
            _avisoOrigem = semCorrespondencia
                ? 'Não achei esse local pelo nome no mapa gratuito — '
                      'ele pode não estar cadastrado. Selecione a rua ou '
                      'o bairro mais próximo, ou digite o endereço completo.'
                : '';
          } else {
            sugestoesDestino = sugestoes;
            _avisoDestino = semCorrespondencia
                ? 'Não achei esse local pelo nome no mapa gratuito — '
                      'ele pode não estar cadastrado. Selecione a rua ou '
                      'o bairro mais próximo, ou digite o endereço completo.'
                : '';
          }
          if (sugestoes.isEmpty && !temLocal) {
            msgRota =
                'Nada encontrado para essa busca. Tente o nome da empresa com a cidade, ou o endereço com rua, bairro e cidade.';
          }
        });
      } catch (_) {
        if (!mounted) return;
        if (ehOrigem && seq != _seqOrigem) return;
        if (!ehOrigem && seq != _seqDestino) return;
        // Sem rede, favorito/recente continua selecionável:
        // só avisa quando não há nada local pra usar.
        if ((ehOrigem ? _locaisOrigem : _locaisDestino).isEmpty) {
          setState(
            () => msgRota =
                'Não consegui buscar sugestões agora. Confira a conexão ou complete o endereço com bairro e cidade.',
          );
        }
      }
    });
    if (ehOrigem) {
      _timerOrigem = timer;
    } else {
      _timerDestino = timer;
    }
  }

  Future<void> _selecionar(bool ehOrigem, SugestaoEndereco s) async {
    final controller = ehOrigem ? origem : destino;
    final numeroController = ehOrigem ? numeroOrigem : numeroDestino;
    // Número digitado: do campo separado, ou aproveitado do
    // texto se ele digitou tudo num campo só.
    var numeroDigitado = numeroController.text.trim();
    if (numeroDigitado.isEmpty) {
      numeroDigitado = extrairNumeroDigitado(controller.text) ?? '';
    }
    // Sugestão com número e campo vazio: o número dela vai pro
    // campo, pra ficar visível e guardado. Sugestão sem o
    // número digitado: guarda o digitado e avisa aproximado.
    if (numeroDigitado.isEmpty && s.numero.isNotEmpty) {
      numeroDigitado = s.numero;
    }
    numeroController.text = numeroDigitado;
    final aproximada = pontoAproximado(s, numeroDigitado);
    // A sugestão já traz nome, endereço e coordenadas (Photon/OSM).
    // O número mora no campo ao lado, não duplicado no texto.
    controller.text = s.textoSelecionado('');
    setState(() {
      if (ehOrigem) {
        origemSel = s;
        _origemAproximada = aproximada;
        sugestoesOrigem = [];
        _locaisOrigem = [];
      } else {
        destinoSel = s;
        _destinoAproximada = aproximada;
        sugestoesDestino = [];
        _locaisDestino = [];
      }
      _limparRotaAutomatica();
    });
    _registrarRecenteLugar(
      LugarOrcamento.deSugestao(s, numeroDigitado: numeroController.text),
    );
    if (origemSel != null && destinoSel != null) {
      _buscarRota();
    } else {
      setState(
        () => msgRota =
            'Endereço selecionado. Selecione também o outro endereço para buscar KM e tempo.',
      );
    }
  }

  Future<void> _buscarRota() async {
    // Com o número: sem seleção, é esse texto completo que a
    // geocodificação (Nominatim) recebe.
    final ini = _enderecoParaRota(true);
    final des = _enderecoParaRota(false);
    final selIni = origemSel;
    final selDes = destinoSel;
    if (ini.isEmpty || des.isEmpty) {
      setState(
        () => msgRota =
            'Preencha e selecione o endereço de início e o de destino para buscar KM e tempo.',
      );
      return;
    }
    if (buscandoRota) return;
    setState(() {
      buscandoRota = true;
      msgRota = 'Buscando KM, tempo e pedágios da rota...';
      _limparRotaAutomatica();
    });
    try {
      final rotas = await buscarRotas(
        inicio: ini,
        destino: des,
        inicioSel: origemSel,
        destinoSel: destinoSel,
        referencia: _minhaRegiao,
      );
      // Pedágios de cada alternativa, sem misturar: base local +
      // conferência no OpenStreetMap. Falha de rede aqui não
      // derruba KM/tempo já encontrados.
      final alternativas =
          <({RotaResultado rota, ResultadoPedagios pedagios})>[];
      for (final rota in rotas) {
        alternativas.add((
          rota: rota,
          pedagios: await detectarPedagios(rota.geometria),
        ));
      }
      // Volta pela rota inversa mais rápida: é ela que diz se a
      // volta paga pedágio (praça unidirecional não cobra no
      // retorno). Falha aqui não derruba a ida: volta fica sem
      // detecção e o campo continua editável.
      ResultadoPedagios? volta;
      try {
        final rotasVolta = await buscarRotas(
          inicio: des,
          destino: ini,
          inicioSel: destinoSel,
          destinoSel: origemSel,
          referencia: _minhaRegiao,
        );
        if (rotasVolta.isNotEmpty) {
          volta = await detectarPedagios(rotasVolta.first.geometria);
        }
      } catch (_) {
        volta = null;
      }
      if (!mounted) return;
      // Endereços mudaram durante a busca: não sobrescreve a tela.
      if (_enderecoParaRota(true) != ini ||
          _enderecoParaRota(false) != des ||
          !identical(origemSel, selIni) ||
          !identical(destinoSel, selDes)) {
        return;
      }
      setState(() {
        _alternativas = alternativas;
        _pedagiosVoltaRota = volta;
        _aplicarAlternativa(0);
      });
      // Usou no orçamento: entra nos recentes (destino por
      // último, pra ficar no topo). Cobre também endereço
      // digitado sem selecionar sugestão.
      final lugarOrigem = _lugarDoLado(true);
      final lugarDestino = _lugarDoLado(false);
      if (lugarOrigem != null) _registrarRecenteLugar(lugarOrigem);
      if (lugarDestino != null) _registrarRecenteLugar(lugarDestino);
    } catch (e) {
      if (!mounted) return;
      final mensagem = e.toString().replaceFirst('Exception: ', '');
      setState(
        () => msgRota =
            mensagem.startsWith('Não ') || mensagem.startsWith('Serviço ')
            ? mensagem
            : 'Não consegui buscar a rota agora. Confira a conexão ou preencha KM e tempo manualmente.',
      );
    } finally {
      if (mounted) setState(() => buscandoRota = false);
    }
  }

  /// Aplica a alternativa escolhida: KM, tempo e pedágios dela.
  /// Valor de pedágio digitado pelo motorista nunca é sobrescrito.
  void _aplicarAlternativa(int indice) {
    final alternativa = _alternativas[indice];
    final rota = alternativa.rota;
    final pedagiosDetectados = alternativa.pedagios;
    _rotaEscolhida = indice;
    km.text = numeroBr(rota.km);
    minutos.text = '${rota.tempoMin}';
    _pedagiosRota = pedagiosDetectados;
    final total = pedagiosDetectados.totalConhecido;
    var resumoPedagio = '';
    if (pedagiosDetectados.temPedagio && total > 0) {
      final lista = pedagiosDetectados.pracas
          .where((p) => p.preco != null)
          .map((p) => '${p.nome} ${brl(p.preco!)}')
          .join(' + ');
      if (_pedagioManual) {
        resumoPedagio =
            ' Pedágios da ida detectados: $lista = ${brl(total)}, '
            'mas mantive o valor que você digitou.';
      } else {
        pedagios.text = fmtCampo(total);
        _pedagioAutomatico = pedagios.text;
        resumoPedagio =
            ' Pedágios da ida preenchidos: $lista = ${brl(total)} '
            '(tabela $dataTabelaPedagios, editável).';
      }
    } else if (!pedagiosDetectados.temPedagio &&
        pedagiosDetectados.verificacaoCompleta) {
      resumoPedagio = ' Nenhuma praça de pedágio detectada na rota.';
      // Trocar pra rota sem pedágio limpa o valor automático da
      // rota anterior: preço é sempre o da rota selecionada.
      if (!_pedagioManual) {
        pedagios.text = '';
        _pedagioAutomatico = '';
      }
    } else if (!_pedagioManual && total == 0) {
      // Só praça sem preço conhecido: nada automático pra somar.
      pedagios.text = '';
      _pedagioAutomatico = '';
    }
    if (pedagiosDetectados.temSemPreco) {
      final nomes = pedagiosDetectados.pracas
          .where((p) => p.preco == null)
          .map((p) => p.nome)
          .join(', ');
      resumoPedagio +=
          ' Atenção: rota com pedágio sem preço conhecido ($nomes) — '
          'confira o valor e complete o campo Pedágios antes de '
          'fechar o preço.';
    } else if (!pedagiosDetectados.verificacaoCompleta) {
      resumoPedagio +=
          ' Não consegui conferir os pedágios no mapa agora — '
          'confira manualmente antes de fechar o preço.';
    }
    // Volta detectada na rota inversa entra no campo próprio,
    // sem sobrescrever valor digitado pelo motorista.
    final volta = _pedagiosVoltaRota;
    if (volta != null) {
      final totalVolta = volta.totalConhecido;
      if (!_pedagioVoltaManual) {
        pedagiosVolta.text = totalVolta > 0 ? fmtCampo(totalVolta) : '';
        _pedagioVoltaAutomatico = pedagiosVolta.text;
      }
      if (_idaVolta) {
        if (volta.temPedagio && totalVolta > 0) {
          final listaVolta = volta.pracas
              .where((p) => p.preco != null)
              .map((p) => '${p.nome} ${brl(p.preco!)}')
              .join(' + ');
          resumoPedagio +=
              ' Volta pela rota inversa: $listaVolta = '
              '${brl(totalVolta)}.';
        } else if (!volta.temPedagio && volta.verificacaoCompleta) {
          resumoPedagio +=
              ' Volta sem pedágio: nenhuma praça cobra no retorno '
              'desta rota.';
        }
        if (volta.temSemPreco) {
          resumoPedagio +=
              ' Atenção: volta com pedágio sem preço conhecido — '
              'complete o campo Pedágios volta.';
        }
      }
    }
    final rotulo = _alternativas.length > 1
        ? 'Rota ${indice + 1} de ${_alternativas.length}'
              '${indice == 0 ? ' (a mais rápida)' : ''}'
        : 'Rota mais rápida';
    final avisoAproximado = (_origemAproximada || _destinoAproximada)
        ? ' Atenção: ponto aproximado em um dos endereços (o mapa '
            'não tem o número digitado ali); o km pode variar.'
        : '';
    msgRota =
        '$rotulo: ${numeroBr(rota.km)} km, cerca de ${rota.tempoMin} min '
        '(tempo sem trânsito). Confira os endereços.'
        '$avisoAproximado$resumoPedagio';
  }

  /// Alternativas de rota pra escolher na hora, como no Waze/Maps
  /// (decisão do Marcus, 25/12): o app pré-seleciona a mais
  /// rápida, o motorista troca tocando no cartão, e KM, tempo,
  /// pedágios e preço passam a ser só os da rota selecionada.
  Widget _listaRotas(BuildContext context) {
    if (_alternativas.isEmpty) return const SizedBox.shrink();
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            _alternativas.length > 1
                ? 'Rotas encontradas — toque para trocar'
                : 'Rota encontrada',
            style: tema.textTheme.titleSmall,
          ),
        ),
        for (var i = 0; i < _alternativas.length; i++)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            color: i == _rotaEscolhida
                ? tema.colorScheme.primaryContainer
                : null,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: i == _rotaEscolhida
                    ? tema.colorScheme.primary
                    : tema.colorScheme.outlineVariant,
                width: i == _rotaEscolhida ? 2 : 1,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => _aplicarAlternativa(i)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Row(
                  children: [
                    Icon(
                      i == _rotaEscolhida
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 22,
                      color: i == _rotaEscolhida
                          ? tema.colorScheme.primary
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Rota ${i + 1}'
                            '${i == 0 ? ' · mais rápida' : ''}'
                            '${i == _rotaEscolhida ? ' · selecionada' : ''}',
                            style: tema.textTheme.titleSmall?.copyWith(
                              fontWeight: i == _rotaEscolhida
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${numeroBr(_alternativas[i].rota.km)} km · '
                            'cerca de ${_alternativas[i].rota.tempoMin} min · '
                            '${_alternativas[i].pedagios.temPedagio ? 'pedágio da ida ${brl(_alternativas[i].pedagios.totalConhecido)}${_alternativas[i].pedagios.temSemPreco ? ' + trecho sem preço conhecido' : ''}' : 'sem pedágio detectado'}',
                            style: tema.textTheme.bodySmall,
                          ),
                          if (_alternativas[i].pedagios.temPedagio)
                            Text(
                              _alternativas[i].pedagios.pracas
                                  .map((p) => p.nome)
                                  .join(' + '),
                              style: tema.textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (_alternativas[_rotaEscolhida].rota.geometria.length >= 2)
          MapaRota(
            geometria: _alternativas[_rotaEscolhida].rota.geometria,
            pracas: _alternativas[_rotaEscolhida].pedagios.pracas,
          ),
      ],
    );
  }

  /// Aviso fixo sob o endereço quando a sugestão selecionada
  /// não é o número digitado: o número fica guardado no campo,
  /// mas o ponto da rota é o da rua encontrada.
  Widget _avisoNumero(bool ehOrigem) {
    final aproximada = ehOrigem ? _origemAproximada : _destinoAproximada;
    if (!aproximada) return const SizedBox.shrink();
    final numero = (ehOrigem ? numeroOrigem : numeroDestino).text.trim();
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_outlined,
              size: 18, color: tema.colorScheme.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Ponto aproximado: o mapa gratuito não tem o nº $numero '
              'neste endereço, então a rota usa o ponto da rua que foi '
              'encontrado. O número fica guardado, mas o km pode '
              'variar — confira antes de fechar o preço.',
              style: tema.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  Widget _listaSugestoes(bool ehOrigem) {
    final sugestoes = ehOrigem ? sugestoesOrigem : sugestoesDestino;
    final locais = ehOrigem ? _locaisOrigem : _locaisDestino;
    final aviso = ehOrigem ? _avisoOrigem : _avisoDestino;
    if (sugestoes.isEmpty && locais.isEmpty) {
      return const SizedBox.shrink();
    }
    final rotuloDistancia = ehOrigem ? 'do destino' : 'da partida';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (aviso.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(aviso, style: Theme.of(context).textTheme.bodySmall),
            ),
          for (final local in locais)
            ListTile(
              dense: true,
              leading: Icon(
                local.favorito ? Icons.star : Icons.history,
                size: 20,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(local.lugar.titulo),
              subtitle: Text(
                [
                  local.favorito ? 'Favorito' : 'Usado antes',
                  if (local.lugar.enderecoCompleto.isNotEmpty &&
                      local.lugar.enderecoCompleto != local.lugar.titulo)
                    local.lugar.enderecoCompleto,
                ].join(' • '),
              ),
              onTap: () => _selecionar(ehOrigem, local.lugar.paraSugestao()),
            ),
          for (final s in sugestoes)
            ListTile(
              dense: true,
              leading: Icon(
                s.ehEmpresa ? Icons.business_outlined : Icons.place_outlined,
                size: 20,
              ),
              title: Text(s.titulo),
              subtitle: Text(
                [
                  if (s.subtitulo.isNotEmpty) s.subtitulo,
                  if (s.distanciaKm != null)
                    'a ${numeroBr((s.distanciaKm! * 10).round() / 10)} km $rotuloDistancia',
                ].join(' • '),
              ),
              onTap: () => _selecionar(ehOrigem, s),
            ),
        ],
      ),
    );
  }

  /// Salvar favorito: nome + endereço, já preenchido com o
  /// destino (ou início) da tela. Coordenada da seleção só é
  /// guardada se o endereço não for alterado no diálogo.
  Future<void> _salvarFavorito() async {
    final ehOrigem =
        destino.text.trim().isEmpty && origem.text.trim().isNotEmpty;
    final base = _lugarDoLado(ehOrigem);
    final nomeController = TextEditingController(text: base?.nome ?? '');
    final enderecoController =
        TextEditingController(text: base?.endereco ?? '');
    final numeroController = TextEditingController(text: base?.numero ?? '');
    var erro = '';
    final salvou = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Salvar favorito'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Dê um nome ao lugar. Depois é só buscar pelo '
                  'nome no início ou no destino.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nomeController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nome do lugar',
                    hintText: 'Ex.: Henkel Jundiaí',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: enderecoController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Endereço',
                    hintText: 'Rua, bairro, cidade - UF',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: numeroController,
                  keyboardType: TextInputType.text,
                  decoration: const InputDecoration(labelText: 'Número'),
                ),
                if (erro.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      erro,
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (nomeController.text.trim().isEmpty ||
                    enderecoController.text.trim().isEmpty) {
                  setDialogState(
                    () => erro = 'Preencha o nome e o endereço do lugar.',
                  );
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Salvar favorito'),
            ),
          ],
        ),
      ),
    );
    if (salvou != true || !mounted) {
      nomeController.dispose();
      enderecoController.dispose();
      numeroController.dispose();
      return;
    }
    final enderecoIgual =
        enderecoController.text.trim() == (base?.endereco ?? '') &&
            numeroController.text.trim() == (base?.numero ?? '');
    final favorito = LugarOrcamento(
      nome: nomeController.text.trim(),
      endereco: enderecoController.text.trim(),
      numero: numeroController.text.trim(),
      lat: enderecoIgual ? base?.lat : null,
      lon: enderecoIgual ? base?.lon : null,
    );
    nomeController.dispose();
    enderecoController.dispose();
    numeroController.dispose();
    setState(() => _favoritos = adicionarFavorito(_favoritos, favorito));
    _persistirLugares();
    _aviso(
      context,
      'Favorito salvo: ${favorito.nome}. Busque pelo nome no '
      'início ou no destino.',
    );
  }

  /// Acesso direto aos favoritos e recentes: tocar em Início
  /// ou Destino preenche aquele campo. Lixeira apaga o item.
  Future<void> _abrirFavoritosRecentes() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Widget item(LugarOrcamento lugar, {required bool favorito}) {
            return ListTile(
              leading: Icon(
                favorito ? Icons.star : Icons.history,
                color: Theme.of(ctx).colorScheme.primary,
              ),
              title: Text(lugar.titulo),
              subtitle: lugar.enderecoCompleto == lugar.titulo
                  ? null
                  : Text(lugar.enderecoCompleto),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _selecionar(true, lugar.paraSugestao());
                    },
                    child: const Text('Início'),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _selecionar(false, lugar.paraSugestao());
                    },
                    child: const Text('Destino'),
                  ),
                  IconButton(
                    tooltip: favorito
                        ? 'Apagar favorito'
                        : 'Apagar dos recentes',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () {
                      setState(() {
                        if (favorito) {
                          _favoritos = removerLugar(_favoritos, lugar);
                        } else {
                          _recentes = removerLugar(_recentes, lugar);
                        }
                      });
                      _persistirLugares();
                      setSheetState(() {});
                    },
                  ),
                ],
              ),
            );
          }

          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.85,
              ),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  Text(
                    'Favoritos e recentes',
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Toque em Início ou Destino para usar o lugar '
                    'neste orçamento.',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Favoritos',
                    style: Theme.of(ctx).textTheme.titleSmall,
                  ),
                  if (_favoritos.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Nenhum favorito ainda. Toque em "Salvar '
                        'favorito" e dê um nome ao lugar, ex.: '
                        'Henkel Jundiaí.',
                      ),
                    )
                  else
                    for (final f in _favoritos) item(f, favorito: true),
                  const SizedBox(height: 12),
                  Text(
                    'Usados antes',
                    style: Theme.of(ctx).textTheme.titleSmall,
                  ),
                  if (_recentes.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Nenhum lugar usado ainda. Os últimos '
                        'endereços do orçamento aparecem aqui.',
                      ),
                    )
                  else
                    for (final r in _recentes) item(r, favorito: false),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Praças detectadas na rota, com preço, origem/data da tabela e
  /// alerta quando falta preço ou a conferência ficou incompleta.
  Widget _caixaPedagios(BuildContext context) {
    final resultado = _pedagiosRota!;
    final tema = Theme.of(context);
    final alerta = resultado.temSemPreco || !resultado.verificacaoCompleta;
    if (!resultado.temPedagio && resultado.verificacaoCompleta) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          'Nenhuma praça de pedágio detectada nesta rota.',
          style: tema.textTheme.bodySmall,
        ),
      );
    }
    return Card(
      color: alerta ? tema.colorScheme.errorContainer : null,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  alerta ? Icons.warning_amber_outlined : Icons.toll_outlined,
                  size: 20,
                  color: alerta
                      ? tema.colorScheme.onErrorContainer
                      : tema.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    resultado.temPedagio
                        ? 'Pedágios da ida detectados na rota'
                        : 'Pedágios não conferidos nesta rota',
                    style: tema.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final praca in resultado.pracas)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        praca.rodovia.isEmpty
                            ? praca.nome
                            : '${praca.nome} (${praca.rodovia})',
                      ),
                    ),
                    Text(
                      praca.preco != null
                          ? brl(praca.preco!)
                          : 'preço não conhecido',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            if (resultado.temSemPreco)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'Rota com pedágio — confira o valor e complete o '
                  'campo Pedágios. O preço acima ainda não inclui '
                  'essa praça.',
                ),
              ),
            if (!resultado.verificacaoCompleta)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'Não consegui conferir os pedágios no mapa agora '
                  '(sem conexão ou serviço fora do ar). Confira '
                  'manualmente antes de fechar o preço.',
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Ida pela rota escolhida; a volta vem da rota '
                'inversa. Preços da tabela $fonteTabelaPedagios, '
                '$dataTabelaPedagios — pedágio reajusta; se o valor '
                'mudou, corrija nos campos de pedágio.',
                style: tema.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      // Respiro embaixo pra nada ficar colado na barra de navegação.
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        48 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        secao(
          context,
          context.texto('orcamento.titulo'),
          subtitulo: context.texto('orcamento.subtitulo'),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'Digite empresa ou endereço, o número ao lado, e selecione '
            'nas sugestões: KM, tempo e pedágios são buscados e '
            'continuam editáveis. Busca e rota gratuitas do '
            'OpenStreetMap (Photon/OSRM). Lugar que você usa '
            'sempre: salve como favorito e busque pelo nome.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),

        if (!_temPermissaoRegiao)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OutlinedButton.icon(
              onPressed: () async {
                final ok = await ServicoLocalizacao().pedirPermissao();
                if (!mounted) return;
                if (ok) {
                  final pos = await ServicoLocalizacao().ultima();
                  if (!mounted) return;
                  setState(() {
                    _temPermissaoRegiao = true;
                    _minhaRegiao = pos;
                  });
                }
              },
              icon: const Icon(Icons.my_location_outlined),
              label: const Text(
                'Buscar perto de onde estou (usa sua localização '
                'aproximada só pra ordenar as sugestões)',
              ),
            ),
          )
        else if (_minhaRegiao != null)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'Sugestões ordenadas pela sua região.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _abrirFavoritosRecentes,
                  icon: const Icon(Icons.star_outline),
                  label: const Text('Favoritos e recentes'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _salvarFavorito,
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: const Text('Salvar favorito'),
                ),
              ),
            ],
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: campo(
                'Endereço de início',
                origem,
                hint: 'Empresa ou rua, bairro, cidade',
                texto: true,
                onChanged: (t) => _aoEditarEndereco(true, t),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: campo(
                'Número',
                numeroOrigem,
                hint: '123',
                texto: true,
                onChanged: (t) => _aoEditarNumero(true, t),
              ),
            ),
          ],
        ),
        _avisoNumero(true),
        _listaSugestoes(true),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: campo(
                'Endereço de destino',
                destino,
                hint: 'Empresa ou rua, bairro, cidade',
                texto: true,
                onChanged: (t) => _aoEditarEndereco(false, t),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: campo(
                'Número',
                numeroDestino,
                hint: '123',
                texto: true,
                onChanged: (t) => _aoEditarNumero(false, t),
              ),
            ),
          ],
        ),
        _avisoNumero(false),
        _listaSugestoes(false),
        OutlinedButton(
          onPressed: buscandoRota ? null : _buscarRota,
          child: Text(buscandoRota ? 'Buscando rota...' : 'Buscar KM e tempo'),
        ),
        if (msgRota.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(msgRota, style: const TextStyle(fontSize: 12)),
          ),
        _listaRotas(context),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: campo('KM da viagem', km, hint: '48,0', tipo: TipoCampo.km),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: campo(
                'Tempo de viagem (minutos)',
                minutos,
                hint: '50',
                tipo: TipoCampo.inteiro,
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: campo(
                'Pedágios ida R\$',
                pedagios,
                hint: '14,30',
                onChanged: (t) {
                  // Digitou por cima: vira manual e a detecção não
                  // sobrescreve. Apagou: volta a aceitar o automático.
                  _pedagioManual =
                      t.trim().isNotEmpty && t != _pedagioAutomatico;
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: campo(
                'Valor adicional manual R\$',
                adicional,
                hint: '0,00 — só entra se você digitar',
              ),
            ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Pedágio ida e volta'),
          subtitle: const Text(
            'Volta calculada pela rota inversa — praça que só '
            'cobra num sentido não entra no retorno.',
          ),
          value: _idaVolta,
          onChanged: (v) => setState(() => _idaVolta = v),
        ),
        if (_idaVolta)
          campo(
            'Pedágios volta R\$',
            pedagiosVolta,
            hint: '0,00 — preenchido pela rota inversa, editável',
            onChanged: (t) {
              _pedagioVoltaManual =
                  t.trim().isNotEmpty && t != _pedagioVoltaAutomatico;
            },
          ),
        if (_pedagiosRota != null) _caixaPedagios(context),
        AnimatedBuilder(
          animation: Listenable.merge([
            km,
            minutos,
            pedagios,
            pedagiosVolta,
            adicional,
            custoSemana,
            kmSemana,
            consumo,
            precoComb,
            valorMinuto,
            origem,
            destino,
            numeroOrigem,
            numeroDestino,
          ]),
          builder: (context, _) {
            final cfg = _config;
            final kmValor = parseNum(km.text);
            final r = calcularOrcamento(
              km: kmValor,
              minutos: parseNum(minutos.text),
              pedagios: parseNum(pedagios.text),
              pedagiosVolta: parseNum(pedagiosVolta.text),
              idaVolta: _idaVolta,
              adicional: parseNum(adicional.text),
              config: cfg,
            );
            final textoCliente = montarTextoCliente(
              inicio: _enderecoCompleto(true),
              destino: _enderecoCompleto(false),
              km: kmValor,
              r: r,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: Theme.of(
                        context,
                      ).colorScheme.primary.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (_pedagiosRota?.temSemPreco ?? false)
                                    ? 'PREÇO SEM O PEDÁGIO NÃO CONFERIDO'
                                    : 'PREÇO FINAL',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                              const SizedBox(height: 4),
                              NumeroAnimado(
                                valor: r.preco,
                                formatar: brl,
                                style: TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.6,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'R\$/KM',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            const SizedBox(height: 4),
                            NumeroAnimado(
                              valor: r.precoKm,
                              formatar: brl,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: Theme.of(
                                  context,
                                ).colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Column(
                      children: [
                        _linhaCusto(
                          context,
                          'KM × quanto seu carro te custa por km',
                          '${numeroBr(kmValor)} km × ${brl(cfg.custoTotalKm)}/km '
                              '(carro ${brl(cfg.custoCarroKm)} + combustível '
                              '${brl(cfg.custoCombustivelKm)}, das suas '
                              'configurações abaixo)',
                          brl(r.custoKmTotal),
                        ),
                        _linhaCusto(
                          context,
                          'Tempo de viagem',
                          '${numeroBr(parseNum(minutos.text), casas: 0)} min × '
                              '${brl(cfg.valorMinuto)}/min (seu valor por minuto)',
                          brl(r.custoTempo),
                        ),
                        _linhaCusto(
                          context,
                          'Pedágios da ida (rota escolhida)',
                          (_pedagiosRota?.temPedagio ?? false)
                              ? _pedagiosRota!.pracas
                                    .map((p) => p.nome)
                                    .join(' + ')
                              : 'nenhuma praça detectada nesta rota',
                          brl(r.pedagios),
                        ),
                        if (_idaVolta)
                          _linhaCusto(
                            context,
                            'Pedágios da volta',
                            (_pedagiosVoltaRota?.temPedagio ?? false)
                                ? _pedagiosVoltaRota!.pracas
                                      .map((p) => p.nome)
                                      .join(' + ')
                                : 'nenhuma praça cobra no retorno desta rota',
                            brl(r.pedagiosVolta),
                          ),
                        _linhaCusto(
                          context,
                          'Valor adicional manual',
                          r.adicional > 0
                              ? 'digitado por você neste orçamento'
                              : 'nenhum — nasce zerado, só entra se você digitar',
                          brl(r.adicional),
                          ultima: true,
                        ),
                        if (kmValor <= 0)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              'Informe os KM da viagem para ver o preço e o R\$/km.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                secao(
                  context,
                  context.texto('orcamento.textoCliente'),
                  subtitulo: 'Direto, sem expor seus custos.',
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: SelectableText(textoCliente),
                  ),
                ),
                FilledButton.icon(
                  icon: const Icon(Icons.copy),
                  label: const Text('Copiar texto'),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: textoCliente));
                    if (context.mounted) _aviso(context, 'Texto copiado.');
                  },
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        AvisoConfigExemplo(versaoDados: widget.versaoDados),
        secao(
          context,
          context.texto('orcamento.configuracoes'),
          subtitulo:
              'Ponto de partida editável: ajuste para os '
              'custos do seu carro. O custo do km do carro é sem '
              'combustível, e o preço do combustível pode mudar a '
              'cada abastecimento.',
        ),
        if (_migrouProprio)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'A opção Carro próprio saiu. Mantive o custo por '
              'semana que você já tinha salvo, sem trocar o valor: '
              'confira abaixo e salve como Aluguel por semana, ou '
              'troque para Financiamento por mês (o valor é '
              'convertido, o custo não muda).',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        SegmentedButton<TipoCustoCarro>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: TipoCustoCarro.aluguel,
              label: Text('Aluguel'),
            ),
            ButtonSegment(
              value: TipoCustoCarro.financiamento,
              label: Text('Financiamento', maxLines: 1),
            ),
          ],
          selected: {tipoCusto},
          onSelectionChanged: (sel) {
            final novo = sel.first;
            if (novo == tipoCusto) return;
            setState(() {
              // Converte o valor pro período novo: o custo
              // semanal (e o custo/km) não muda ao trocar.
              custoSemana.text = fmtCampo(converterValorCusto(
                  tipoCusto, novo, parseNum(custoSemana.text)));
              tipoCusto = novo;
            });
          },
        ),
        const SizedBox(height: 12),
        // Campo do custo em largura cheia: o rótulo com o
        // período ("Financiamento por mês") nunca trunca.
        campo(switch (tipoCusto) {
          TipoCustoCarro.financiamento => 'Financiamento por mês R\$',
          _ => 'Aluguel por semana R\$',
        }, custoSemana),
        campo('KM por semana', kmSemana, tipo: TipoCampo.inteiro),
        Row(
          children: [
            Expanded(child: campo('Consumo km/l', consumo, tipo: TipoCampo.km)),
            const SizedBox(width: 12),
            Expanded(child: campo('Preço do combustível R\$/litro', precoComb)),
          ],
        ),
        campo('Valor ideal por minuto de viagem R\$', valorMinuto),
        AnimatedBuilder(
          animation: Listenable.merge([
            custoSemana,
            kmSemana,
            consumo,
            precoComb,
            valorMinuto,
          ]),
          builder: (context, _) {
            final cfg = _config;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    metrica(
                      context,
                      'Seu carro te custa (por km rodado)',
                      brl(cfg.custoTotalKm),
                      sub:
                          'Carro ${brl(cfg.custoCarroKm)} + combustível '
                          '${brl(cfg.custoCombustivelKm)}',
                      destaque: true,
                    ),
                  ],
                ),
                if (cfg.kmSemana <= 0)
                  const Text(
                    'Informe os km por semana para calcular o custo do carro por km.',
                  ),
                if (cfg.consumoKmL <= 0)
                  const Text(
                    'Informe o consumo em km/l para calcular o combustível por km.',
                  ),
              ],
            );
          },
        ),
        OutlinedButton(
          onPressed: () async {
            await widget.repo.salvarConfig(_config);
            // v53: salvou os próprios valores — sai a marca de
            // exemplo e o aviso some aqui e na tela inicial.
            await Preferencias().salvarConfigExemplo(false);
            if (widget.versaoDados != null) widget.versaoDados!.value++;
            if (mounted) setState(() => _migrouProprio = false);
            if (context.mounted) _aviso(context, 'Configurações salvas.');
          },
          child: const Text('Salvar configurações'),
        ),
      ],
    );
  }
}
