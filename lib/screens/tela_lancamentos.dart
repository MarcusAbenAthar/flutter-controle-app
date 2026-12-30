part of 'telas.dart';

class TelaLancamentos extends StatefulWidget {
  final ControleRepository repo;

  /// Quando a aba Dirigindo (voz) lança algo, recarrega a lista.
  final ValueNotifier<int>? versaoDados;

  /// Atalho do aviso de configuração de exemplo (v53) pra aba
  /// Orçamento, onde os custos são ajustados.
  final VoidCallback? aoConfigurarCustos;

  /// Navegação 30/12: na aba Hoje só o resumo do dia (número,
  /// meta, estado do leitor) — formulário, copiloto e histórico
  /// continuam na tela interna de lançamentos, sem perder nada.
  final bool somenteResumo;
  const TelaLancamentos({
    super.key,
    required this.repo,
    this.versaoDados,
    this.aoConfigurarCustos,
    this.somenteResumo = false,
  });

  @override
  State<TelaLancamentos> createState() => _TelaLancamentosState();
}

class _TelaLancamentosState extends State<TelaLancamentos>
    with WidgetsBindingObserver {
  final bruto = TextEditingController();
  final km = TextEditingController();
  final comb = TextEditingController();
  final alim = TextEditingController();
  final outros = TextEditingController();
  final bonus = TextEditingController();
  final corridaValor = TextEditingController();
  final kmFinal = TextEditingController();
  String dataSelecionada = hojeIso();
  bool modoEdicao = false;
  // v79: km carregado no formulário; salvar sem mexer no km
  // não congela a soma automática como se fosse manual.
  double _kmCarregado = 0;
  bool _kmManualCarregado = false;
  List<Lancamento> historico = [];
  int qtdCorridasHoje = 0;
  List<Corrida> corridasHoje = [];

  /// Todas as corridas, para separar o km do particular do
  /// R$/km dos apps em cada dia (30/12).
  List<Corrida> todasCorridas = [];
  double metaDia = 600;
  ConfigMotorista config = const ConfigMotorista();
  EstadoLeitor? estadoLeitorHome;
  String resumoDoLeitor = '';
  Copiloto? _copilotoCache;
  String _copilotoChave = '';

  @override
  void initState() {
    super.initState();
    // v56 desempenho: digitar não reconstrói a tela inteira
    // (histórico + copiloto a cada tecla). Só a linha de
    // métricas do dia editado escuta os controladores.
    widget.versaoDados?.addListener(_aoMudarDadosExternos);
    WidgetsBinding.instance.addObserver(this);
    _carregar();
  }

  void _aoMudarDadosExternos() {
    // Só repovoa o formulário se ele estiver mostrando o dia de hoje,
    // para não apagar uma edição de outra data em andamento.
    _carregar(preencherFormulario: dataSelecionada == hojeIso());
  }

  @override
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    // v83: voltou das configurações do Android — o estado
    // do leitor na tela principal tem que refletir na hora
    // (ligou lá, mostra ligada aqui, sem reabrir o app).
    if (estado == AppLifecycleState.resumed) _carregar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.versaoDados?.removeListener(_aoMudarDadosExternos);
    super.dispose();
  }

  Future<void> _carregar({bool preencherFormulario = true}) async {
    // v56 desempenho: 6 leituras em paralelo, não em fila —
    // a home é a tela entre corridas, número tem que vir já.
    final leituras = await Future.wait<Object?>([
      widget.repo.listarLancamentos(),
      widget.repo.listarCorridas(hojeIso()),
      Preferencias().metaDia(),
      widget.repo.carregarConfig(),
      ServicoLeituraCorrida().estadoLeitor(),
      widget.repo.listarTodasCorridas(),
    ]);
    final items = leituras[0] as List<Lancamento>;
    final corridas = leituras[1] as List<Corrida>;
    final meta = leituras[2] as double;
    final cfg = leituras[3] as ConfigMotorista;
    final estadoLeitor = leituras[4] as EstadoLeitor;
    final todas = leituras[5] as List<Corrida>;
    if (!mounted) return;
    setState(() {
      historico = items;
      qtdCorridasHoje = corridas.length;
      corridasHoje = corridas;
      todasCorridas = todas;
      metaDia = meta;
      config = cfg;
      estadoLeitorHome = estadoLeitor;
      resumoDoLeitor = resumoLeitor(todas, DateTime.now());
    });
    if (preencherFormulario) _prepararData(dataSelecionada, items);
  }

  /// Avisa as outras abas que os dados mudaram. Sem isto,
  /// Relatórios (vivo no IndexedStack) ficava com o snapshot
  /// de antes do salvar: particular e km novos sumiam da tela
  /// até outra mutação disparar o recarregamento (30/12).
  void _avisarOutrasAbas() {
    final v = widget.versaoDados;
    if (v != null) v.value++;
  }

  /// Igual ao web: selecionar uma data com lançamento entra em edição;
  /// sem lançamento, formulário limpo para salvar o dia.
  void _prepararData(String data, [List<Lancamento>? items]) {
    final lista = items ?? historico;
    final registro = lista.where((e) => e.data == data).firstOrNull;
    setState(() {
      dataSelecionada = data;
      modoEdicao = registro != null;
      bruto.text = fmtCampo(registro?.bruto ?? 0);
      km.text = fmtCampo(registro?.km ?? 0, casas: 1);
      _kmCarregado = registro?.km ?? 0;
      _kmManualCarregado = registro?.kmManual ?? false;
      comb.text = fmtCampo(registro?.combustivel ?? 0);
      alim.text = fmtCampo(registro?.alimentacao ?? 0);
      outros.text = fmtCampo(registro?.outros ?? 0);
      bonus.text = fmtCampo(registro?.bonus ?? 0);
    });
  }

  Lancamento get _atual => Lancamento(
    data: dataSelecionada,
    bruto: parseNum(bruto.text),
    km: parseNum(km.text),
    // v79: km editado à mão vira manual (não reverte);
    // km intacto preserva a origem que já tinha.
    kmManual: (parseNum(km.text) - _kmCarregado).abs() > 0.001
        ? parseNum(km.text) > 0
        : _kmManualCarregado,
    combustivel: parseNum(comb.text),
    alimentacao: parseNum(alim.text),
    outros: parseNum(outros.text),
    bonus: parseNum(bonus.text),
  );

  Future<void> _escolherData() async {
    final atual = DateTime.tryParse(dataSelecionada) ?? DateTime.now();
    final escolhida = await showDatePicker(
      context: context,
      initialDate: atual,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (escolhida == null) return;
    final iso =
        '${escolhida.year.toString().padLeft(4, '0')}-${escolhida.month.toString().padLeft(2, '0')}-${escolhida.day.toString().padLeft(2, '0')}';
    _prepararData(iso);
  }

  String _textoExportacao() {
    final buffer = StringBuffer('*Controle Diário*\n\n');
    for (final d in historico) {
      if (!d.completo) {
        // v30: dia importado/sem km não finge líquido nem
        // R$/km na exportação.
        buffer.writeln(
          '📅 ${d.data} - Ganhos R\$${numeroBr(d.totalBruto, casas: 2)} | km não registrado${d.importado ? ' (histórico importado ${d.origemImportada}, sem km/despesas)' : ''}',
        );
        continue;
      }
      buffer.writeln(
        '📅 ${d.data} - Apps R\$${numeroBr(d.bruto, casas: 2)} | Partic./bônus R\$${numeroBr(d.bonus, casas: 2)} | Comb R\$${numeroBr(d.combustivel, casas: 2)} | Alim R\$${numeroBr(d.alimentacao, casas: 2)} | Outras desp. R\$${numeroBr(d.outros, casas: 2)} | Gasto R\$${numeroBr(d.gasto, casas: 2)} | Líq R\$${numeroBr(d.liquido, casas: 2)} | ${numeroBr(d.km, casas: 1)}km | R\$/km apps R\$${numeroBr(appsKmDoDia(d, todasCorridas), casas: 2)}',
      );
    }
    final completos = historico.where((e) => e.completo);
    final total = completos.fold(0.0, (a, e) => a + e.liquido);
    buffer.writeln('\n💰 Total líquido (dias com km lançado): ${brl(total)}');
    final semKm = historico.where((e) => !e.completo).toList();
    if (semKm.isNotEmpty) {
      final fat = semKm.fold(0.0, (a, e) => a + e.totalBruto);
      buffer.writeln(
        '🧾 Faturamento importado/sem km '
        '(${semKm.length} dias, sem km/despesas, fora do '
        'líquido): ${brl(fat)}',
      );
    }
    return buffer.toString();
  }

  Future<void> _editarMeta(BuildContext context) async {
    final controller = TextEditingController(text: fmtCampo(metaDia, casas: 0));
    final valor = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Meta do dia'),
        content: TextField(
          controller: controller,
          inputFormatters: const [formatadorDinheiro],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Líquido alvo R\$',
            hintText: '600',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, parseNum(controller.text)),
            child: const Text('Salvar meta'),
          ),
        ],
      ),
    );
    if (valor != null && valor > 0) {
      await Preferencias().salvarMetaDia(valor);
      if (mounted) setState(() => metaDia = valor);
    }
  }

  /// Resumo de hoje + meta do dia num card só (sem repetir os
  /// números nas métricas do formulário quando é o dia de hoje).
  Widget _resumoHoje(BuildContext context) {
    final tema = Theme.of(context);
    final ad = AdaptacoesScope.de(context);
    final hoje = historico.where((e) => e.data == hojeIso()).firstOrNull;
    final ganhos = hoje?.totalBruto ?? 0;
    final liquido = hoje?.liquido ?? 0;
    // 30/12 15:06: "KM 85" parecia km do dia (parcial dele:
    // 196,4 km). É km em corrida confirmado; o km lançado do
    // dia (odômetro/manual) só aparece separado, quando maior.
    // A fonte é a mesma do R$/km (kmEfetivoDoDia), não o
    // lançamento cru, que ficava atrás da soma das corridas.
    final kmCorridasHoje =
        kmCorridasConfirmadoDoDia(hojeIso(), todasCorridas);
    final kmLancadoHoje = hoje?.km ?? 0;
    final progresso = calcularProgressoMeta(metaDia, liquido);
    String? horas;
    if (corridasHoje.length >= 2) {
      int minutos(String h) {
        final p = h.split(':');
        return p.length == 2
            ? (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0)
            : 0;
      }

      final span =
          minutos(corridasHoje.last.hora) - minutos(corridasHoje.first.hora);
      if (span > 0) {
        horas = '${span ~/ 60}h${(span % 60).toString().padLeft(2, '0')}';
      }
    }
    Widget mini(String rotulo, String valor) => Expanded(
      child: Column(
        crossAxisAlignment: ad.infoCentro
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Text(rotulo.toUpperCase(), style: tema.textTheme.labelSmall),
          const SizedBox(height: 3),
          Text(
            valor,
            style: tema.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
    return Card(
      color: tema.colorScheme.primaryContainer,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: tema.colorScheme.primary.withValues(alpha: 0.45),
        ),
      ),
      child: InkWell(
        key: const ValueKey('meta-card'),
        onTap: () => _editarMeta(context),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: ad.infoCentro
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'HOJE • LÍQUIDO',
                      textAlign: ad.infoCentro ? TextAlign.center : null,
                      style: tema.textTheme.labelSmall,
                    ),
                  ),
                  // Bandeira com rótulo: sem texto parecia enfeite
                  // (Marcus 30/12). Tocar aqui ou no card inteiro
                  // abre a alteração da meta.
                  TextButton.icon(
                    key: const ValueKey('meta-alterar'),
                    icon: const Icon(Icons.flag_outlined, size: 18),
                    label: const Text('Alterar meta'),
                    onPressed: () => _editarMeta(context),
                  ),
                ],
              ),
              // Número crítico: direto, sem contagem animada —
              // entre corridas ele lê quanto fez e quanto falta
              // na hora, sem esperar animação nenhuma.
              Text(
                // Daltonismo/alto contraste: símbolo junto do
                // sinal, nunca só a cor (v36).
                '${tema.cores.prefixoSinal(liquido)}${brl(liquido)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: tema.cores.sinalComSimbolo && liquido != 0
                      ? (liquido > 0 ? tema.cores.lucro : tema.cores.prejuizo)
                      : tema.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 10),
              // v79 (Marcus 28/12): UMA barra só — azul do
              // bruto por baixo, na mesma trilha, e verde do
              // líquido sobrepondo por cima. O trecho azul que
              // sobra à direita do verde é o gasto do dia em
              // relação à meta.
              Stack(
                children: [
                  BarraProgressoAnimada(
                    fracao: metaDia > 0 ? ganhos / metaDia : 0,
                    cor: const Color(0xFF3B82F6),
                    fundo: tema.colorScheme.onPrimaryContainer.withValues(
                      alpha: 0.18,
                    ),
                  ),
                  BarraProgressoAnimada(
                    fracao: progresso.fracao,
                    cor: tema.colorScheme.primary,
                    fundo: Colors.transparent,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Bruto ${brl(ganhos)}'
                '${metaDia > 0 ? ' • ${(ganhos / metaDia * 100).toStringAsFixed(0)}% da meta' : ''}',
                style: tema.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF3B82F6),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                progresso.batida
                    ? 'Bateu a meta de hoje: ${brl(metaDia)} '
                          '(${progresso.percentual.toStringAsFixed(0)}%)'
                    : progresso.percentual >= 80
                    ? 'Perto da meta de hoje: ${brl(metaDia)} • '
                          '${progresso.percentual.toStringAsFixed(0)}% • '
                          'faltam ${brl(progresso.falta)}'
                    : 'Meta de hoje: ${brl(metaDia)} • '
                          '${progresso.percentual.toStringAsFixed(0)}% • '
                          'faltam ${brl(progresso.falta)}',
                style: tema.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              // v39/v69: home com corrida pendente não pode
              // parecer turno vazio — pendente fica fora do
              // bruto, mas aparece, contado sem duplicar e com
              // caminho pra aba Corridas.
              if (textoPendentesHoje(corridasHoje).isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  textoPendentesHoje(corridasHoje),
                  style: tema.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: tema.colorScheme.primary,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  mini('Ganhos', brl(ganhos)),
                  mini('KM em corrida', numeroBr(kmCorridasHoje, casas: 0)),
                  mini(
                    'R\$/km apps',
                    brl(hoje == null ? 0 : appsKmDoDia(hoje, todasCorridas)),
                  ),
                  mini('Horas', horas ?? '—'),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                kmLancadoHoje > kmCorridasHoje + 0.05
                    ? 'KM do dia lançado: '
                          '${numeroBr(kmLancadoHoje, casas: 0)} km '
                          '(inclui deslocamento vazio).'
                    : 'KM em corrida confirmado; deslocamento '
                          'vazio só entra no km do dia quando lançado.',
                style: tema.textTheme.bodySmall,
              ),
              if (ad.canaisDuplos) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.volume_up_outlined),
                  label: const Text('Ouvir o resumo de hoje'),
                  onPressed: () => VozNativa().falar(
                    'Hoje você fez ${brl(liquido)} de líquido, '
                    '${progresso.percentual.toStringAsFixed(0)} por cento '
                    'da meta de ${brl(metaDia)}'
                    '${progresso.batida ? ', meta batida' : ', faltam ${brl(progresso.falta)}'}. '
                    'Ganhos ${brl(ganhos)}, ${numeroBr(kmCorridasHoje, casas: 0)} '
                    'quilômetros em corrida.',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Indicador do leitor de corrida (v19): bate o olho e sabe se
  /// está ligado e qual foi a última corrida anotada.
  Widget _indicadorLeitor(BuildContext context) {
    final estado = estadoLeitorHome;
    if (estado == null) return const SizedBox.shrink();
    final tema = Theme.of(context);
    final agora = DateTime.now();
    final ligado = estado.monitorando;
    // v30: três estados diferentes, três textos diferentes —
    // desligado por você (com quando/como), serviço sem sinal
    // (sistema matou) e acessibilidade desligada no Android.
    final (titulo, subtitulo) = ligado
        ? ('Leitor de corridas ativo', resumoDoLeitor)
        : !estado.monitoramentoLigado
        ? (
            'Monitoramento desligado por você',
            '${textoSinalVida(estado, agora)} '
                'Religue em Conta > Leitura automática.',
          )
        : estado.habilitadoSemSinal(agora)
        ? (
            'Leitor sem sinal',
            'Acessibilidade habilitada, mas o serviço não '
                'está vinculado — nenhuma tela está sendo '
                'lida${estado.ultimoSinal == null ? '' : ' desde ${estado.ultimoSinal!.hour.toString().padLeft(2, '0')}:${estado.ultimoSinal!.minute.toString().padLeft(2, '0')}'}'
                '. Toque em Religar e desligue/ligue o '
                'Controle Diário uma vez.',
          )
        : (
            'Leitura automática desligada',
            'É ela que anota suas corridas sozinha. Toque em '
                'Ligar e procure '
                '"$nomeServicoAcessibilidade" na lista do '
                'Android.',
          );
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: ListTile(
        leading: Icon(
          ligado ? Icons.sensors : Icons.sensors_off_outlined,
          color: ligado
              ? tema.colorScheme.primary
              : tema.colorScheme.onSurfaceVariant,
        ),
        title: Text(titulo),
        subtitle: Text(subtitulo),
        // v69/v83: um toque da home pra tela certa quando só
        // o motorista pode ligar/religar (Android não liga
        // sozinho). Botão só aparece no estado que pede ação
        // — ligado, o indicador é só a linha de estado.
        trailing:
            estado.monitoramentoLigado &&
                (!estado.servicoAtivo || estado.habilitadoSemSinal(agora))
            ? FilledButton(
                onPressed: () =>
                    ServicoLeituraCorrida().abrirConfiguracoesAcessibilidade(),
                child: Text(estado.servicoAtivo ? 'Religar' : 'Ligar'),
              )
            : null,
      ),
    );
  }

  /// Copiloto financeiro (v17): três avisos de estatística local
  /// sobre o histórico (ritmo do pagamento no ciclo 6+1, R$/km dos
  /// apps ciclo atual × anterior, melhor/pior dia por líquido
  /// médio). Sem dado suficiente, o aviso diz que ainda está
  /// juntando dias em vez de inventar número.
  Widget _copiloto(BuildContext context) {
    final tema = Theme.of(context);
    // v56 desempenho: copiloto não depende do formulário;
    // recalcula só quando histórico/config/dia mudam (antes
    // rodava a cada build, com parse de data por lançamento).
    final chaveCopiloto =
        '${identityHashCode(historico)}|${historico.length}|'
        '${config.custoCarroSemana}|${config.kmSemana}|'
        '${config.diaVencimentoSemana}|${hojeIso()}';
    if (_copilotoCache == null || _copilotoChave != chaveCopiloto) {
      _copilotoChave = chaveCopiloto;
      _copilotoCache = calcularCopiloto(historico, config, hojeIso());
    }
    final copiloto = _copilotoCache!;
    const icones = {
      'copiloto.ritmo': Icons.account_balance_wallet_outlined,
      'copiloto.rsKm': Icons.route_outlined,
      'copiloto.diasSemana': Icons.calendar_month_outlined,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        secao(
          context,
          context.texto('copiloto.titulo'),
          subtitulo: context.texto('copiloto.subtitulo'),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                for (var i = 0; i < copiloto.avisos.length; i++) ...[
                  if (i > 0) const Divider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: tema.colorScheme.primaryContainer,
                          child: Icon(
                            icones[copiloto.avisos[i].chaveTitulo],
                            size: 18,
                            color: tema.colorScheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context
                                    .texto(copiloto.avisos[i].chaveTitulo)
                                    .toUpperCase(),
                                style: tema.textTheme.labelSmall,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                copiloto.avisos[i].texto ??
                                    context.texto('copiloto.semDados'),
                                style: tema.textTheme.bodyMedium?.copyWith(
                                  fontWeight: copiloto.avisos[i].temDados
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                  color: copiloto.avisos[i].temDados
                                      ? null
                                      : tema.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              if (copiloto.avisos[i].detalhe != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  copiloto.avisos[i].detalhe!,
                                  style: tema.textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.somenteResumo) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AvisoConfigExemplo(
            aoConfigurar: widget.aoConfigurarCustos,
            versaoDados: widget.versaoDados,
          ),
          _resumoHoje(context),
          _indicadorLeitor(context),
        ],
      );
    }
    // v30: líquido/km só dias completos; importado separado.
    final completos = historico.where((e) => e.completo);
    final totalLiquido = completos.fold(0.0, (s, e) => s + e.liquido);
    final totalKm = completos.fold(0.0, (s, e) => s + e.km);
    final semKm = historico.where((e) => !e.completo).toList();
    final fatSemKm = semKm.fold(0.0, (s, e) => s + e.totalBruto);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        AvisoConfigExemplo(
          aoConfigurar: widget.aoConfigurarCustos,
          versaoDados: widget.versaoDados,
        ),
        // Resumo de hoje sem entrada animada: número crítico
        // visível sem rolagem e sem fade ao abrir/voltar.
        _resumoHoje(context),
        EntradaSuave(indice: 1, child: _indicadorLeitor(context)),
        EntradaSuave(indice: 2, child: _copiloto(context)),
        secao(
          context,
          context.texto('lancamentos.titulo'),
          subtitulo: context.texto('lancamentos.subtitulo'),
        ),

        OutlinedButton.icon(
          icon: const Icon(Icons.calendar_today),
          label: Text('Data: ${dataBr(dataSelecionada)}'),
          onPressed: _escolherData,
        ),
        const SizedBox(height: 12),
        campo('KM rodado', km, tipo: TipoCampo.km, hint: '120,0'),
        bloco(context, context.texto('lancamentos.ganhos')),
        Row(
          children: [
            Expanded(child: campo('Apps (Uber/99) R\$', bruto, hint: '85,00')),
            const SizedBox(width: 12),
            Expanded(
              child: campo('Particular / bônus R\$', bonus, hint: '0,00'),
            ),
          ],
        ),
        bloco(context, context.texto('lancamentos.despesas')),
        Row(
          children: [
            Expanded(child: campo('Combustível R\$', comb, hint: '30,00')),
            const SizedBox(width: 12),
            Expanded(child: campo('Alimentação R\$', alim, hint: '15,00')),
          ],
        ),
        Row(
          children: [
            Expanded(child: campo('Outras despesas R\$', outros, hint: '0,00')),
            const SizedBox(width: 12),
            const Expanded(child: SizedBox()),
          ],
        ),
        if (dataSelecionada != hojeIso())
          AnimatedBuilder(
            animation: Listenable.merge([bruto, km, comb, alim, outros, bonus]),
            builder: (context, _) {
              final a = _atual;
              return Row(
                children: [
                  metrica(
                    context,
                    'Líquido do dia',
                    brl(a.liquido),
                    sub: 'Gasto ${brl(a.gasto)}',
                    destaque: true,
                  ),
                  const SizedBox(width: 12),
                  metrica(
                    context,
                    'R\$ por KM (apps)',
                    brl(appsKmDoDia(a, todasCorridas)),
                    sub: 'Só Uber/99 ÷ KM sem particular',
                  ),
                ],
              );
            },
          ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () async {
            if (_atual.totalBruto <= 0) {
              _aviso(
                context,
                'Informe algum ganho (apps ou particular/bônus).',
              );
              return;
            }
            await widget.repo.salvarLancamento(_atual);
            _avisarOutrasAbas();
            await _carregar();
            if (context.mounted) {
              _aviso(
                context,
                'Salvo. O dia continua aberto — salvar não fecha nada.',
              );
            }
          },
          child: Text(modoEdicao ? 'Atualizar dia' : 'Salvar dia'),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text(
            'Salvar não fecha o dia: só guarda o que você '
            'digitou, e dá pra mudar depois. Fechar o dia é '
            'outra coisa, ali embaixo, com o KM final — e '
            'mesmo fechado você pode selecionar o dia e editar.',
            style: TextStyle(fontSize: 12),
          ),
        ),
        if (modoEdicao)
          OutlinedButton(
            onPressed: () => _prepararData(hojeIso()),
            child: const Text('Cancelar edição'),
          ),
        const SizedBox(height: 16),
        secao(
          context,
          'Corridas de hoje ($qtdCorridasHoje)',
          subtitulo:
              'Fechar é separado de salvar: registra o KM final do dia. Depois de fechado, ainda dá pra selecionar o dia e editar.',
        ),
        Row(
          children: [
            Expanded(child: campo('Acabei de fazer mais R\$', corridaValor)),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: () async {
                final v = parseNum(corridaValor.text);
                if (v <= 0) return;
                final n = DateTime.now();
                await widget.repo.adicionarCorrida(
                  Corrida(
                    data: hojeIso(),
                    hora:
                        '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}',
                    valor: v,
                  ),
                );
                corridaValor.clear();
                _avisarOutrasAbas();
                await _carregar();
              },
              child: const Text('Adicionar'),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: campo('KM final do dia', kmFinal, tipo: TipoCampo.km),
            ),
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed: () async {
                final kmf = parseNum(kmFinal.text);
                if (kmf <= 0) return;
                await widget.repo.fecharDia(hojeIso(), kmf);
                kmFinal.clear();
                _avisarOutrasAbas();
                await _carregar();
                if (context.mounted) {
                  _aviso(
                    context,
                    'Dia fechado com o KM final. Dá pra editar depois, se precisar.',
                  );
                }
              },
              child: const Text('Fechar dia'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        secao(
          context,
          context.texto('lancamentos.historico'),
          subtitulo: historico.isEmpty
              ? null
              : 'Líquido ${brl(totalLiquido)} em '
                    '${numeroBr(totalKm, casas: 0)} km '
                    '(dias com km lançado)'
                    '${semKm.isEmpty ? '' : ' • importado/sem km: ${brl(fatSemKm)} em ${semKm.length} dias, fora das métricas'}',
        ),
        if (historico.isEmpty)
          vazio(
            context,
            Icons.edit_note_outlined,
            'Nenhum lançamento ainda.\nSalve o dia acima ou lance '
            'por voz em Falar corrida, na aba Hoje.',
          ),
        if (historico.isNotEmpty)
          Card(
            child: Column(
              children: [
                for (var i = 0; i < historico.length; i++) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  Builder(
                    builder: (context) {
                      final l = historico[i];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.primaryContainer,
                          child: Text(
                            dataBr(l.data).substring(0, 2),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Theme.of(
                                context,
                              ).colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                        title: Semantics(
                          label: l.completo
                              ? 'Lançamento de ${dataBr(l.data)}. '
                                    '${numeroBr(l.km, casas: 0)} quilômetros.'
                              : 'Lançamento de ${dataBr(l.data)}. '
                                    'Quilometragem não registrada.'
                                    '${l.importado ? ' Importado: ${l.origemImportada}.' : ''}',
                          excludeSemantics: true,
                          child: Text(
                            l.completo
                                ? '${dataBr(l.data).substring(0, 5)} • ${numeroBr(l.km, casas: 0)} km'
                                : '${dataBr(l.data).substring(0, 5)} • km não registrado'
                                      '${l.importado ? ' • importado ${l.origemImportada}' : ''}',
                          ),
                        ),
                        subtitle: Semantics(
                          label: l.completo
                              ? 'Ganhos: ${brl(l.totalBruto)}. '
                                    'Ganho por quilômetro nos aplicativos: '
                                    '${brl(appsKmDoDia(l, todasCorridas))}.'
                              : 'Ganhos: ${brl(l.totalBruto)}. '
                                    'Sem quilometragem e despesas; fora do '
                                    'cálculo de custo por quilômetro e lucro.',
                          excludeSemantics: true,
                          child: Text(
                            l.completo
                                ? 'Ganhos ${brl(l.totalBruto)} • ${brl(appsKmDoDia(l, todasCorridas))}/km apps'
                                : 'Ganhos ${brl(l.totalBruto)} • sem km/despesas — '
                                      'fora de R\$/km e lucro',
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined),
                              tooltip: 'Editar',
                              onPressed: () => _prepararData(l.data),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              tooltip: 'Excluir',
                              onPressed: () async {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('Excluir lançamento'),
                                    content: Text(
                                      'Excluir permanentemente o lançamento de ${dataBr(l.data)}?',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, false),
                                        child: const Text('Cancelar'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, true),
                                        child: const Text('Excluir'),
                                      ),
                                    ],
                                  ),
                                );
                                if (ok == true) {
                                  await widget.repo.excluirLancamento(l.data);
                                  _avisarOutrasAbas();
                                  await _carregar();
                                  if (context.mounted &&
                                      AdaptacoesScope.de(
                                        context,
                                      ).fluxoSimples) {
                                    mostrarAvisoSeguro(
                                      context,
                                      SnackBar(
                                        content: Text(
                                          'Lançamento de ${dataBr(l.data)} excluído.',
                                        ),
                                        duration: const Duration(seconds: 8),
                                        action: SnackBarAction(
                                          label: 'Desfazer',
                                          onPressed: () async {
                                            await widget.repo.salvarLancamento(
                                              l,
                                            );
                                            _avisarOutrasAbas();
                                            await _carregar();
                                          },
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        if (historico.isNotEmpty)
          OutlinedButton.icon(
            icon: const Icon(Icons.copy),
            label: const Text('Copiar exportação (WhatsApp)'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _textoExportacao()));
              if (context.mounted) _aviso(context, 'Exportação copiada.');
            },
          ),
      ],
    );
  }
}

/// Aba Hoje (navegação 30/12, mockup aprovado): só o resumo do
/// dia e quatro botões grandes — cada um leva direto à aba da
/// tarefa, sem rolar tela longa. Lançamento do dia e Dirigindo
/// (voz) viram telas internas, abertas pelos atalhos abaixo dos
/// quatro botões; nada do que existia some.
class TelaHoje extends StatelessWidget {
  final ControleRepository repo;
  final ValueNotifier<int>? versaoDados;

  /// Troca de aba da barra inferior (índices da HomePage:
  /// 0 Hoje, 1 Corridas, 2 Orçamento, 3 Relatórios, 4 Conta).
  final ValueChanged<int> aoAbrirAba;
  final VoidCallback aoAbrirLancamentos;
  final VoidCallback aoAbrirDirigindo;
  final VoidCallback? aoConfigurarCustos;

  const TelaHoje({
    super.key,
    required this.repo,
    required this.aoAbrirAba,
    required this.aoAbrirLancamentos,
    required this.aoAbrirDirigindo,
    this.versaoDados,
    this.aoConfigurarCustos,
  });

  Widget _botaoGrande(
    BuildContext context, {
    required String chave,
    required IconData icone,
    required String titulo,
    required String subtitulo,
    required VoidCallback aoTocar,
  }) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      // Paleta anterior (Marcus 30/12): superfície neutra do
      // tema, como os cards de sempre — nada de verde-azulado
      // forte preenchendo o botão inteiro.
      child: FilledButton(
        key: ValueKey(chave),
        onPressed: aoTocar,
        style: FilledButton.styleFrom(
          backgroundColor: tema.colorScheme.surface,
          foregroundColor: tema.colorScheme.onSurface,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          alignment: Alignment.centerLeft,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: tema.colorScheme.outline),
          ),
        ),
        child: Row(
          children: [
            Icon(icone, size: 28, color: tema.colorScheme.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: tema.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(subtitulo, style: tema.textTheme.bodySmall),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        TelaLancamentos(
          repo: repo,
          versaoDados: versaoDados,
          aoConfigurarCustos: aoConfigurarCustos,
          somenteResumo: true,
        ),
        _botaoGrande(
          context,
          chave: 'hoje-botao-orcamento',
          icone: Icons.calculate_outlined,
          titulo: 'Quanto cobrar?',
          subtitulo: 'Preço de uma corrida particular',
          aoTocar: () => aoAbrirAba(2),
        ),
        _botaoGrande(
          context,
          chave: 'hoje-botao-corridas',
          icone: Icons.directions_car_outlined,
          titulo: 'Minhas corridas',
          subtitulo: 'Ver as de hoje',
          aoTocar: () => aoAbrirAba(1),
        ),
        _botaoGrande(
          context,
          chave: 'hoje-botao-relatorios',
          icone: Icons.bar_chart_outlined,
          titulo: 'Como foi a semana',
          subtitulo: 'Resumo simples',
          aoTocar: () => aoAbrirAba(3),
        ),
        _botaoGrande(
          context,
          chave: 'hoje-botao-conta',
          icone: Icons.settings_outlined,
          titulo: 'Meu custo',
          subtitulo: 'Carro, combustível, meta',
          aoTocar: () => aoAbrirAba(4),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextButton.icon(
                key: const ValueKey('hoje-atalho-lancamentos'),
                onPressed: aoAbrirLancamentos,
                icon: const Icon(Icons.edit_note_outlined),
                label: const Text('Lançar/editar o dia'),
              ),
            ),
            Expanded(
              child: TextButton.icon(
                key: const ValueKey('hoje-atalho-dirigindo'),
                onPressed: aoAbrirDirigindo,
                icon: const Icon(Icons.mic_none_outlined),
                label: const Text('Falar corrida'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ---------------- Relatórios / Dashboard ----------------
