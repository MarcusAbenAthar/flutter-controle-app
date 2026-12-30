import '../models/lancamento.dart';

/// Mínimo de chamadas para um bairro liderar rankings de eficiência (R$/km, R$/h).
const int amostraMinimaBairro = 3;

/// Critério de ordenação do ranking de bairros.
enum OrdenacaoBairros {
  maiorFluxo('Maior fluxo'),
  melhorRsKm('Melhor R\$/km'),
  melhorRsHora('Melhor R\$/h'),
  maiorGanho('Maior ganho');

  final String rotulo;
  const OrdenacaoBairros(this.rotulo);
}

/// Perspectiva de análise por bairro.
enum PapelBairro {
  embarque('Embarque'),
  destino('Destino'),
  todos('Embarque + Destino');

  final String rotulo;
  const PapelBairro(this.rotulo);
}

/// Faixas horárias práticas para leitura de fluxo do motorista.
enum FaixaHoraria {
  madrugada('00h–05h', 'Madrugada', 0, 5),
  manhaCedo('06h–09h', 'Manhã cedo', 6, 9),
  manhaAlmoco('10h–13h', 'Manhã/Almoço', 10, 13),
  tarde('14h–17h', 'Tarde', 14, 17),
  noitePico('18h–21h', 'Noite/Pico', 18, 21),
  fimDeNoite('22h–23h', 'Fim de noite', 22, 23);

  final String intervalo;
  final String nome;
  final int horaInicio;
  final int horaFim;
  const FaixaHoraria(this.intervalo, this.nome, this.horaInicio, this.horaFim);

  static FaixaHoraria deHora(int hora) {
    final h = hora.clamp(0, 23);
    for (final f in values) {
      if (h >= f.horaInicio && h <= f.horaFim) return f;
    }
    return madrugada;
  }
}

/// Métricas agregadas de chamadas, ganho, km e tempo.
/// `ganhoPorKm` e `ganhoPorHora` dividem apenas o ganho das corridas que
/// possuem km > 0 ou tempo > 0, evitando inflar médias com corridas incompletas.
class MetricaFluxo {
  final int chamadas;
  final double ganhoTotal;
  final double ganhoComKm;
  final double kmTotal;
  final double ganhoComTempo;

  /// Minutos somados com segundos (v75: duração real não
  /// trunca mais 1min59 para 1).
  final double tempoTotalMin;
  final int chamadasTempoMedido;
  final int chamadasTempoEstimado;

  /// n de cada denominador (v75): amostra de R$/km é quem tem
  /// km, a de R$/h é quem tem tempo — não o total de chamadas.
  final int chamadasComKm;
  final int chamadasComTempo;

  const MetricaFluxo({
    this.chamadas = 0,
    this.ganhoTotal = 0,
    this.ganhoComKm = 0,
    this.kmTotal = 0,
    this.ganhoComTempo = 0,
    this.tempoTotalMin = 0,
    this.chamadasTempoMedido = 0,
    this.chamadasTempoEstimado = 0,
    this.chamadasComKm = 0,
    this.chamadasComTempo = 0,
  });

  /// R$/km do mapa: ganho confirmado (inclui Particular se o
  /// filtro deixar) das corridas COM km ÷ km confirmado dos
  /// cards (ida + destino). Não é o R$/km dos apps do
  /// relatório (apps ÷ km do lançamento/dia).
  double get ganhoPorKm => kmTotal > 0 ? ganhoComKm / kmTotal : 0;
  double get ganhoPorChamada => chamadas > 0 ? ganhoTotal / chamadas : 0;
  double get ganhoPorHora =>
      tempoTotalMin > 0 ? ganhoComTempo / (tempoTotalMin / 60.0) : 0;
  double get horasTotal => tempoTotalMin / 60.0;
  bool get temTempoEstimado => chamadasTempoEstimado > 0;
  bool get somenteTempoEstimado =>
      chamadasTempoEstimado > 0 && chamadasTempoMedido == 0;
}

class _AcumuladorFluxo {
  int chamadas = 0;
  double ganhoTotal = 0;
  double ganhoComKm = 0;
  double kmTotal = 0;
  double ganhoComTempo = 0;
  double tempoTotalMin = 0;
  int chamadasTempoMedido = 0;
  int chamadasTempoEstimado = 0;
  int chamadasComKm = 0;
  int chamadasComTempo = 0;

