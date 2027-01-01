part of 'telas.dart';

/// Aba de relatórios e comparativos.
///
/// v75: aba = janela ancorada em hoje (Diário=hoje,
/// Semanal=ciclo 6+1 do motorista, Mensal=mês corrente,
/// Anual=ano corrente), com navegação anterior/próxima no
/// lugar dos dropdowns mês/ano. KPI, gráficos, custos,
/// resumo e compartilhamento valem para a janela; cards de
/// janela própria (equilíbrio, comparativo de ciclo, melhor
/// dia) trazem o rótulo da própria janela.

class TelaRelatorios extends StatefulWidget {
  final ControleRepository repo;

  /// v56 desempenho: recarrega quando dados mudam de verdade,
  /// em vez de reler o histórico a cada rebuild.
  final ValueNotifier<int>? versaoDados;

  /// Relógio injetável só p/ preview/golden determinístico;
  /// produção usa o relógio real.
  final DateTime? agoraFixo;
  const TelaRelatorios({
    super.key,
    required this.repo,
    this.versaoDados,
    this.agoraFixo,
  });

  @override
  State<TelaRelatorios> createState() => _TelaRelatoriosState();
}

class _TelaRelatoriosState extends State<TelaRelatorios> {
  PeriodoRelatorio periodo = PeriodoRelatorio.diario;

  /// 0 = janela atual, -1 = anterior (nunca futuro).
  int deslocamento = 0;
  ConfigMotorista config = const ConfigMotorista();
  late Future<
    ({List<Lancamento> dias, List<Corrida> corridas, ConfigMotorista config})
  >
  _dados;

  Future<
    ({List<Lancamento> dias, List<Corrida> corridas, ConfigMotorista config})
  >
  _carregar() async {
    // Config junto dos dados (30/12): custo configurado entra
    // em margem/custo/km; config de exemplo transitória
    // mostraria custo de outro motorista.
    final dias = await widget.repo.listarLancamentos();
    final corridas = await widget.repo.listarTodasCorridas();
    final cfg = await widget.repo.carregarConfig();
    return (dias: dias, corridas: corridas, config: cfg);
  }

  @override
  void initState() {
    super.initState();
    _dados = _carregar();
    widget.versaoDados?.addListener(_recarregar);
  }

  void _recarregar() {
    if (!mounted) return;
    setState(() {
      _dados = _carregar();
    });
  }

  @override
  void dispose() {
    widget.versaoDados?.removeListener(_recarregar);
    super.dispose();
  }

