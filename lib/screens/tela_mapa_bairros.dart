import 'package:flutter/material.dart';

import '../models/lancamento.dart';
import '../services/exportacao_csv.dart';
import '../services/mapeamento_bairros.dart';
import '../services/orcamento.dart';
import '../services/repository.dart';
import '../widgets/polimento.dart';

enum _VisaoMapa { bairros, horarios, rotas }

enum _PeriodoMapa {
  tudo('Tudo'),
  dias7('7 dias'),
  dias30('30 dias'),
  mesAtual('Este mês');

  final String rotulo;
  const _PeriodoMapa(this.rotulo);
}

/// Tela de mapeamento da cidade por bairro, horário, ganhos e app de origem.
class TelaMapaBairros extends StatefulWidget {
  final ControleRepository repo;
  final ValueNotifier<int>? versaoDados;

  const TelaMapaBairros({super.key, required this.repo, this.versaoDados});

  @override
  State<TelaMapaBairros> createState() => _TelaMapaBairrosState();
}

class _TelaMapaBairrosState extends State<TelaMapaBairros> {
  List<Corrida> _corridas = [];
  bool _carregando = true;
  String? _erro;
  String _appFiltro = 'Todos';
  String _cidadeFiltro = 'Todas';
  _PeriodoMapa _periodo = _PeriodoMapa.tudo;
  OrdenacaoBairros _ordenacao = OrdenacaoBairros.maiorFluxo;
  PapelBairro _papel = PapelBairro.embarque;
  _VisaoMapa _visao = _VisaoMapa.bairros;

  @override
  void initState() {
    super.initState();
    widget.versaoDados?.addListener(_recarregar);
    _recarregar();
  }

  @override
  void dispose() {
    widget.versaoDados?.removeListener(_recarregar);
    super.dispose();
  }