  void adicionar(
    double valor,
    double km,
    ({double min, bool estimado}) duracao,
  ) {
    chamadas++;
    ganhoTotal += valor;
    if (km > 0) {
      ganhoComKm += valor;
      kmTotal += km;
      chamadasComKm++;
    }
    if (duracao.min > 0) {
      ganhoComTempo += valor;
      tempoTotalMin += duracao.min;
      chamadasComTempo++;
      if (duracao.estimado) {
        chamadasTempoEstimado++;
      } else {
        chamadasTempoMedido++;
      }
    }
  }

  MetricaFluxo congelar() => MetricaFluxo(
    chamadas: chamadas,
    ganhoTotal: ganhoTotal,
    ganhoComKm: ganhoComKm,
    kmTotal: kmTotal,
    ganhoComTempo: ganhoComTempo,
    tempoTotalMin: tempoTotalMin,
    chamadasTempoMedido: chamadasTempoMedido,
    chamadasTempoEstimado: chamadasTempoEstimado,
    chamadasComKm: chamadasComKm,
    chamadasComTempo: chamadasComTempo,
  );
}

/// Resumo consolidado de um bairro da cidade (chave inclui cidade para
/// não fundir bairros homônimos como "Centro" de cidades diferentes).
class BairroResumo {
  final String bairro;
  final String cidade;
  final String uf;
  final int chamadasEmbarque;
  final int chamadasDestino;
  final MetricaFluxo embarque;
  final MetricaFluxo destino;
  final MetricaFluxo geral;
  final Map<String, int> chamadasPorApp;
  final Map<String, double> ganhoPorApp;
  final Map<FaixaHoraria, MetricaFluxo> porFaixaHoraria;
  final int? horaPico;

  const BairroResumo({
    required this.bairro,
    this.cidade = '',
    this.uf = '',
    required this.chamadasEmbarque,
    required this.chamadasDestino,
    required this.embarque,
    required this.destino,
    required this.geral,
    required this.chamadasPorApp,
    required this.ganhoPorApp,
    required this.porFaixaHoraria,
    this.horaPico,
  });

  int get totalChamadas => geral.chamadas;

  /// Amostra mínima pelo denominador da métrica (v75):
  /// R$/km pede chamadas com km, R$/h com tempo.
  bool temAmostraMinima(
    PapelBairro papel, {
    OrdenacaoBairros criterio = OrdenacaoBairros.maiorFluxo,
  }) {
    final m = metricaPara(papel);
    final n = switch (criterio) {
      OrdenacaoBairros.melhorRsKm => m.chamadasComKm,
      OrdenacaoBairros.melhorRsHora => m.chamadasComTempo,
      _ => m.chamadas,
    };
    return n >= amostraMinimaBairro;
  }

  MetricaFluxo metricaPara(PapelBairro papel) => switch (papel) {
    PapelBairro.embarque => embarque,
    PapelBairro.destino => destino,
    PapelBairro.todos => geral,
  };

  FaixaHoraria? get faixaMaisMovimentada {
    if (porFaixaHoraria.isEmpty) return null;
    FaixaHoraria? melhor;
    var maxChamadas = -1;
    for (final e in porFaixaHoraria.entries) {
      if (e.value.chamadas > maxChamadas) {
        maxChamadas = e.value.chamadas;
        melhor = e.key;
      }
    }
    return melhor;
  }

  FaixaHoraria? get faixaMelhorRsHora {
    FaixaHoraria? melhor;
    var maxRsHora = 0.0;
    for (final e in porFaixaHoraria.entries) {
      if (e.value.tempoTotalMin > 0 && e.value.ganhoPorHora > maxRsHora) {
        maxRsHora = e.value.ganhoPorHora;
        melhor = e.key;
      }
    }
    return melhor;
  }
}

/// Resumo de fluxo da cidade por faixa horária.
class HorarioFluxoResumo {
  final FaixaHoraria faixa;
  final MetricaFluxo metricas;
  final String? bairroPrincipal;
  final Map<String, int> chamadasPorApp;

  const HorarioFluxoResumo({
    required this.faixa,
    required this.metricas,
    this.bairroPrincipal,
    required this.chamadasPorApp,
  });
}

/// Fluxo entre um bairro de embarque e um bairro de destino.
class RotaBairroResumo {
  final String bairroEmbarque;
  final String cidadeEmbarque;
  final String ufEmbarque;
  final String bairroDestino;
  final String cidadeDestino;
  final String ufDestino;
  final MetricaFluxo metricas;
  final Map<String, int> chamadasPorApp;