  /// v58: prévia do card no tema vigente e compartilhamento
  /// como imagem (1080×1350) pro WhatsApp; texto vai junto.
  Future<void> _compartilharResumo(
    BuildContext context, {
    required String intervalo,
    required Kpis kpis,
    required List<PontoGrafico> pontos,
  }) async {
    final chave = GlobalKey();
    final texto = textoResumo(
      intervalo: intervalo,
      liquidoTotal: kpis.liquido,
      brutoTotal: kpis.faturamento,
      gastoTotal: kpis.gasto,
      kmTotal: kpis.km,
      pontos: pontos,
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Resumo pra compartilhar'),
        content: SingleChildScrollView(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: RepaintBoundary(
              key: chave,
              child: CardResumoImagem(
                intervalo: intervalo,
                liquidoTotal: kpis.liquido,
                brutoTotal: kpis.faturamento,
                gastoTotal: kpis.gasto,
                kmTotal: kpis.km,
                pontos: pontos,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.share),
            label: const Text('Compartilhar'),
            onPressed: () async {
              var ok = false;
              try {
                ok = await compartilharCardResumo(chave, texto: texto);
              } catch (_) {
                ok = false;
              }
              if (ctx.mounted) Navigator.pop(ctx);
              if (!ok && context.mounted) {
                _aviso(context, 'Não consegui compartilhar a imagem.');
              }
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<
      ({List<Lancamento> dias, List<Corrida> corridas, ConfigMotorista config})
    >(
      future: _dados,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const EsqueletoCarregamento();
        }
        // v75: erro não vira "sem dados".
        if (snap.hasError) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              secao(context, context.texto('relatorios.titulo')),
              vazio(
                context,
                Icons.error_outline,
                'Não consegui ler os dados do relatório.\n'
                'Isso é erro de leitura, não histórico vazio.',
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('Tentar de novo'),
                onPressed: _recarregar,
              ),
            ],
          );
        }
        final dias = snap.data?.dias ?? [];
        final corridas = snap.data?.corridas ?? [];
        if (dias.isEmpty && corridas.isEmpty) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              secao(context, context.texto('relatorios.titulo')),
              vazio(
                context,
                Icons.bar_chart_outlined,
                'Sem dados para relatório ainda.\nCadastre pelo '
                'menos um lançamento na aba Lançamentos.',
              ),
            ],
          );
        }

        final hoje = hojeIso();
        // Config carregada com os dados; `config` do estado só
        // guarda a troca do dia de pagamento até recarregar.
        final configEfetiva = snap.data?.config ?? config;
        final janela = janelaRelatorio(
          periodo,
          configEfetiva,
          hoje,
          deslocamento: deslocamento,
        );
        // Corridas separam o km do particular; config dá o
        // piso de custo (30/12).
        final dados = agruparNaJanela(dias, janela, corridas: corridas);
        final kpis = calcularKpis(
          dados,
          diasCorridos: janela.diasCorridosDecorridos,
          config: configEfetiva,
        );
        final comparacao = compararJanelaEquivalente(
          dias,
          configEfetiva,
          periodo,
          hoje,
          deslocamento: deslocamento,
          corridas: corridas,
        );
        final reconciliacao = reconciliarFontes(dias, corridas, janela);
        final historico = resumirHistorico(dias, hoje);
        final avisoHistorico = historico.aviso(janela);
        final pontos = pontosGrafico(dados);
        final totalComb = dados.fold(0.0, (a, e) => a + e.comb);
        final totalAlim = dados.fold(0.0, (a, e) => a + e.alim);
        final totalOutros = dados.fold(0.0, (a, e) => a + e.outros);
        final podeCompartilhar = kpis.diasCompletos > 0;
        final agora = widget.agoraFixo ?? DateTime.now();
        final estadoJanela = periodo == PeriodoRelatorio.diario && janela.atual
            ? '${janela.estado} • até '
                  '${agora.hour.toString().padLeft(2, '0')}:'
                  '${agora.minute.toString().padLeft(2, '0')}'
            : janela.estado;

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            secao(
              context,
              janela.titulo,
              subtitulo:
                  '$estadoJanela • métricas só dos '
                  '${kpis.diasCompletos} dias com km lançado'
                  '${kpis.diasSemKm > 0 ? ' • ${kpis.diasSemKm} dias sem km fora das métricas' : ''}',
            ),
            SegmentedButton<PeriodoRelatorio>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: PeriodoRelatorio.diario,
                  label: Text('Diário'),
                ),
                ButtonSegment(
                  value: PeriodoRelatorio.semanal,
                  label: Text('Semanal'),
                ),
                ButtonSegment(
                  value: PeriodoRelatorio.mensal,
                  label: Text('Mensal'),
                ),
                ButtonSegment(
                  value: PeriodoRelatorio.anual,
                  label: Text('Anual'),
                ),
              ],
              selected: {periodo},
              onSelectionChanged: (s) => setState(() {
                periodo = s.first;
                deslocamento = 0;
              }),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  tooltip: 'Período anterior',
                  onPressed: () => setState(() => deslocamento--),
                ),
                Expanded(
                  child: Text(
                    janela.atual
                        ? 'Período atual'
                        : 'Período anterior (${-deslocamento} atrás)',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                if (!janela.atual)
                  TextButton(
                    onPressed: () => setState(() => deslocamento = 0),
                    child: const Text('Atual'),
                  ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  tooltip: 'Próximo período',
                  onPressed: deslocamento < 0
                      ? () => setState(() => deslocamento++)
                      : null,
                ),
              ],
            ),
            if (avisoHistorico != null)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(avisoHistorico),
                ),
              ),
            if (kpis.diasCompletos == 0)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.bar_chart_outlined),
                  title: Text(
                    'Nenhum dia completo (km lançado) em '
                    '${janela.titulo}.',
                  ),
                  subtitle: const Text(
                    'Período vazio não é erro: os indicadores abaixo ficam '
                    'zerados e o compartilhamento fica bloqueado '
                    'até haver dia com km neste período.',
                  ),
                ),
              ),
            EntradaSuave(
              indice: 0,
              child: Row(
                children: [
                  // v75: KPI financeiro sem animação 0→valor
                  // (print imediato pegava número intermediário).
                  metrica(
                    context,
                    'Lucro líquido',
                    brl(kpis.liquido),
                    sub:
                        'Média ${brl(kpis.mediaLiquidoDiaTrabalhado)}/dia '
                        'trabalhado (${kpis.diasCompletos}) • '
                        '${brl(kpis.mediaLiquidoDiaCorrido)}/dia corrido '
                        '(${kpis.diasCorridos})',
                    destaque: true,
                  ),
                  const SizedBox(width: 12),
                  metrica(
                    context,
                    'Faturamento bruto',
                    brl(kpis.faturamento),
                    sub:
                        'Apps ${brl(kpis.brutoApps)} + particular '
                        '${brl(kpis.brutoParticular)} • '
                        '${numeroBr(kpis.km, casas: 1)} km do dia '
                        '(dias completos)',
                  ),
                ],
              ),
            ),
            EntradaSuave(
              indice: 1,
              child: Row(
                children: [
                  metrica(
                    context,
                    'Ganho por km nos apps',
                    brl(kpis.eficiencia),
                    sub:
                        'Apps ÷ ${numeroBr(kpis.kmApps, casas: 1)} km '
                        'sem particular • total '
                        '${brl(kpis.rsKmTotal)}/km do dia',
                  ),
                  const SizedBox(width: 12),
                  metrica(
                    context,
                    'Margem',
                    kpis.margemDefinida
                        ? '${kpis.margem.toStringAsFixed(1).replaceAll('.', ',')}%'
                        : '—',
                    sub:
                        'Custo considerado ${brl(kpis.custoConsiderado)} '
                        '• ${brl(kpis.custoKm)}/km '
                        '(maior: gasto lançado ${brl(kpis.gasto)} ou '
                        'carro+combustível configurado)',
                  ),
                ],
              ),
            ),
            if (periodo != PeriodoRelatorio.semanal)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.compare_arrows_outlined),
                  title: const Text('Comparação equivalente'),
                  subtitle: Text(
                    [
                      comparacao.texto(brl),
                      if (comparacao.kpisMesmoDiaSemanaPassada != null)
                        'Mesmo dia da semana passada: líquido '
                            '${brl(comparacao.kpisMesmoDiaSemanaPassada!.liquido)} '
                            '(${comparacao.kpisMesmoDiaSemanaPassada!.diasCompletos} '
                            'dia completo).',
                    ].join('\n'),
                  ),
                ),
              ),
            if (reconciliacao.diverge)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.warning_amber_outlined),
                  title: const Text(
                    'Os totais das fontes não batem neste período',
                  ),
                  subtitle: Text(
                    'Lançamentos do dia (não-importados): '
                    '${brl(reconciliacao.totalLancamentos)} × corridas '
                    'confirmadas: '
                    '${brl(reconciliacao.totalCorridasConfirmadas)} '
                    '(${reconciliacao.corridasConfirmadas} corridas). '
                    'Diferença de ${brl(reconciliacao.diferenca.abs())}: '
                    'pode ser lançamento manual/edição do dia ou '
                    'consolidação. Confira antes de somar com mapa/CSV '
                    '(km do dia ${numeroBr(reconciliacao.kmLancamentos, casas: 0)} '
                    '× km confirmado dos cards '
                    '${numeroBr(reconciliacao.kmCorridasConfirmadas, casas: 0)}).',
                  ),
                ),
              ),
            if (reconciliacao.pendentes > 0 ||
                reconciliacao.canceladasComTaxa > 0)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.hourglass_empty_outlined),
                  title: const Text('Fora do dinheiro confirmado'),
                  subtitle: Text(
                    [
                      if (reconciliacao.pendentes > 0)
                        '${reconciliacao.pendentes} pendente(s) neste '
                            'período'
                            '${reconciliacao.valorPendente > 0 ? ' (${brl(reconciliacao.valorPendente)} com valor a confirmar)' : ''}'
                            ' — rascunho/pendente/em andamento fora de '
                            'parcial, meta e relatório até confirmar.',
                      if (reconciliacao.canceladasComTaxa > 0)
                        '${reconciliacao.canceladasComTaxa} cancelada(s) '
                            'com taxa não confirmada '
                            '(${brl(reconciliacao.taxaCanceladaFora)}) fora '
                            'dos ganhos: taxa inequívoca do leitor já '
                            'entra fechada; esta espera confirmação.',
                    ].join('\n'),
                  ),
                ),
              ),
            if (kpis.diasSemKm > 0)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.history_outlined),
                  title: const Text('Histórico sem km (fora das métricas)'),
                  subtitle: Text(
                    [
                      if (kpis.diasImportados > 0)
                        'Importado: ${brl(kpis.faturamentoImportado)} '
                            'em ${kpis.diasImportados} dia(s).',
                      if (kpis.diasSemKmManual > 0)
                        'Manual sem km: '
                            '${brl(kpis.faturamentoSemKmManual)} em '
                            '${kpis.diasSemKmManual} dia(s).',
                      'Sem km/despesas — fora de lucro, margem, '
                          'custo por km e ganho por km.',
                    ].join('\n'),
                  ),
                ),
              ),
            secao(context, 'Ponto de equilíbrio — sempre ciclo atual'),
            EntradaSuave(
              indice: 2,
              child: _PontoEquilibrioCard(
                dias: dias,
                config: configEfetiva,
                aoMudarVencimento: (dia) async {
                  final nova = configEfetiva.copyWith(diaVencimentoSemana: dia);
                  setState(() => config = nova);
                  await widget.repo.salvarConfig(nova);
                  _recarregar();
                },
              ),
            ),
            secao(context, 'Ciclo atual × anterior — dias equivalentes'),
            EntradaSuave(
              indice: 3,
              child: _ComparativoCicloCard(
                dias: dias,
                config: configEfetiva,
                corridas: corridas,
              ),
            ),
            secao(context, 'Melhor dia da semana — histórico inteiro'),
            EntradaSuave(
              indice: 4,
              child: _MelhorDiaCard(dias: dias, corridas: corridas),
            ),
            secao(context, 'Lucro líquido — ${janela.titulo}'),
            EntradaSuave(
              indice: 4,
              child: _GraficoBarras(
                rotulos: dados.map((e) => e.label).toList(),
                valores: dados.map((e) => e.liquido).toList(),
                temDados: dados.map((e) => e.ativoOperacional).toList(),
              ),
            ),
            secao(context, 'R\$/km dos apps — ${janela.titulo}'),
            EntradaSuave(indice: 4, child: GraficoRsKm(pontos: pontos)),
            secao(context, 'Bruto × gasto — ${janela.titulo}'),
            EntradaSuave(indice: 4, child: GraficoBrutoGasto(pontos: pontos)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.image_outlined),
                    label: const Text('Compartilhar imagem'),
                    onPressed: podeCompartilhar
                        ? () => _compartilharResumo(
                            context,
                            intervalo: janela.titulo,
                            kpis: kpis,
                            pontos: pontos,
                          )
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.copy),
                    label: const Text('Copiar texto'),
                    onPressed: podeCompartilhar
                        ? () async {
                            await Clipboard.setData(
                              ClipboardData(
                                text: textoResumo(
                                  intervalo: janela.titulo,
                                  liquidoTotal: kpis.liquido,
                                  brutoTotal: kpis.faturamento,
                                  gastoTotal: kpis.gasto,
                                  kmTotal: kpis.km,
                                  pontos: pontos,
                                ),
                              ),
                            );
                            if (context.mounted) {
                              _aviso(context, 'Resumo copiado.');
                            }
                          }
                        : null,
                  ),
                ),
              ],
            ),
            if (!podeCompartilhar)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Compartilhamento bloqueado: sem dia completo '
                  'neste período, o resumo seria zero disfarçado.',
                ),
              ),
            const SizedBox(height: 8),
            secao(context, 'Mapa de bairros e horários'),
            Card(
              child: ListTile(
                leading: const Icon(Icons.map_outlined),
                title: const Text('Fluxo da cidade por bairro e horário'),
                subtitle: const Text(
                  'Onde há mais chamadas e qual o ganho por km e por hora das '
                  'corridas confirmadas, por origem '
                  '(Uber/99/Particular).',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  RotaSuave(
                    builder: (_) => TelaMapaBairros(
                      repo: widget.repo,
                      versaoDados: widget.versaoDados,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            secao(context, 'Composição dos custos — ${janela.titulo}'),
            EntradaSuave(
              indice: 4,
              child: _BarraCustos(
                comb: totalComb,
                alim: totalAlim,
                outros: totalOutros,
              ),
            ),
            const SizedBox(height: 8),
            secao(context, 'Resumo do período — ${janela.titulo}'),
            Card(
              child: Column(
                children: [
                  // Mais recente primeiro (antes o atual ficava
                  // no fim da lista).
                  for (var i = dados.length - 1; i >= 0; i--) ...[
                    if (i < dados.length - 1)
                      const Divider(indent: 16, endIndent: 16),
                    ListTile(
                      dense: true,
                      title: Text(dados[i].label),
                      subtitle: Text(
                        dados[i].ativoOperacional
                            ? 'Fatur. ${brl(dados[i].bruto)} • '
                                  'Lucro ${brl(dados[i].liquido)} • '
                                  '${dados[i].km > 0 ? '${brl(dados[i].appsKm)}/km apps (sem km particular) • ${brl(dados[i].rsKmTotal)}/km total' : 'km não registrado'}'
                                  '${dados[i].diasSemKm > 0 ? ' • sem km ${brl(dados[i].faturamentoSemKm)} (${dados[i].diasSemKm} dias, fora das métricas)' : ''}'
                            : 'Sem dia completo'
                                  '${dados[i].diasSemKm > 0 ? ' • sem km ${brl(dados[i].faturamentoSemKm)} (${dados[i].diasSemKm} dias, fora das métricas)' : ''}',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Barra do ponto de equilíbrio do ciclo 6+1: 6 dias de trabalho
/// e o 7º é o pagamento (vencimento semanal definido pelo usuário,
/// padrão segunda, ciclo terça–domingo). Bruto dos 6 dias contra
/// custo do carro da semana + combustível lançado nesses dias.
class _PontoEquilibrioCard extends StatelessWidget {
  final List<Lancamento> dias;
  final ConfigMotorista config;
  final ValueChanged<int> aoMudarVencimento;
  const _PontoEquilibrioCard({
    required this.dias,
    required this.config,
    required this.aoMudarVencimento,
  });

  static const _nomesDia = {
    DateTime.monday: 'Segunda',
    DateTime.tuesday: 'Terça',
    DateTime.wednesday: 'Quarta',
    DateTime.thursday: 'Quinta',
    DateTime.friday: 'Sexta',
    DateTime.saturday: 'Sábado',
    DateTime.sunday: 'Domingo',
  };

  String _ddMM(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final eq = calcularPontoEquilibrioSemana(dias, config, hojeIso());
    final pagamento = eq.diasRestantes == 0
        ? 'pagamento hoje (${_ddMM(eq.vencimento)})'
        : eq.diasRestantes == 1
        ? 'pagamento amanhã (${_ddMM(eq.vencimento)})'
        : 'pagamento em ${eq.diasRestantes} dias (${_ddMM(eq.vencimento)})';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    eq.atingido
                        ? 'Equilíbrio atingido'
                        : 'Faltam ${brl(eq.falta)}',
                    style: tema.textTheme.titleMedium,
                  ),
                ),
                Text(
                  '${eq.percentual.toStringAsFixed(1).replaceAll('.', ',')}%',
                  style: tema.textTheme.titleMedium?.copyWith(
                    color: tema.colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            BarraProgressoAnimada(
              fracao: eq.fracao,
              cor: tema.colorScheme.primary,
              fundo: tema.colorScheme.outline.withValues(alpha: 0.35),
            ),
            const SizedBox(height: 10),
            Text(
              'Ciclo de trabalho ${_ddMM(eq.inicioCiclo)} a '
              '${_ddMM(eq.fimTrabalho)} (6 dias) • $pagamento',
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Bruto do ciclo ${brl(eq.brutoSemana)} de '
              '${brl(eq.alvo)} (carro ${brl(eq.custoCarro)} + '
              'combustível ${brl(eq.combustivelSemana)})',
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Base: bruto real do ciclo (inclui dia sem km '
              'lançado, sem futuro) contra carro + combustível. '
              'Não é o '
              'balanço de saldo em conta. Período fixo: ciclo '
              'atual, independente da aba acima.',
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Dia do pagamento semanal',
                    style: tema.textTheme.bodyMedium,
                  ),
                ),
                DropdownButton<int>(
                  value: config.diaVencimentoSemana,
                  items: [
                    for (var d = DateTime.monday; d <= DateTime.sunday; d++)
                      DropdownMenuItem(value: d, child: Text(_nomesDia[d]!)),
                  ],
                  onChanged: (d) {
                    if (d != null) aoMudarVencimento(d);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Melhor dia da semana por R$/km dos apps (médio ponderado;
/// particular/bônus fora), com a lista dos
/// dias que têm lançamento.
class _MelhorDiaCard extends StatelessWidget {
  final List<Lancamento> dias;
  final List<Corrida> corridas;
  const _MelhorDiaCard({required this.dias, this.corridas = const []});

  static const _nomes = {
    DateTime.monday: 'Segunda',
    DateTime.tuesday: 'Terça',
    DateTime.wednesday: 'Quarta',
    DateTime.thursday: 'Quinta',
    DateTime.friday: 'Sexta',
    DateTime.saturday: 'Sábado',
    DateTime.sunday: 'Domingo',
  };

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    // Janela própria declarada: histórico inteiro até hoje
    // (futuro fora), melhor só com amostra mínima de 2 dias.
    final lista = rendimentoPorDiaSemana(
      dias,
      hojeIso: hojeIso(),
      corridas: corridas,
    );
    final melhor = melhorDiaSemana(
      dias,
      hojeIso: hojeIso(),
      amostraMinima: 2,
      corridas: corridas,
    );
    if (lista.isEmpty) {
      return vazio(
        context,
        Icons.emoji_events_outlined,
        'Sem km lançado ainda para comparar os dias.',
      );
    }
    final maximo = lista.map((e) => e.appsKm.abs()).fold(0.0, math.max);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.emoji_events_outlined,
                  color: tema.colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    melhor == null
                        ? 'Amostra pequena: nenhum dia da semana com '
                              '2+ dias completos ainda — sem coroar '
                              'um dia único.'
                        : '${_nomes[melhor.diaSemana]} rende mais: '
                              '${brl(melhor.appsKm)}/km apps '
                              '(${melhor.dias} dias)',
                    style: tema.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final r in lista)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 64,
                      child: Text(
                        _nomes[r.diaSemana]!,
                        style: tema.textTheme.bodyMedium?.copyWith(
                          fontWeight: r.diaSemana == melhor?.diaSemana
                              ? FontWeight.w800
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                    Expanded(
                      child: BarraProgressoAnimada(
                        fracao: maximo > 0
                            ? (r.appsKm.abs() / maximo).clamp(0.0, 1.0)
                            : 0,
                        altura: 9,
                        cor: r.diaSemana == melhor?.diaSemana
                            ? tema.colorScheme.primary
                            : tema.colorScheme.onSurfaceVariant.withValues(
                                alpha: 0.55,
                              ),
                        fundo: tema.colorScheme.outline.withValues(alpha: 0.35),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${brl(r.appsKm)}/km (${r.dias}d)',
                      style: tema.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(
              'Ganho por km nos apps (ganho ÷ km sem particular), histórico '
              'inteiro até hoje; (Nd) = dias completos na amostra.',
              style: tema.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// Comparativo do ciclo 6+1 atual (até hoje) × ciclo
/// anterior truncado nos mesmos dias decorridos (v75:
/// equivalente, com datas; antes era semana seg–dom parcial
/// contra completa, ignorando a janela e o ciclo dele).
class _ComparativoCicloCard extends StatelessWidget {
  final List<Lancamento> dias;
  final ConfigMotorista config;
  final List<Corrida> corridas;
  const _ComparativoCicloCard({
    required this.dias,
    required this.config,
    this.corridas = const [],
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final comp = compararJanelaEquivalente(
      dias,
      config,
      PeriodoRelatorio.semanal,
      hojeIso(),
      corridas: corridas,
    );
    final atual = comp.kpisAtual;
    final anterior = comp.kpisAnterior;
    Widget linha(
      String nome,
      String valorAtual,
      String valorAnterior,
      double? variacao,
      bool subirEhBom,
    ) {
      final cor = variacao == null || variacao == 0
          ? tema.colorScheme.onSurfaceVariant
          : (variacao > 0) == subirEhBom
          ? tema.cores.lucro
          : tema.cores.prejuizo;
      final seta = variacao == null
          ? 'sem base'
          : '${variacao > 0
                    ? '▲'
                    : variacao < 0
                    ? '▼'
                    : '•'} '
                '${variacao.abs().toStringAsFixed(1).replaceAll('.', ',')}%';
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nome,
                    style: tema.textTheme.bodyMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'antes $valorAnterior',
                    style: tema.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              valorAtual,
              style: tema.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 70,
              child: Text(
                seta,
                textAlign: TextAlign.end,
                style: TextStyle(
                  color: cor,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${comp.atual.titulo} (${comp.atual.estado}) × '
                  'ciclo anterior equivalente '
                  '(${comp.rotuloAnteriorEquivalente}). Só dias '
                  'completos: ${atual.diasCompletos} neste ciclo, '
                  '${anterior.diasCompletos} no anterior. '
                  'Importado/sem km e futuro fora.',
                  style: tema.textTheme.bodySmall,
                ),
              ),
            ),
            linha(
              'Ganho líquido',
              brl(atual.liquido),
              brl(anterior.liquido),
              ComparativoSemanal.variacao(atual.liquido, anterior.liquido),
              true,
            ),
            const Divider(),
            linha(
              'KM rodados',
              '${numeroBr(atual.km, casas: 0)} km',
              '${numeroBr(anterior.km, casas: 0)} km',
              ComparativoSemanal.variacao(atual.km, anterior.km),
              true,
            ),
            const Divider(),
            linha(
              'Custo por km (gasto ÷ km)',
              brl(atual.custoKm),
              brl(anterior.custoKm),
              ComparativoSemanal.variacao(atual.custoKm, anterior.custoKm),
              false,
            ),
          ],
        ),
      ),
    );
  }
}

/// Tipo de gráfico escolhido pelo motorista, valendo para o app
/// inteiro (persistido no aparelho): 'barras', 'pizza' ou 'linha'.
final graficoTipoNotifier = ValueNotifier<String>('barras');
bool _graficoTipoCarregado = false;

Future<void> _carregarGraficoTipo() async {
  if (_graficoTipoCarregado) return;
  _graficoTipoCarregado = true;
  graficoTipoNotifier.value = await Preferencias().graficoTipo();
}

/// Seletor rápido de tipo de gráfico (ícones segmentados), no
/// próprio card. Troca instantânea e sincroniza todos os gráficos.
class _SeletorGrafico extends StatelessWidget {
  const _SeletorGrafico();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: graficoTipoNotifier,
      builder: (context, tipo, _) => SegmentedButton<String>(
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        segments: const [
          ButtonSegment(
            value: 'barras',
            icon: Icon(Icons.bar_chart, size: 18),
            tooltip: 'Barras',
          ),
          ButtonSegment(
            value: 'pizza',
            icon: Icon(Icons.pie_chart_outline, size: 18),
            tooltip: 'Pizza (rosca)',
          ),
          ButtonSegment(
            value: 'linha',
            icon: Icon(Icons.show_chart, size: 18),
            tooltip: 'Linha',
          ),
        ],
        selected: {tipo},
        onSelectionChanged: (s) async {
          graficoTipoNotifier.value = s.first;
          await Preferencias().salvarGraficoTipo(s.first);
        },
      ),
    );
  }
}

/// Rosca (pizza) desenhada à mão: fatias proporcionais, total no
/// centro e legenda com nome, % e valor em R$ ao lado.
class _Rosca extends StatelessWidget {
  final List<String> rotulos;
  final List<double> valores;
  final List<Color>? cores;
  const _Rosca({required this.rotulos, required this.valores, this.cores});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    // v75: rosca só fatia positivo; centro declara SOMA
    // POSITIVA (não TOTAL) e negativo aparece listado fora.
    final total = valores.where((v) => v > 0).fold(0.0, (a, e) => a + e);
    if (total <= 0) {
      return vazio(
        context,
        Icons.pie_chart_outline,
        'Sem valores positivos para o gráfico neste período.',
      );
    }
    final temNegativo = valores.any((v) => v < 0);
    return Row(
      children: [
        SizedBox(
          width: 150,
          height: 150,
          child: Stack(
            alignment: Alignment.center,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: 1),
                duration: reduzirAnimacoes(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 1200),
                curve: Curves.easeOutCubic,
                builder: (context, progresso, _) => CustomPaint(
                  size: const Size(150, 150),
                  painter: _RoscaPainter(
                    valores,
                    cores ?? tema.cores.grafico,
                    tema.colorScheme.surface,
                    progresso: progresso,
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    temNegativo ? 'SOMA POSITIVA' : 'TOTAL',
                    style: tema.textTheme.labelSmall,
                  ),
                  Text(
                    brl(total),
                    style: tema.textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < valores.length; i++)
                if (valores[i] < 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text(
                      '▼ ${rotulos[i]}: ${brl(valores[i])} '
                      '(fora da rosca)',
                      style: tema.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              for (var i = 0; i < valores.length; i++)
                if (valores[i] > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color:
                                (cores ?? tema.cores.grafico)[i %
                                    (cores ?? tema.cores.grafico).length],
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                rotulos[i],
                                style: tema.textTheme.bodyMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '${(valores[i] / total * 100).toStringAsFixed(1).replaceAll('.', ',')}% • ${brl(valores[i])}',
                                style: tema.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: tema.colorScheme.onSurface,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RoscaPainter extends CustomPainter {
  final List<double> valores;
  final List<Color> cores;
  final Color separador;
  final double progresso;
  _RoscaPainter(this.valores, this.cores, this.separador, {this.progresso = 1});

  @override
  void paint(Canvas canvas, Size size) {
    final total = valores.where((v) => v > 0).fold(0.0, (a, e) => a + e);
    if (total <= 0) return;
    final rect = Offset.zero & size;
    var inicio = -math.pi / 2;
    for (var i = 0; i < valores.length; i++) {
      if (valores[i] <= 0) continue;
      final varredura = valores[i] / total * 2 * math.pi * progresso;
      final tinta = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 26
        ..color = cores[i % cores.length];
      canvas.drawArc(rect.deflate(14), inicio, varredura, false, tinta);
      inicio += varredura;
    }
  }

  @override
  bool shouldRepaint(_RoscaPainter old) =>
      old.valores != valores ||
      old.cores != cores ||
      old.progresso != progresso;
}

/// Linha/área de evolução desenhada à mão, com grade, pontos e
/// rótulos de valor; toque numa coluna mostra o detalhe.
class _GraficoLinha extends StatelessWidget {
  final List<String> rotulos;
  final List<double> valores;
  final int? selecionado;
  final ValueChanged<int> aoTocar;
  const _GraficoLinha({
    required this.rotulos,
    required this.valores,
    required this.selecionado,
    required this.aoTocar,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return SizedBox(
      height: 190,
      child: Stack(
        children: [
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: reduzirAnimacoes(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 1200),
              curve: Curves.easeOutCubic,
              builder: (context, progresso, _) => CustomPaint(
                painter: _LinhaPainter(
                  valores,
                  tema.colorScheme.primary,
                  tema.colorScheme.outline.withValues(alpha: 0.55),
                  selecionado,
                  progresso: progresso,
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < valores.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => aoTocar(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          rotulos[i],
                          style: tema.textTheme.bodySmall?.copyWith(
                            fontSize: 10.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LinhaPainter extends CustomPainter {
  final List<double> valores;
  final Color cor;
  final Color grade;
  final int? selecionado;
  final double progresso;
  _LinhaPainter(
    this.valores,
    this.cor,
    this.grade,
    this.selecionado, {
    this.progresso = 1,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (valores.isEmpty) return;
    const topo = 18.0;
    const base = 26.0;
    final altura = size.height - topo - base;
    final maximo = valores.reduce(math.max);
    final minimo = math.min(0.0, valores.reduce(math.min));
    final faixa = (maximo - minimo) == 0 ? 1.0 : maximo - minimo;
    double x(int i) => valores.length == 1
        ? size.width / 2
        : size.width * (i + 0.5) / valores.length;
    double y(double v) => topo + altura * (1 - (v - minimo) / faixa);
    final tintaGrade = Paint()
      ..color = grade
      ..strokeWidth = 1;
    for (final f in [0.0, 0.5, 1.0]) {
      final gy = topo + altura * f;
      canvas.drawLine(Offset(0, gy), Offset(size.width, gy), tintaGrade);
    }
    final pontos = [
      for (var i = 0; i < valores.length; i++) Offset(x(i), y(valores[i])),
    ];
    // v75: linha do zero explícita quando há negativo.
    if (minimo < 0) {
      final zeroPaint = Paint()
        ..color = grade
        ..strokeWidth = 1.5;
      canvas.drawLine(Offset(0, y(0)), Offset(size.width, y(0)), zeroPaint);
    }
    // Revela linha/área da esquerda para a direita.
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * progresso, size.height));
    if (pontos.length > 1) {
      final baseZero = y(0).clamp(topo, topo + altura);
      final area = Path()..moveTo(pontos.first.dx, baseZero);
      for (final p in pontos) {
        area.lineTo(p.dx, p.dy);
      }
      area
        ..lineTo(pontos.last.dx, baseZero)
        ..close();
      canvas.drawPath(area, Paint()..color = cor.withValues(alpha: 0.16));
      final linha = Path()..moveTo(pontos.first.dx, pontos.first.dy);
      for (final p in pontos.skip(1)) {
        linha.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        linha,
        Paint()
          ..color = cor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }
    for (var i = 0; i < pontos.length; i++) {
      canvas.drawCircle(
        pontos[i],
        selecionado == i ? 7 : 4.5,
        Paint()..color = cor,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LinhaPainter old) =>
      old.valores != valores ||
      old.selecionado != selecionado ||
      old.progresso != progresso;
}

/// Gráfico do lucro por período (barras/rosca/linha conforme a preferência): grade discreta com
/// valores em R$ no eixo, barras na cor da marca (âmbar quando
/// negativo), rótulo de valor em cada barra e toque numa barra
/// mostra o detalhe embaixo. Sem dados, estado vazio bonito.
class _GraficoBarras extends StatefulWidget {
  final List<String> rotulos;
  final List<double> valores;

  /// Bucket sem dia completo: lacuna declarada, não zero.
  final List<bool>? temDados;
  const _GraficoBarras({
    required this.rotulos,
    required this.valores,
    this.temDados,
  });

  @override
  State<_GraficoBarras> createState() => _GraficoBarrasState();
}

class _GraficoBarrasState extends State<_GraficoBarras> {
  int? _selecionado;

  @override
  void initState() {
    super.initState();
    _carregarGraficoTipo();
  }

  String _compacto(double v) {
    final sinal = v < 0 ? '-' : '';
    final a = v.abs();
    if (a >= 1000) {
      return '${sinal}R\$ ${numeroBr(a / 1000, casas: 1)} mil';
    }
    return brl(v);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final valores = widget.valores;
    bool temDado(int i) => widget.temDados?[i] ?? true;
    final comDados = [
      for (var i = 0; i < valores.length; i++)
        if (temDado(i)) valores[i],
    ];
    if (comDados.isEmpty) {
      return vazio(
        context,
        Icons.bar_chart_outlined,
        'Sem dia completo neste período para calcular o lucro.',
      );
    }
    final maxPos = comDados.fold(0.0, (a, v) => v > a ? v : a);
    final maxNeg = comDados.fold(0.0, (a, v) => -v > a ? -v : a);
    final maximo = math.max(maxPos, maxNeg);
    const alturaArea = 120.0;
    final sel = _selecionado;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Eixo zero • máx. ${_compacto(maximo)} • toque p/ valor',
                    style: tema.textTheme.bodySmall,
                  ),
                ),
                const _SeletorGrafico(),
              ],
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<String>(
              valueListenable: graficoTipoNotifier,
              builder: (context, tipo, _) {
                if (tipo == 'pizza') {
                  return _Rosca(
                    rotulos: widget.rotulos,
                    valores: [for (final v in valores) v > 0 ? v : 0.0],
                  );
                }
                if (tipo == 'linha') {
                  return _GraficoLinha(
                    rotulos: widget.rotulos,
                    valores: valores,
                    selecionado: sel,
                    aoTocar: (i) =>
                        setState(() => _selecionado = sel == i ? null : i),
                  );
                }
                final faixa = maxPos + maxNeg;
                final zeroY = faixa > 0
                    ? alturaArea * (maxPos / faixa)
                    : alturaArea / 2;
                return SizedBox(
                  height: alturaArea + 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: valores.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, i) {
                      final v = valores[i];
                      final h = faixa > 0
                          ? math.max((v.abs() / faixa) * alturaArea, 3.0)
                          : 3.0;
                      final cor = v >= 0
                          ? tema.cores.lucro
                          : tema.cores.prejuizo;
                      final ativo = sel == null || sel == i;
                      return GestureDetector(
                        onTap: temDado(i)
                            ? () => setState(
                                () => _selecionado = sel == i ? null : i,
                              )
                            : null,
                        child: SizedBox(
                          width: 56,
                          child: Column(
                            children: [
                              SizedBox(
                                height: alturaArea + 22,
                                child: Stack(
                                  children: [
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      top: 22 + zeroY,
                                      child: Divider(
                                        height: 1,
                                        color: tema.colorScheme.outline
                                            .withValues(alpha: 0.8),
                                      ),
                                    ),
                                    if (temDado(i)) ...[
                                      Positioned(
                                        left: 0,
                                        right: 0,
                                        top: v >= 0
                                            ? math.max(22 + zeroY - h - 18, 0)
                                            : 22 + zeroY + h + 2,
                                        child: Text(
                                          _compacto(v),
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: ativo
                                                ? tema.colorScheme.onSurface
                                                : tema
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Positioned(
                                        left: 13,
                                        top: v >= 0
                                            ? 22 + zeroY - h
                                            : 22 + zeroY,
                                        child: Container(
                                          height: h,
                                          width: 30,
                                          decoration: BoxDecoration(
                                            color: cor.withValues(
                                              alpha: ativo ? 1 : 0.35,
                                            ),
                                            borderRadius: v >= 0
                                                ? const BorderRadius.vertical(
                                                    top: Radius.circular(8),
                                                  )
                                                : const BorderRadius.vertical(
                                                    bottom: Radius.circular(8),
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ] else
                                      Positioned(
                                        left: 0,
                                        right: 0,
                                        top: 22 + zeroY - 16,
                                        child: Text(
                                          'sem dia\ncompleto',
                                          textAlign: TextAlign.center,
                                          style: tema.textTheme.bodySmall
                                              ?.copyWith(fontSize: 9),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                widget.rotulos[i],
                                style: tema.textTheme.bodySmall?.copyWith(
                                  fontSize: 10.5,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
            ValueListenableBuilder<String>(
              valueListenable: graficoTipoNotifier,
              builder: (context, tipo, _) =>
                  tipo == 'pizza' && valores.any((v) => v < 0)
                  ? Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Negativos fora da rosca, listados na legenda; '
                        'centro é a soma positiva.',
                        style: tema.textTheme.bodySmall,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            if (sel != null && sel < valores.length) ...[
              const SizedBox(height: 8),
              Text(
                '${widget.rotulos[sel]}: lucro líquido de ${brl(valores[sel])}',
                style: tema.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Composição dos custos: barra arredondada por categoria com
/// legenda (nome, % e valor em R$), nas cores dos dois temas.
class _BarraCustos extends StatelessWidget {
  final double comb;
  final double alim;
  final double outros;
  const _BarraCustos({
    required this.comb,
    required this.alim,
    required this.outros,
  });

  @override
  Widget build(BuildContext context) {
    _carregarGraficoTipo();
    final tema = Theme.of(context);
    final total = comb + alim + outros;
    if (total <= 0) {
      return vazio(
        context,
        Icons.pie_chart_outline,
        'Sem custos registrados neste período.',
      );
    }
    Widget linha(String nome, double valor, Color cor) {
      final pct = valor / total;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(nome, style: tema.textTheme.bodyMedium)),
                Text(
                  '${(pct * 100).toStringAsFixed(1).replaceAll('.', ',')}% • ${brl(valor)}',
                  style: tema.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            BarraProgressoAnimada(
              fracao: pct,
              altura: 10,
              cor: cor,
              fundo: tema.colorScheme.outline.withValues(alpha: 0.35),
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Total ${brl(total)}',
                    style: tema.textTheme.bodySmall,
                  ),
                ),
                const _SeletorGrafico(),
              ],
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<String>(
              valueListenable: graficoTipoNotifier,
              builder: (context, tipo, _) {
                if (tipo == 'pizza') {
                  return _Rosca(
                    rotulos: const [
                      'Combustível',
                      'Alimentação',
                      'Outras despesas',
                    ],
                    valores: [comb, alim, outros],
                    cores: [
                      tema.cores.grafico[1],
                      tema.cores.grafico[2],
                      tema.cores.grafico[3],
                    ],
                  );
                }
                if (tipo == 'linha') {
                  // v75: categoria não é série temporal — linha
                  // ligando combustível→alimentação inventava
                  // tendência. Mostra barras e declara.
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Linha não se aplica a categorias de custo; '
                        'mostrando barras.',
                        style: tema.textTheme.bodySmall,
                      ),
                      linha('Combustível', comb, tema.cores.grafico[1]),
                      linha('Alimentação', alim, tema.cores.grafico[2]),
                      linha('Outras despesas', outros, tema.cores.grafico[3]),
                    ],
                  );
                }
                return Column(
                  children: [
                    linha('Combustível', comb, tema.cores.grafico[1]),
                    linha('Alimentação', alim, tema.cores.grafico[2]),
                    linha('Outras despesas', outros, tema.cores.grafico[3]),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

Widget _linhaCusto(
  BuildContext context,
  String nome,
  String? detalhe,
  String valor, {
  bool ultima = false,
}) {
  final tema = Theme.of(context);
  return Container(
    padding: const EdgeInsets.symmetric(vertical: 10),
    decoration: ultima
        ? null
        : BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: tema.colorScheme.outline.withValues(alpha: 0.6),
              ),
            ),
          ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(nome, style: tema.textTheme.bodyMedium)),
            Text(
              valor,
              style: tema.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        if (detalhe != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(detalhe, style: tema.textTheme.bodySmall),
          ),
      ],
    ),
  );
}

// ---------------- Orçamento ----------------