  Future<void> _recarregar() async {
    try {
      final todas = await widget.repo.listarTodasCorridas();
      if (!mounted) return;
      setState(() {
        _corridas = todas;
        _carregando = false;
        _erro = null;
      });
    } catch (_) {
      // v75: erro de leitura distinto de "sem dados" (antes
      // podia travar em carregando para sempre).
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erro = 'Não consegui ler as corridas do mapa.';
      });
    }
  }

  String _dataFimIso() => _iso(DateTime.now());

  String _rotuloPeriodo() {
    final inicio = _dataInicioIso();
    if (inicio == null) return 'todo o histórico até hoje';
    String br(String iso) => '${iso.substring(8)}/${iso.substring(5, 7)}';
    return '${br(inicio)} a ${br(_dataFimIso())} (futuro fora)';
  }

  /// Corridas do filtro atual (app/período/cidade-que-toca)
  /// para o CSV respeitar a tela em vez de exportar tudo.
  List<Corrida> _corridasFiltradas(String cidadeEfetiva) {
    final inicio = _dataInicioIso();
    final fim = _dataFimIso();
    return _corridas.where((c) {
      if (inicio != null && c.data.compareTo(inicio) < 0) return false;
      if (c.data.compareTo(fim) > 0) return false;
      if (_appFiltro != 'Todos' &&
          normalizarAppOrigem(c.origem) != _appFiltro) {
        return false;
      }
      if (cidadeEfetiva != 'Todas' &&
          c.cidadeEmbarque.trim().toLowerCase() !=
              cidadeEfetiva.toLowerCase() &&
          c.cidadeDestino.trim().toLowerCase() != cidadeEfetiva.toLowerCase()) {
        return false;
      }
      return true;
    }).toList();
  }

  String? _dataInicioIso() {
    final agora = DateTime.now();
    switch (_periodo) {
      case _PeriodoMapa.tudo:
        return null;
      case _PeriodoMapa.dias7:
        return _iso(agora.subtract(const Duration(days: 6)));
      case _PeriodoMapa.dias30:
        return _iso(agora.subtract(const Duration(days: 29)));
      case _PeriodoMapa.mesAtual:
        return _iso(DateTime(agora.year, agora.month, 1));
    }
  }

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _resumoApps(Map<String, int> porApp) {
    if (porApp.isEmpty) return '';
    final entradas = porApp.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entradas.map((e) => '${e.key}: ${e.value}').join(' • ');
  }

  String _textoRsHora(MetricaFluxo m) {
    if (m.tempoTotalMin <= 0) return '';
    final base = '${brl(m.ganhoPorHora)}/h (n=${m.chamadasComTempo}';
    if (m.somenteTempoEstimado) {
      return '$base, tempo estimado/registrado)';
    }
    if (m.temTempoEstimado) {
      return '$base, inclui tempo estimado; medido '
          'n=${m.chamadasTempoMedido})';
    }
    return '$base, tempo medido)';
  }

  String _textoRsKm(MetricaFluxo m) =>
      m.kmTotal > 0 ? '${brl(m.ganhoPorKm)}/km (n=${m.chamadasComKm})' : '';

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final resultadoTodasCidades = calcularMapaBairros(
      _corridas,
      appFiltro: _appFiltro,
      dataInicioIso: _dataInicioIso(),
      dataFimIso: _dataFimIso(),
      ordenacao: _ordenacao,
      papel: _papel,
    );
    final cidadeValida =
        _cidadeFiltro == 'Todas' ||
        resultadoTodasCidades.cidadesDisponiveis.contains(_cidadeFiltro);
    final cidadeEfetiva = cidadeValida ? _cidadeFiltro : 'Todas';
    final resultado = cidadeEfetiva == 'Todas'
        ? resultadoTodasCidades
        : calcularMapaBairros(
            _corridas,
            appFiltro: _appFiltro,
            cidadeFiltro: cidadeEfetiva,
            dataInicioIso: _dataInicioIso(),
            dataFimIso: _dataFimIso(),
            ordenacao: _ordenacao,
            papel: _papel,
          );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mapa de bairros e horários'),
        actions: [
          if (_corridas.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.download_outlined),
              tooltip: 'Exportar CSV do filtro atual do mapa',
              onPressed: () => mostrarExportacaoCsvCorridas(
                context,
                _corridasFiltradas(cidadeEfetiva),
                rotuloEscopo:
                    'Filtro do mapa: $_appFiltro • ${_rotuloPeriodo()}'
                    '${cidadeEfetiva == 'Todas' ? '' : ' • toca $cidadeEfetiva'}',
              ),
            ),
        ],
      ),
      body: LimiteInferior(
        child: _carregando
            ? const Center(child: CircularProgressIndicator())
            : _erro != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_erro!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        icon: const Icon(Icons.refresh),
                        label: const Text('Tentar de novo'),
                        onPressed: _recarregar,
                      ),
                    ],
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  _filtros(
                    tema,
                    resultadoTodasCidades.cidadesDisponiveis,
                    cidadeEfetiva,
                  ),
                  const SizedBox(height: 12),
                  if (!resultado.temDados)
                    _estadoVazio(tema)
                  else ...[
                    _resumoGeral(tema, resultado),
                    const SizedBox(height: 12),
                    SegmentedButton<_VisaoMapa>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: _VisaoMapa.bairros,
                          icon: Icon(Icons.location_city_outlined, size: 18),
                          label: Text('Bairros'),
                        ),
                        ButtonSegment(
                          value: _VisaoMapa.horarios,
                          icon: Icon(Icons.schedule_outlined, size: 18),
                          label: Text('Horários'),
                        ),
                        ButtonSegment(
                          value: _VisaoMapa.rotas,
                          icon: Icon(Icons.alt_route_outlined, size: 18),
                          label: Text('Rotas'),
                        ),
                      ],
                      selected: {_visao},
                      onSelectionChanged: (s) =>
                          setState(() => _visao = s.first),
                    ),
                    const SizedBox(height: 12),
                    if (_visao == _VisaoMapa.bairros)
                      ..._listaBairros(tema, resultado.bairros)
                    else if (_visao == _VisaoMapa.horarios)
                      ..._listaHorarios(tema, resultado.horarios)
                    else
                      ..._listaRotas(tema, resultado.rotas),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _filtros(ThemeData tema, List<String> cidades, String cidadeEfetiva) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('App de origem', style: tema.textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final app in const ['Todos', 'Uber', '99', 'Particular'])
                  ChoiceChip(
                    label: Text(app),
                    selected: _appFiltro == app,
                    onSelected: (_) => setState(() => _appFiltro = app),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text('Período', style: tema.textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final p in _PeriodoMapa.values)
                  ChoiceChip(
                    label: Text(p.rotulo),
                    selected: _periodo == p,
                    onSelected: (_) => setState(() => _periodo = p),
                  ),
              ],
            ),
            if (cidades.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: cidadeEfetiva,
                decoration: const InputDecoration(
                  labelText: 'Cidade',
                  helperText:
                      'Total/horários incluem a corrida integral '
                      'que embarca OU desembarca nela; lista só '
                      'bairros dela; rota só com os dois extremos nela.',
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem(value: 'Todas', child: Text('Todas')),
                  for (final c in cidades)
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _cidadeFiltro = v);
                },
              ),
            ],
            if (_visao == _VisaoMapa.bairros) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<PapelBairro>(
                      initialValue: _papel,
                      decoration: const InputDecoration(
                        labelText: 'Fluxo por',
                        isDense: true,
                      ),
                      items: [
                        for (final p in PapelBairro.values)
                          DropdownMenuItem(value: p, child: Text(p.rotulo)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _papel = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<OrdenacaoBairros>(
                      initialValue: _ordenacao,
                      decoration: const InputDecoration(
                        labelText: 'Ordenar por',
                        isDense: true,
                      ),
                      items: [
                        for (final o in OrdenacaoBairros.values)
                          DropdownMenuItem(value: o, child: Text(o.rotulo)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _ordenacao = v);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _estadoVazio(ThemeData tema) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(Icons.map_outlined, size: 40, color: tema.colorScheme.primary),
            const SizedBox(height: 10),
            Text(
              'Nenhuma corrida com bairro registrado neste filtro.',
              style: tema.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'O leitor automático salva o bairro de embarque e destino '
              'quando aparecem no card. Você também pode preencher ou '
              'ajustar os bairros de qualquer corrida na aba Corridas.',
              style: tema.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _resumoGeral(ThemeData tema, MapaBairrosResultado r) {
    final t = r.totais;
    final rsHora = _textoRsHora(t);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${r.totalCorridasConsideradas} corridas confirmadas '
              'mapeadas (${_rotuloPeriodo()}) • '
              '${r.bairros.length} bairros no papel/filtro atual',
              style: tema.textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Só corrida confirmada (fechada sem conferir); '
              'rascunho/pendente/em andamento fora. Cada corrida '
              'entra INTEGRAL no bairro de embarque e no de '
              'destino: somar a lista de bairros pode chegar a '
              '2× o total — não some a lista. R\$/km = ganho '
              'confirmado das corridas com km (inclui Particular '
              'se o filtro deixar) ÷ km confirmado dos cards '
              '(ida + destino), diferente do R\$/km dos apps do '
              'relatório.',
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                Text('Total: ${brl(t.ganhoTotal)}'),
                Text(
                  t.kmTotal > 0 ? 'Média: ${_textoRsKm(t)}' : 'R\$/km: sem km',
                ),
                Text(rsHora.isNotEmpty ? 'Média: $rsHora' : 'R\$/h: sem tempo'),
                Text('Média/chamada: ${brl(t.ganhoPorChamada)}'),
              ],
            ),
            if (r.porApp.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Divider(),
              const SizedBox(height: 4),
              for (final a in r.porApp)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '${a.app}: ${a.metricas.chamadas} chamadas • '
                    '${brl(a.metricas.ganhoPorChamada)}/chamada'
                    '${a.metricas.kmTotal > 0 ? ' • ${_textoRsKm(a.metricas)}' : ''}'
                    '${a.metricas.tempoTotalMin > 0 ? ' • ${_textoRsHora(a.metricas)}' : ''}',
                    style: tema.textTheme.bodySmall,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _listaBairros(ThemeData tema, List<BairroResumo> bairros) {
    return [
      for (final b in bairros)
        Builder(
          builder: (context) {
            final m = b.metricaPara(_papel);
            final pico = b.faixaMaisMovimentada;
            final melhorHora = b.faixaMelhorRsHora;
            final amostraFraca = !b.temAmostraMinima(
              _papel,
              criterio: _ordenacao,
            );
            final rsHora = _textoRsHora(m);
            return Card(
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                title: Text(
                  b.cidade.isNotEmpty
                      ? '${b.bairro} • ${b.cidade}'
                            '${b.uf.isNotEmpty ? '/${b.uf}' : ''}'
                      : b.bairro,
                  style: tema.textTheme.titleMedium,
                ),
                subtitle: Text(
                  '${m.chamadas} chamadas '
                  '(↑ ${b.chamadasEmbarque} emb. • ↓ ${b.chamadasDestino} dest.)'
                  '${amostraFraca ? ' • Amostra pequena para a ordenação (< $amostraMinimaBairro no denominador)' : ''}\n'
                  '${brl(m.ganhoTotal)} • ${brl(m.ganhoPorChamada)}/chamada'
                  '${m.kmTotal > 0 ? ' • ${_textoRsKm(m)}' : ''}'
                  '${rsHora.isNotEmpty ? ' • $rsHora' : ''}',
                ),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Detalhes abaixo: embarque + destino do '
                      'bairro (geral), mesmo com papel '
                      '${_papel.rotulo} selecionado.',
                      style: tema.textTheme.bodySmall,
                    ),
                  ),
                  if (b.chamadasPorApp.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Apps: ${_resumoApps(b.chamadasPorApp)}',
                        style: tema.textTheme.bodySmall,
                      ),
                    ),
                  if (pico != null || melhorHora != null || b.horaPico != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          [
                            if (pico != null)
                              'Maior fluxo: ${pico.nome} (${pico.intervalo})',
                            if (melhorHora != null)
                              'Melhor R\$/h: ${melhorHora.nome} (${_textoRsHora(b.porFaixaHoraria[melhorHora]!)})',
                            if (b.horaPico != null)
                              'Hora pico: ${b.horaPico.toString().padLeft(2, '0')}h',
                          ].join(' • '),
                          style: tema.textTheme.bodySmall,
                        ),
                      ),
                    ),
                  if (b.porFaixaHoraria.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    for (final faixa in FaixaHoraria.values)
                      if (b.porFaixaHoraria.containsKey(faixa))
                        _linhaFaixaBairro(
                          tema,
                          faixa,
                          b.porFaixaHoraria[faixa]!,
                        ),
                  ],
                ],
              ),
            );
          },
        ),
    ];
  }

  Widget _linhaFaixaBairro(
    ThemeData tema,
    FaixaHoraria faixa,
    MetricaFluxo mf,
  ) {
    final rsHora = _textoRsHora(mf);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 82,
            child: Text(faixa.intervalo, style: tema.textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              '${mf.chamadas} ch. • ${brl(mf.ganhoPorChamada)}/ch.'
              '${mf.kmTotal > 0 ? ' • ${_textoRsKm(mf)}' : ''}'
              '${rsHora.isNotEmpty ? ' • $rsHora' : ''}',
              style: tema.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _listaHorarios(
    ThemeData tema,
    List<HorarioFluxoResumo> horarios,
  ) {
    return [
      for (final h in horarios)
        Card(
          child: ListTile(
            leading: const Icon(Icons.schedule_outlined),
            title: Text('${h.faixa.nome} (${h.faixa.intervalo})'),
            subtitle: Text(
              '${h.metricas.chamadas} chamadas • '
              '${brl(h.metricas.ganhoPorChamada)}/chamada'
              '${h.metricas.kmTotal > 0 ? ' • ${_textoRsKm(h.metricas)}' : ''}'
              '${h.metricas.tempoTotalMin > 0 ? ' • ${_textoRsHora(h.metricas)}' : ''}'
              '${h.bairroPrincipal != null ? '\nBairro líder: ${h.bairroPrincipal}' : ''}'
              '${h.chamadasPorApp.isNotEmpty ? ' • ${_resumoApps(h.chamadasPorApp)}' : ''}',
            ),
            isThreeLine:
                h.bairroPrincipal != null || h.chamadasPorApp.isNotEmpty,
          ),
        ),
    ];
  }

  List<Widget> _listaRotas(ThemeData tema, List<RotaBairroResumo> rotas) {
    if (rotas.isEmpty) {
      return [
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Nenhuma corrida com embarque e destino preenchidos juntos ainda.',
            ),
          ),
        ),
      ];
    }
    return [
      for (final r in rotas)
        Card(
          child: ListTile(
            leading: const Icon(Icons.alt_route_outlined),
            title: Text(
              '${r.cidadeEmbarque.isNotEmpty ? '${r.bairroEmbarque} (${r.cidadeEmbarque}${r.ufEmbarque.isNotEmpty ? '/${r.ufEmbarque}' : ''})' : r.bairroEmbarque}'
              ' → '
              '${r.cidadeDestino.isNotEmpty ? '${r.bairroDestino} (${r.cidadeDestino}${r.ufDestino.isNotEmpty ? '/${r.ufDestino}' : ''})' : r.bairroDestino}',
            ),
            subtitle: Text(
              '${r.metricas.chamadas} chamadas • ${brl(r.metricas.ganhoTotal)} • '
              '${brl(r.metricas.ganhoPorChamada)}/ch.'
              '${r.metricas.kmTotal > 0 ? ' • ${_textoRsKm(r.metricas)}' : ''}'
              '${r.metricas.tempoTotalMin > 0 ? ' • ${_textoRsHora(r.metricas)}' : ''}'
              '${r.chamadasPorApp.isNotEmpty ? '\n${_resumoApps(r.chamadasPorApp)}' : ''}',
            ),
            isThreeLine: r.chamadasPorApp.isNotEmpty,
          ),
        ),
    ];
  }
}