  const RotaBairroResumo({
    required this.bairroEmbarque,
    this.cidadeEmbarque = '',
    this.ufEmbarque = '',
    required this.bairroDestino,
    this.cidadeDestino = '',
    this.ufDestino = '',
    required this.metricas,
    required this.chamadasPorApp,
  });
}

/// Comparativo por aplicativo de origem.
class AppOrigemResumo {
  final String app;
  final MetricaFluxo metricas;

  const AppOrigemResumo({required this.app, required this.metricas});
}

class MapaBairrosResultado {
  final int totalCorridasConsideradas;
  final int corridasComEmbarque;
  final int corridasComDestino;
  final MetricaFluxo totais;
  final List<String> cidadesDisponiveis;
  final List<BairroResumo> bairros;
  final List<HorarioFluxoResumo> horarios;
  final List<RotaBairroResumo> rotas;
  final List<AppOrigemResumo> porApp;

  const MapaBairrosResultado({
    required this.totalCorridasConsideradas,
    required this.corridasComEmbarque,
    required this.corridasComDestino,
    required this.totais,
    required this.cidadesDisponiveis,
    required this.bairros,
    required this.horarios,
    required this.rotas,
    required this.porApp,
  });

  bool get temDados => bairros.isNotEmpty;
}

/// Extrai a hora (0..23) de uma corrida usando o resolver compartilhado
/// [quandoCorrida], evitando inventar 00h quando não há `inicioMs` nem `hora`.
int? horaDaCorrida(Corrida c) {
  if (c.inicioMs <= 0 && c.hora.trim().isEmpty) return null;
  return quandoCorrida(c)?.hour;
}

/// Duração em minutos (com segundos) e origem: só duração
/// real aceite→encerramento é medida; tempoMin registrado
/// pode ser estimativa do card e entra como estimado
/// (v75, mesma fonte do CSV: [Corrida.tempoUsado]).
({double min, bool estimado}) duracaoDaCorrida(Corrida c) {
  final t = c.tempoUsado;
  return (min: t.min, estimado: t.estimado);
}

double duracaoMinDaCorrida(Corrida c) => duracaoDaCorrida(c).min;

String normalizarAppOrigem(String origem) {
  final o = origem.trim();
  if (o.isEmpty) return 'Outros';
  final lower = o.toLowerCase();
  if (lower == 'uber') return 'Uber';
  if (lower == '99') return '99';
  if (lower == 'particular') return 'Particular';
  return o;
}

/// Normalização de chave (v75): minúscula, sem acento, espaço
/// colapsado e abreviações comuns expandidas — "Jd. Amanda" e
/// "Jardim Amanda" são o mesmo bairro; homônimo em outra UF
/// não funde mais (UF entra na chave).
String normalizarNomeLocal(String nome) {
  const acentos = {
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'í': 'i',
    'ì': 'i',
    'î': 'i',
    'ó': 'o',
    'ò': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ú': 'u',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ç': 'c',
    'ñ': 'n',
  };
  const abreviacoes = {
    'jd': 'jardim',
    'vl': 'vila',
    'pq': 'parque',
    'res': 'residencial',
    'conj': 'conjunto',
  };
  final limpo = nome
      .trim()
      .toLowerCase()
      .split('')
      .map((ch) => acentos[ch] ?? ch)
      .join()
      .replaceAll('.', ' ');
  return limpo
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .map((t) => abreviacoes[t] ?? t)
      .join(' ');
}

String _chaveBairro(String nome, String cidade, String uf) =>
    '${normalizarNomeLocal(nome)}|${normalizarNomeLocal(cidade)}|'
    '${uf.trim().toUpperCase()}';

String _rotuloBairro(String bairro, String cidade, [String uf = '']) {
  if (cidade.isEmpty) return bairro;
  return uf.isEmpty ? '$bairro ($cidade)' : '$bairro ($cidade/$uf)';
}

class _BairroBuilder {
  final String nomeDisplay;
  final String cidadeDisplay;
  final String ufDisplay;
  final _AcumuladorFluxo embarque = _AcumuladorFluxo();
  final _AcumuladorFluxo destino = _AcumuladorFluxo();
  final _AcumuladorFluxo geral = _AcumuladorFluxo();
  final Map<String, int> porApp = {};
  final Map<String, double> ganhoPorApp = {};
  final Map<FaixaHoraria, _AcumuladorFluxo> porFaixa = {};
  final Map<int, int> porHora = {};

  _BairroBuilder(this.nomeDisplay, this.cidadeDisplay, this.ufDisplay);

  void registrar({
    required bool ehEmbarque,
    required bool ehDestino,
    required String app,
    required double valor,
    required double km,
    required ({double min, bool estimado}) duracao,
    required int? hora,
  }) {
    if (ehEmbarque) {
      embarque.adicionar(valor, km, duracao);
    }
    if (ehDestino) {
      destino.adicionar(valor, km, duracao);
    }
    // Cada corrida conta uma única vez no acumulador geral do bairro,
    // mesmo quando embarque e destino ocorrem no mesmo bairro.
    geral.adicionar(valor, km, duracao);
    porApp[app] = (porApp[app] ?? 0) + 1;
    ganhoPorApp[app] = (ganhoPorApp[app] ?? 0) + valor;
    if (hora != null) {
      final faixa = FaixaHoraria.deHora(hora);
      porFaixa
          .putIfAbsent(faixa, _AcumuladorFluxo.new)
          .adicionar(valor, km, duracao);
      porHora[hora] = (porHora[hora] ?? 0) + 1;
    }
  }

  BairroResumo construir() {
    int? horaPico;
    var maxHora = 0;
    for (final e in porHora.entries) {
      if (e.value > maxHora) {
        maxHora = e.value;
        horaPico = e.key;
      }
    }
    return BairroResumo(
      bairro: nomeDisplay,
      cidade: cidadeDisplay,
      uf: ufDisplay,
      chamadasEmbarque: embarque.chamadas,
      chamadasDestino: destino.chamadas,
      embarque: embarque.congelar(),
      destino: destino.congelar(),
      geral: geral.congelar(),
      chamadasPorApp: Map.unmodifiable(porApp),
      ganhoPorApp: Map.unmodifiable(ganhoPorApp),
      porFaixaHoraria: Map.unmodifiable({
        for (final e in porFaixa.entries) e.key: e.value.congelar(),
      }),
      horaPico: horaPico,
    );
  }
}

/// Agrega corridas confirmadas por bairro (embarque e destino), faixa horária,
/// rotas origem→destino e aplicativo de origem.
MapaBairrosResultado calcularMapaBairros(
  List<Corrida> corridas, {
  String appFiltro = 'Todos',
  String cidadeFiltro = 'Todas',
  String? dataInicioIso,
  String? dataFimIso,
  OrdenacaoBairros ordenacao = OrdenacaoBairros.maiorFluxo,
  PapelBairro papel = PapelBairro.embarque,
}) {
  final totais = _AcumuladorFluxo();
  var totalConsideradas = 0;
  var comEmbarque = 0;
  var comDestino = 0;

  final cidadesSet = <String, String>{};
  final bairrosMap = <String, _BairroBuilder>{};
  final horariosMap = <FaixaHoraria, _AcumuladorFluxo>{};
  final horariosAppMap = <FaixaHoraria, Map<String, int>>{};
  final horariosBairroMap = <FaixaHoraria, Map<String, int>>{};
  final rotasMap =
      <
        String,
        ({
          String orig,
          String cidOrig,
          String ufOrig,
          String dest,
          String cidDest,
          String ufDest,
          _AcumuladorFluxo acc,
          Map<String, int> apps,
        })
      >{};
  final appsMap = <String, _AcumuladorFluxo>{};

  final cidadeFiltroNorm = cidadeFiltro.trim().toLowerCase();

  for (final c in corridas) {
    // v75: regra única de confirmado (só fechada sem conferir);
    // rascunho/pendente/em-andamento fora do mapa também.
    // Confirmada de valor zero/negativo não entra no fluxo de
    // ganho (sem valor para atribuir ao bairro).
    if (!c.confirmado || c.valor <= 0) continue;
    if (dataInicioIso != null && c.data.compareTo(dataInicioIso) < 0) continue;
    if (dataFimIso != null && c.data.compareTo(dataFimIso) > 0) continue;

    final app = normalizarAppOrigem(c.origem);
    if (appFiltro != 'Todos' && app != appFiltro) continue;

    final bEmb = c.bairroEmbarque.trim();
    final cEmb = c.cidadeEmbarque.trim();
    final ufEmb = c.ufEmbarque.trim();
    final bDest = c.bairroDestino.trim();
    final cDest = c.cidadeDestino.trim();
    final ufDest = c.ufDestino.trim();
    if (bEmb.isEmpty && bDest.isEmpty) continue;

    if (cEmb.isNotEmpty) {
      cidadesSet.putIfAbsent(cEmb.toLowerCase(), () => cEmb);
    }
    if (cDest.isNotEmpty) {
      cidadesSet.putIfAbsent(cDest.toLowerCase(), () => cDest);
    }

    final embCasaCidade =
        cidadeFiltro == 'Todas' || cEmb.toLowerCase() == cidadeFiltroNorm;
    final destCasaCidade =
        cidadeFiltro == 'Todas' || cDest.toLowerCase() == cidadeFiltroNorm;

    if (cidadeFiltro != 'Todas' && !embCasaCidade && !destCasaCidade) {
      continue;
    }

    final valor = c.valorConfirmado;
    final km = c.kmConfirmado;
    final duracao = duracaoDaCorrida(c);
    final hora = horaDaCorrida(c);

    totalConsideradas++;
    totais.adicionar(valor, km, duracao);
    appsMap
        .putIfAbsent(app, _AcumuladorFluxo.new)
        .adicionar(valor, km, duracao);

    final chaveEmb = bEmb.isNotEmpty && embCasaCidade
        ? _chaveBairro(bEmb, cEmb, ufEmb)
        : null;
    final chaveDest = bDest.isNotEmpty && destCasaCidade
        ? _chaveBairro(bDest, cDest, ufDest)
        : null;

    if (chaveEmb != null) {
      comEmbarque++;
      final mesmoBairro = chaveEmb == chaveDest;
      if (mesmoBairro) comDestino++;
      bairrosMap
          .putIfAbsent(chaveEmb, () => _BairroBuilder(bEmb, cEmb, ufEmb))
          .registrar(
            ehEmbarque: true,
            ehDestino: mesmoBairro,
            app: app,
            valor: valor,
            km: km,
            duracao: duracao,
            hora: hora,
          );
    }
    if (chaveDest != null && chaveDest != chaveEmb) {
      comDestino++;
      bairrosMap
          .putIfAbsent(chaveDest, () => _BairroBuilder(bDest, cDest, ufDest))
          .registrar(
            ehEmbarque: false,
            ehDestino: true,
            app: app,
            valor: valor,
            km: km,
            duracao: duracao,
            hora: hora,
          );
    }

    if (hora != null) {
      final faixa = FaixaHoraria.deHora(hora);
      horariosMap
          .putIfAbsent(faixa, _AcumuladorFluxo.new)
          .adicionar(valor, km, duracao);
      final appCont = horariosAppMap.putIfAbsent(faixa, () => {});
      appCont[app] = (appCont[app] ?? 0) + 1;

      final bairroFoco = (bEmb.isNotEmpty && embCasaCidade)
          ? _rotuloBairro(bEmb, cEmb, ufEmb)
          : (bDest.isNotEmpty && destCasaCidade)
          ? _rotuloBairro(bDest, cDest, ufDest)
          : '';
      if (bairroFoco.isNotEmpty) {
        final bCont = horariosBairroMap.putIfAbsent(faixa, () => {});
        bCont[bairroFoco] = (bCont[bairroFoco] ?? 0) + 1;
      }
    }

    // Paradas (Marcus 30/12): bairro+cidade(+UF), chave igual
    // à de embarque/destino — Centro de Sumaré não funde com
    // Centro de Campinas. Conta no geral do bairro, sem virar
    // embarque nem destino.
    for (final parada in c.bairrosParadas) {
      final m = RegExp(r'^(.+?),\s*(.+?)(?:\s*-\s*([A-Z]{2}))?$')
          .firstMatch(parada.trim());
      if (m == null) continue;
      final bPar = m.group(1)!.trim();
      final cPar = m.group(2)!.trim();
      final ufPar = (m.group(3) ?? '').trim();
      if (bPar.isEmpty || cPar.isEmpty) continue;
      if (cidadeFiltro != 'Todas' &&
          cPar.toLowerCase() != cidadeFiltroNorm) {
        continue;
      }
      cidadesSet.putIfAbsent(cPar.toLowerCase(), () => cPar);
      final chavePar = _chaveBairro(bPar, cPar, ufPar);
      if (chavePar == chaveEmb || chavePar == chaveDest) continue;
      bairrosMap
          .putIfAbsent(chavePar, () => _BairroBuilder(bPar, cPar, ufPar))
          .registrar(
            ehEmbarque: false,
            ehDestino: false,
            app: app,
            valor: valor,
            km: km,
            duracao: duracao,
            hora: hora,
          );
    }

    if (chaveEmb != null && chaveDest != null) {
      final chaveRota = '$chaveEmb->$chaveDest';
      final atual = rotasMap.putIfAbsent(
        chaveRota,
        () => (
          orig: bEmb,
          cidOrig: cEmb,
          ufOrig: ufEmb,
          dest: bDest,
          cidDest: cDest,
          ufDest: ufDest,
          acc: _AcumuladorFluxo(),
          apps: <String, int>{},
        ),
      );
      atual.acc.adicionar(valor, km, duracao);
      atual.apps[app] = (atual.apps[app] ?? 0) + 1;
    }
  }

  final bairros = bairrosMap.values
      .map((b) => b.construir())
      .where(
        (b) => switch (papel) {
          PapelBairro.embarque => b.chamadasEmbarque > 0,
          PapelBairro.destino => b.chamadasDestino > 0,
          PapelBairro.todos => b.totalChamadas > 0,
        },
      )
      .toList();

  bairros.sort((a, b) {
    final ma = a.metricaPara(papel);
    final mb = b.metricaPara(papel);
    if (ordenacao == OrdenacaoBairros.melhorRsKm ||
        ordenacao == OrdenacaoBairros.melhorRsHora) {
      final aMin = a.temAmostraMinima(papel, criterio: ordenacao);
      final bMin = b.temAmostraMinima(papel, criterio: ordenacao);
      if (aMin != bMin) return bMin ? 1 : -1;
    }
    final cmp = switch (ordenacao) {
      OrdenacaoBairros.maiorFluxo => mb.chamadas.compareTo(ma.chamadas),
      OrdenacaoBairros.melhorRsKm => mb.ganhoPorKm.compareTo(ma.ganhoPorKm),
      OrdenacaoBairros.melhorRsHora => mb.ganhoPorHora.compareTo(
        ma.ganhoPorHora,
      ),
      OrdenacaoBairros.maiorGanho => mb.ganhoTotal.compareTo(ma.ganhoTotal),
    };
    if (cmp != 0) return cmp;
    return mb.chamadas.compareTo(ma.chamadas);
  });

  final horarios = <HorarioFluxoResumo>[
    for (final faixa in FaixaHoraria.values)
      if (horariosMap.containsKey(faixa))
        HorarioFluxoResumo(
          faixa: faixa,
          metricas: horariosMap[faixa]!.congelar(),
          bairroPrincipal: _maiorChave(horariosBairroMap[faixa]),
          chamadasPorApp: Map.unmodifiable(horariosAppMap[faixa] ?? const {}),
        ),
  ];

  final rotas =
      rotasMap.values
          .map(
            (r) => RotaBairroResumo(
              bairroEmbarque: r.orig,
              cidadeEmbarque: r.cidOrig,
              ufEmbarque: r.ufOrig,
              bairroDestino: r.dest,
              cidadeDestino: r.cidDest,
              ufDestino: r.ufDest,
              metricas: r.acc.congelar(),
              chamadasPorApp: Map.unmodifiable(r.apps),
            ),
          )
          .toList()
        ..sort((a, b) {
          final cmp = b.metricas.chamadas.compareTo(a.metricas.chamadas);
          if (cmp != 0) return cmp;
          return b.metricas.ganhoTotal.compareTo(a.metricas.ganhoTotal);
        });

  final porApp =
      appsMap.entries
          .map((e) => AppOrigemResumo(app: e.key, metricas: e.value.congelar()))
          .toList()
        ..sort((a, b) => b.metricas.chamadas.compareTo(a.metricas.chamadas));

  final cidades = cidadesSet.values.toList()..sort();

  return MapaBairrosResultado(
    totalCorridasConsideradas: totalConsideradas,
    corridasComEmbarque: comEmbarque,
    corridasComDestino: comDestino,
    totais: totais.congelar(),
    cidadesDisponiveis: cidades,
    bairros: bairros,
    horarios: horarios,
    rotas: rotas,
    porApp: porApp,
  );
}

String? _maiorChave(Map<String, int>? contagem) {
  if (contagem == null || contagem.isEmpty) return null;
  String? melhor;
  var max = -1;
  for (final e in contagem.entries) {
    if (e.value > max) {
      max = e.value;
      melhor = e.key;
    }
  }
  return melhor;
}
