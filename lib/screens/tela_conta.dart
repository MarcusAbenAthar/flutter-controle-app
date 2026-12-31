import 'dart:async';

import 'package:flutter/material.dart';

import '../models/lancamento.dart';
import '../services/atualizacao.dart';
import '../services/changelog.dart';
import '../services/backup.dart';
import '../services/conta.dart';
import '../services/feedback_central.dart';
import '../services/nivel_acesso.dart';
import '../services/leitura_corrida.dart';
import '../services/orcamento.dart' show brl, numeroBr, parseNum;
import '../services/repository.dart';
import '../services/textos.dart';
import '../services/lembrete.dart';
import '../services/bolinha.dart';
import '../services/localizacao.dart';
import '../services/preferencias.dart';
import '../services/semaforo_corrida.dart';
import '../services/relatorios.dart' show janelaPeriodo, proximoVencimento;
import '../services/voz_parser.dart' show PeriodoConsulta;
import '../widgets/polimento.dart';
import '../widgets/formatadores.dart';
import '../widgets/temas.dart';
import '../widgets/adaptacoes.dart';
import '../widgets/changelog_dialog.dart';
import 'telas.dart' show campo;

/// v54: bloco ÚNICO da seção "Atualização do app": versão
/// instalada, um texto de estado, UM botão de ação (verificar/
/// baixar/instalar conforme o estado único) e o interruptor da
/// automática com texto curto uma vez só. Antes o bloco manual
/// e o do automático coexistiam e duplicavam botão e texto.
class BlocoAtualizacaoApp extends StatelessWidget {
  final String versaoInstalada;
  final EstadoUnicoAtualizacao unico;
  final bool automaticaLigada;
  final bool corridaAberta;
  final String? textoFalha;
  final VoidCallback onBotao;
  final ValueChanged<bool> onAutomatica;
  const BlocoAtualizacaoApp({
    super.key,
    required this.versaoInstalada,
    required this.unico,
    required this.automaticaLigada,
    required this.corridaAberta,
    required this.textoFalha,
    required this.onBotao,
    required this.onAutomatica,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final ocupado =
        unico.estado == EstadoBotaoAtualizacao.verificando ||
        unico.estado == EstadoBotaoAtualizacao.baixando;
    // Falha do automático só aparece quando não há nada mais
    // importante no estado (nada pronta/baixando/erro manual).
    final mostrarFalha =
        textoFalha != null &&
        (unico.estado == EstadoBotaoAtualizacao.inicial ||
            unico.estado == EstadoBotaoAtualizacao.atualizado);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              Icons.system_update_outlined,
              size: 22,
              color: tema.colorScheme.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                versaoInstalada.isEmpty
                    ? 'Versão instalada'
                    : '$versaoInstalada instalada',
                style: tema.textTheme.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          mostrarFalha
              ? textoFalha!
              : textoEstadoAtualizacaoManual(
                  unico.estado,
                  versaoNova: unico.versaoNova,
                  percentual: unico.percentual,
                  corridaAberta: corridaAberta,
                ),
          style: tema.textTheme.bodyMedium,
        ),
        if (unico.estado == EstadoBotaoAtualizacao.baixando) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: unico.percentual >= 0 ? unico.percentual / 100 : null,
          ),
        ],
        const SizedBox(height: 10),
        FilledButton.icon(
          icon: ocupado
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(
                  unico.estado == EstadoBotaoAtualizacao.pronta
                      ? Icons.download_done_outlined
                      : Icons.refresh_outlined,
                ),
          label: Text(
            rotuloBotaoAtualizacaoManual(
              unico.estado,
              versaoNova: unico.versaoNova,
              percentual: unico.percentual,
            ),
          ),
          onPressed: ocupado ? null : onBotao,
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Atualização automática'),
          subtitle: Text(
            automaticaLigada
                ? 'Verifica e baixa sozinha em segundo plano; '
                      'instalar pede um toque seu.'
                : 'Nada é baixado sozinho; use o botão acima '
                      'quando quiser.',
          ),
          value: automaticaLigada,
          onChanged: onAutomatica,
        ),
      ],
    );
  }
}

/// v57: seção expansível da Conta (pedido do Marcus 25/12:
/// "Precisa criar sessões expansíveis pra melhorar. É muita
/// coisa."). Fechada por padrão; o cabeçalho carrega título +
/// resumo de estado com símbolo além de cor (Daltonismo não
/// depende de cor). [trailing] é controle rápido no cabeçalho
/// (ex.: interruptor do monitoramento) — um controle só, sem
/// duplicar dentro da seção. Animação perceptível (320 ms,
/// chevron gira), respeitando reduzir animações; cabeçalho
/// cresce com "Botões grandes" das Adaptações.
class SecaoExpansivelConta extends StatelessWidget {
  final String titulo;
  final String resumo;
  final IconData icone;
  final bool aberta;
  final VoidCallback onAlternar;
  final String? subtitulo;
  final Widget? trailing;
  final bool alerta;
  final bool aninhada;
  final List<Widget> children;
  const SecaoExpansivelConta({
    super.key,
    required this.titulo,
    required this.resumo,
    required this.icone,
    required this.aberta,
    required this.onAlternar,
    this.subtitulo,
    this.trailing,
    this.alerta = false,
    this.aninhada = false,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final grandes = AdaptacoesScope.de(context).botoesGrandes;
    final duracao = reduzirAnimacoes(context)
        ? Duration.zero
        : const Duration(milliseconds: 320);
    final corIcone = alerta ? tema.colorScheme.error : tema.colorScheme.primary;
    final conteudo = Card(
      margin: EdgeInsets.zero,
      color: aninhada ? tema.colorScheme.surfaceContainerLow : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: aberta,
            label: '$titulo. $resumo',
            child: InkWell(
              onTap: onAlternar,
              borderRadius: BorderRadius.circular(12),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: grandes ? 76 : (aninhada ? 56 : 64),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: grandes ? 14 : 10,
                  ),
                  child: Row(
                    children: [
                      Icon(icone, size: grandes ? 30 : 26, color: corIcone),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              titulo,
                              style: aninhada
                                  ? tema.textTheme.titleSmall
                                  : tema.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              resumo,
                              style: tema.textTheme.bodySmall?.copyWith(
                                color: alerta
                                    ? tema.colorScheme.error
                                    : tema.colorScheme.onSurfaceVariant,
                                fontWeight: alerta ? FontWeight.w700 : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ?trailing,
                      AnimatedRotation(
                        turns: aberta ? 0.5 : 0,
                        duration: duracao,
                        curve: Curves.easeInOutCubic,
                        child: Icon(
                          Icons.expand_more,
                          size: grandes ? 32 : 28,
                          color: tema.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: duracao,
            curve: Curves.easeInOutCubic,
            alignment: Alignment.topCenter,
            child: aberta
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Divider(height: 1),
                        if (subtitulo != null) ...[
                          const SizedBox(height: 10),
                          Text(subtitulo!, style: tema.textTheme.bodySmall),
                        ],
                        const SizedBox(height: 12),
                        ...children,
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ],
      ),
    );
    return conteudo;
  }
}

/// v57: resumos de cabeçalho (estado visível com a seção
/// fechada), sempre com símbolo além de cor.
String resumoAtualizacaoCabecalho(
  EstadoUnicoAtualizacao unico, {
  required bool automaticaLigada,
  String versaoInstalada = '',
}) {
  final base = versaoInstalada.isEmpty ? '' : '$versaoInstalada • ';
  return switch (unico.estado) {
    EstadoBotaoAtualizacao.pronta =>
      '▲ Versão ${unico.versaoNova} pronta pra instalar',
    EstadoBotaoAtualizacao.disponivel =>
      '▲ Nova versão ${unico.versaoNova} disponível',
    EstadoBotaoAtualizacao.baixando =>
      '↓ Baixando ${unico.versaoNova}'
          '${unico.percentual >= 0 ? ' — ${unico.percentual}%' : '…'}',
    EstadoBotaoAtualizacao.verificando => '… Verificando versão nova',
    EstadoBotaoAtualizacao.erro =>
      '⚠ Não consegui verificar — toque pra tentar',
    EstadoBotaoAtualizacao.atualizado => '● ${base}atualizado',
    EstadoBotaoAtualizacao.inicial =>
      automaticaLigada
          ? '● ${base}automática ligada'
          : '○ ${base}automática desligada',
  };
}

String resumoLeituraCabecalho({
  required bool monitoramentoLigado,
  required bool leituraAtiva,
  required int aguardandoValor,
}) {
  final pendentes = aguardandoValor > 0
      ? ' • ⚠ $aguardandoValor aguardando valor'
      : '';
  if (!monitoramentoLigado) return '○ Monitoramento DESLIGADO$pendentes';
  if (!leituraAtiva) {
    return '⚠ Monitoramento ligado, leitura desligada no Android$pendentes';
  }
  return '● Monitoramento ligado$pendentes';
}

/// v81 (Paulo): monitoramento em linguagem de motorista, sem
/// depender da gaveta de notificações: diz se está ligado e o
/// que falta, em uma frase.
String textoMonitoramentoMotorista({
  required bool monitoramentoLigado,
  required bool leituraAtiva,
  required bool conectado,
  bool notificacaoPermitida = true,
}) {
  if (!monitoramentoLigado) {
    return '○ Monitoramento desligado aqui no app: nenhuma '
        'tela é lida, nenhuma notificação aparece e a '
        'bolinha some — app quieto. A permissão do Android '
        'continua concedida: religue no interruptor do '
        'cabeçalho desta seção e volta tudo como estava, '
        'sem conceder nada de novo.';
  }
  if (!leituraAtiva) {
    return '⚠ Falta um passo: o monitoramento está ligado, mas '
        'a leitura está desligada no Android. Ative em '
        'Configurações > Acessibilidade > Apps instalados > '
        '$nomeServicoAcessibilidade.';
  }
  if (!conectado) {
    return '⚠ Leitura habilitada, mas sem sinal agora: desligue '
        'e ligue de novo nas configurações de acessibilidade '
        'do Android.';
  }
  if (!notificacaoPermitida) {
    // v82 (Paulo): lendo, mas sem poder avisar na gaveta —
    // nunca dizer só "ligado e lendo" nesse estado.
    return '⚠ Monitoramento ligado e lendo — a corrida '
        'continua anotada sozinha. Só falta uma coisa: o '
        'Android não deixa o Controle mostrar a notificação '
        'na gaveta. Toque em "Permitir notificação" aqui '
        'embaixo pra liberar.';
  }
  return '● Monitoramento ligado e lendo: corrida aceita na '
      'Uber/99 é anotada sozinha. A notificação na gaveta é só '
      'um aviso — o estado de verdade é este aqui.';
}

/// v84 (auditoria, Imediato): texto do depurador alinhado ao
/// código nativo (máx. 900 telas, retenção de 144h) e sem
/// promessa falsa. O interruptor do depurador só aparece para
/// nível 3 (podeVerDebug); para quem não o vê, o texto não
/// manda desligar na Conta — diz a verdade: com o
/// monitoramento desligado, nenhum dump novo é registrado.
String textoDepuradorPrivacidade({required bool interruptorVisivel}) {
  final base =
      'Depurador de tela (nasce desligado; só grava se for '
      'ligado na subseção dele): para o app aprender as telas reais '
      'sem você precisar printar, ele grava o dump completo da '
      'tela da Uber/99 — hierarquia, posição e textos como '
      'estão, sem máscara — só num arquivo de log neste '
      'aparelho: nunca em banco, nunca na nuvem, nunca no '
      'backup. Guarda no máximo 900 telas e apaga sozinho '
      'depois de 144 horas (6 dias). Compartilhar esse log '
      'manda o dump como está, inclusive nome/endereço que '
      'estiverem na tela.';
  if (interruptorVisivel) {
    return '$base Você pode desligar e apagar o log na '
        'subseção "Depurador de tela", logo abaixo.';
  }
  return '$base Com o monitoramento desligado (interruptor '
      'no cabeçalho desta seção), nenhum dump novo é '
      'registrado.';
}

/// v84 (auditoria, Imediato): a Conta diz onde o sinal do
/// semáforo aparece, que ele só avalia oferta exclusiva e
/// quanto tempo fica. Sem config salva, nunca chama o custo
/// de exemplo de "seu custo".
String textoSemaforoConta({
  required bool bolinhaLigada,
  required bool bolinhaPermitida,
  required bool temConfigSalva,
}) {
  final custo = temConfigSalva
      ? 'calculado com o seu custo por km'
      : 'calculado com o custo do seu carro, depois que '
            'você configurar';
  final agora = bolinhaLigada && bolinhaPermitida
      ? 'Agora o sinal aparece na bolinha.'
      : 'Agora o sinal aparece na gaveta de notificações.';
  return 'Quando chega uma oferta exclusiva pra você, mostra '
      'só o sinal por 8 segundos: 🟢 boa, 🟡 pensa bem, '
      '🔴 ruim — $custo. Com a bolinha ligada e liberada, o '
      'sinal pinta a bolinha na tela, por cima da Uber/99. '
      'Sem a bolinha, o sinal vai numa notificação '
      'silenciosa na gaveta. $agora Só avalia oferta '
      'exclusiva: Radar, lista de corridas e corrida '
      'agendada não recebem sinal. Ao ligar, o app avisa o '
      'risco de bloqueio da conta.';
}

/// v84 (auditoria, Imediato): semáforo ligado sem leitura não
/// pode falhar em silêncio — a Conta avisa o que falta.
/// Null = nada a avisar.
String? avisoSemaforoSemLeitura({
  required bool semaforoLigado,
  required bool monitoramentoLigado,
  required bool leituraAtiva,
}) {
  if (!semaforoLigado) return null;
  if (!monitoramentoLigado) {
    return '⚠ Semáforo ligado, mas sem sinal agora: o '
        'monitoramento está desligado aqui no app. Religue o '
        'monitoramento na seção "Leitura automática" pra o '
        'sinal voltar.';
  }
  if (!leituraAtiva) {
    return '⚠ Semáforo ligado, mas sem sinal agora: a '
        'leitura está desligada no Android. Ative em '
        'Configurações > Acessibilidade > Apps instalados > '
        '$nomeServicoAcessibilidade pra o sinal voltar.';
  }
  return null;
}

/// v84 (auditoria, Imediato): custo sem config salva é
/// exemplo rotulado, nunca "seu custo".
String rotuloCustoSemaforo({
  required bool temConfigSalva,
  required String custoFormatado,
}) => temConfigSalva
    ? 'seu custo de $custoFormatado/km'
    : 'custo de exemplo de $custoFormatado/km '
          '(exemplo — não é o custo do seu carro)';

String resumoAparenciaCabecalho(ThemeMode modo, PaletaTema paleta) {
  final m = switch (modo) {
    ThemeMode.system => '◐ Automático',
    ThemeMode.light => '☀ Claro',
    ThemeMode.dark => '☾ Escuro',
  };
  return '$m • paleta ${paleta.nome}';
}

String resumoAdaptacoesCabecalho(Adaptacoes ad) {
  final ativas = [
    ad.fonteMaior,
    ad.semClarao,
    ad.infoCentro,
    ad.botoesGrandes,
    ad.acaoPolegar,
    ad.fonteLimpa,
    ad.fluxoSimples,
    ad.canaisDuplos,
  ].where((v) => v).length;
  return ativas == 0
      ? '○ Nenhuma ligada'
      : '● $ativas ${ativas == 1 ? 'ligada' : 'ligadas'}';
}

/// Conta e configurações: login com Google ou e-mail/senha
/// (opcional, vincula o uso atual sem perder dados), aparência
/// (sistema/claro/escuro, guardada no aparelho) e limpar todos
/// os dados. Nada aqui é obrigatório para usar o app.
class TelaConta extends StatefulWidget {
  final ControleRepository repo;
  final ValueNotifier<int> versaoDados;
  final ValueNotifier<ThemeMode> temaModo;
  final ValueNotifier<PaletaTema> temaPaleta;

  /// Navegação 30/12: como aba da barra inferior, sem Scaffold
  /// nem AppBar próprios (a HomePage já tem os dela) — as seções
  /// continuam fechadas por padrão, como antes.
  final bool comoAba;
  const TelaConta({
    super.key,
    required this.repo,
    required this.versaoDados,
    required this.temaModo,
    required this.temaPaleta,
    this.comoAba = false,
  });

  @override
  State<TelaConta> createState() => _TelaContaState();
}

class _TelaContaState extends State<TelaConta> with WidgetsBindingObserver {
  final _conta = ServicoConta();
  final email = TextEditingController();
  final senha = TextEditingController();

  EstadoConta _estado = const EstadoConta(
    firebasePronto: false,
    logado: false,
    anonimo: false,
    email: '',
  );
  bool _ocupado = false;
  bool _lembreteAtivo = false;
  bool _bolinhaLigada = false;
  bool _bolinhaPermitida = false;
  bool _semaforoLigado = false;
  bool _locPrecisaLigada = false;
  bool _locPrecisaPermitida = false;
  double _custoTotalKm = 0;
  bool _temConfigSalva = true;
  final _limiarVerde = TextEditingController();
  final _limiarAmarelo = TextEditingController();
  bool _leituraAtiva = false;
  // v82: pode-postar de verdade; nasce true pra não acender
  // alerta falso antes da primeira leitura.
  bool _notificacaoPermitida = true;
  bool _monitoramentoLigado = true;
  bool _lerTelaLigado = true;
  String _sinalVida = '';
  EstadoLeitor _estadoLeitor = const EstadoLeitor();
  String _diagErroLeitura = '';
  String _versaoApp = '';
  int _versaoCodigo = 0;
  EstadoAtualizacaoAutomatica _atualizacaoAutomatica =
      const EstadoAtualizacaoAutomatica();
  // v48: botão manual no topo da seção de atualização, com
  // estado visível (o antigo ficava enterrado no depurador).
  EstadoBotaoAtualizacao _estadoManual = EstadoBotaoAtualizacao.inicial;
  AtualizacaoDisponivel? _novaManual;
  int _percentualManual = -1;
  bool _diagLigado = true;
  int _nivel = 1; // v81: 1 comum, 2 testador, 3 Marcus/debug
  int _diagQuantidade = 0;
  List<Corrida> _corridasAutomaticas = [];
  String _horasCorridaResumo = '';
  TimeOfDay _lembreteHora = const TimeOfDay(hour: 21, minute: 0);
  Timer? _timerBaixando;
  // v57: seções expansíveis fechadas por padrão; o estado
  // aberto/fechado fica lembrado enquanto a Conta vive na
  // sessão (IndexedStack mantém a aba).
  final Set<String> _secoesAbertas = {};

  void _alternarSecao(String id) => setState(() {
    _secoesAbertas.contains(id)
        ? _secoesAbertas.remove(id)
        : _secoesAbertas.add(id);
  });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _recarregar();
  }

  /// v82: voltar das configurações do Android (onde o
  /// motorista liberou a notificação) atualiza o estado na
  /// hora — sem isso o botão/alerta ficavam velhos na tela.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado != AppLifecycleState.resumed) return;
    ServicoLeituraCorrida().permissaoNotificacao().then((permitida) {
      if (!mounted || permitida == _notificacaoPermitida) return;
      setState(() => _notificacaoPermitida = permitida);
      ServicoLeituraCorrida().sincronizarPersistente();
    });
    // Voltou da tela de permissão da bolinha: aplica na hora.
    ServicoBolinha().temPermissao().then((permitida) {
      if (!mounted) return;
      if (permitida != _bolinhaPermitida) {
        setState(() => _bolinhaPermitida = permitida);
      }
      ServicoBolinha().sincronizar();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timerBaixando?.cancel();
    email.dispose();
    senha.dispose();
    _limiarVerde.dispose();
    _limiarAmarelo.dispose();
    super.dispose();
  }

  Future<void> _recarregar() async {
    // Processa registros pendentes da leitura automática antes de
    // listar (ex.: corrida encerrada com o app em segundo plano).
    await ServicoLeituraCorrida().processarFila(widget.repo);
    final prefs = Preferencias();
    // v56 desempenho: 8 leituras independentes em paralelo
    // (antes em fila, segurando a abertura da Conta).
    // v23: sincroniza padrões nativos e lê o estado completo
    // (acessibilidade, monitoramento, depurador, sinal de vida).
    final (
      estadoLeitor,
      diag,
      versao,
      atualizacaoAutomatica,
      todas,
      config,
      ativo,
      horaTexto,
      notificacaoPermitida,
    ) = await (
      ServicoLeituraCorrida().estadoLeitor(),
      ServicoLeituraCorrida().diagnosticoDetalhadoStatus(),
      ServicoAtualizacao().versaoApp(),
      ServicoAtualizacao().estadoAutomatica(),
      widget.repo.listarTodasCorridas(),
      widget.repo.carregarConfig(),
      prefs.lembreteAtivo(),
      prefs.lembreteHora(),
      ServicoLeituraCorrida().permissaoNotificacao(),
    ).wait;
    if (!mounted) return;
    final nivel = await ServicoNivelAcesso().nivelAtual(_conta.estado().uid);
    if (!mounted) return;
    final bolinhaLigada = await prefs.bolinhaFlutuante();
    final bolinhaPermitida = await ServicoBolinha().temPermissao();
    final semaforoLigado = await prefs.semaforoCorrida();
    final locPrecisaLigada = await prefs.localizacaoPrecisaLeitor();
    final locPrecisaPermitida = await ServicoLocalizacao()
        .temPermissaoPrecisa();
    final temConfigSalva = await prefs.temConfigSalva();
    final limiares = LimiaresSemaforo.deTexto(await prefs.semaforoLimiares());
    if (!mounted) return;
    final partes = horaTexto.split(':');
    setState(() {
      _estado = _conta.estado();
      _nivel = nivel;
      _lembreteAtivo = ativo;
      _bolinhaLigada = bolinhaLigada;
      _bolinhaPermitida = bolinhaPermitida;
      _semaforoLigado = semaforoLigado;
      _locPrecisaLigada = locPrecisaLigada;
      _locPrecisaPermitida = locPrecisaPermitida;
      _custoTotalKm = config.custoTotalKm;
      _temConfigSalva = temConfigSalva;
      // Não pisa no que o motorista está digitando.
      if (_limiarVerde.text.isEmpty) {
        _limiarVerde.text = numeroBr(limiares.verdeMinimoPorKm, casas: 2);
      }
      if (_limiarAmarelo.text.isEmpty) {
        _limiarAmarelo.text = numeroBr(limiares.amareloMinimoPorKm, casas: 2);
      }
      _leituraAtiva = estadoLeitor.servicoAtivo;
      _notificacaoPermitida = notificacaoPermitida;
      _monitoramentoLigado = estadoLeitor.monitoramentoLigado;
      _lerTelaLigado = estadoLeitor.lerTelaLigado;
      _sinalVida = textoSinalVida(estadoLeitor, DateTime.now());
      _estadoLeitor = estadoLeitor;
      _diagLigado = diag.ligado;
      _diagQuantidade = diag.quantidade;
      _diagErroLeitura = diag.erroLeitura;
      _versaoApp = versao.nome.isEmpty
          ? ''
          : 'Versão ${versao.nome} (${versao.codigo})';
      _versaoCodigo = versao.codigo;
      _atualizacaoAutomatica = atualizacaoAutomatica;
      // v46: com download em andamento, a Conta acompanha o
      // percentual sozinha (consulta leve a cada 2 s, só
      // enquanto baixa).
      _timerBaixando?.cancel();
      if (atualizacaoAutomatica.baixando) {
        _timerBaixando = Timer.periodic(const Duration(seconds: 2), (_) async {
          final estado = await ServicoAtualizacao().estadoAutomatica();
          if (!mounted) return;
          setState(() => _atualizacaoAutomatica = estado);
          if (!estado.baixando) {
            _timerBaixando?.cancel();
            await _recarregar();
          }
        });
      }
      _corridasAutomaticas = todas.where((c) => c.automatica).toList()
        ..sort((a, b) => '${b.data}${b.hora}'.compareTo('${a.data}${a.hora}'));
      _horasCorridaResumo = _resumoHorasCorrida(todas, config);
      if (partes.length == 2) {
        _lembreteHora = TimeOfDay(
          hour: int.tryParse(partes[0]) ?? 21,
          minute: int.tryParse(partes[1]) ?? 0,
        );
      }
    });
  }

  /// v82: lendo, mas o Android não deixa avisar na gaveta.
  bool get _semNotificacao =>
      _monitoramentoLigado &&
      _leituraAtiva &&
      !_estadoLeitor.habilitadoSemConexao &&
      !_notificacaoPermitida;

  /// v82: pede a permissão pelo diálogo; se continuar negada
  /// (negada de vez, o diálogo nem aparece), abre a tela de
  /// notificações do app. Depois recarrega e sincroniza a
  /// persistente — ao voltar das configurações, o observer
  /// de ciclo de vida atualiza de novo.
  Future<void> _permitirNotificacao() async {
    await ServicoLembrete().pedirPermissaoNotificacao();
    if (!await ServicoLeituraCorrida().permissaoNotificacao()) {
      await ServicoLeituraCorrida().abrirConfigNotificacoes();
    }
    await ServicoLeituraCorrida().sincronizarPersistente();
    await _recarregar();
  }

  /// Localização precisa do leitor (opt-in): explicação clara
  /// ANTES da permissão; permissão só ao ligar; recusar mantém
  /// desligada e não quebra nada (bairro segue vindo da tela).
  Future<void> _alternarLocalizacaoPrecisa(bool ligada) async {
    if (!ligada) {
      await Preferencias().salvarLocalizacaoPrecisaLeitor(false);
      if (!mounted) return;
      setState(() => _locPrecisaLigada = false);
      _avisar(
        'Localização precisa do leitor desligada. '
        'Nenhum uso de localização pelo leitor.',
      );
      return;
    }
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.my_location_outlined),
        title: const Text('Bairro pela localização precisa'),
        content: const Text(
          'Para preencher o bairro quando o card não mostra, o '
          'Controle pode ler onde você está só em três momentos '
          'da corrida: no embarque, nas paradas e no '
          'desembarque — e só com o monitoramento de corridas '
          'ligado.\n\n'
          'Ele guarda só o bairro, a cidade e a UF. A '
          'coordenada nunca é gravada, não há rastreio do seu '
          'trajeto e nada é usado fora da leitura de corrida.\n\n'
          'O Android vai pedir a permissão de localização '
          'precisa. Se você recusar, nada quebra: os bairros '
          'continuam vindo só da tela do card.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Não ligar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Entendi, ligar'),
          ),
        ],
      ),
    );
    if (confirmou != true || !mounted) return;
    final permitida = await ServicoLocalizacao().pedirPermissaoPrecisa();
    if (!mounted) return;
    await Preferencias().salvarLocalizacaoPrecisaLeitor(permitida);
    if (!mounted) return;
    setState(() {
      _locPrecisaLigada = permitida;
      _locPrecisaPermitida = permitida;
    });
    _avisar(
      permitida
          ? 'Localização precisa ligada: só embarque, paradas '
                'e desembarque, guardando só bairro/cidade/UF.'
          : 'Permissão não liberada: a chave fica desligada e '
                'os bairros seguem vindo só da tela do card.',
    );
  }

  /// Bolinha: permissão do Android só é pedida aqui, ao ligar.
  Future<void> _alternarBolinha(bool ligada) async {
    await Preferencias().salvarBolinhaFlutuante(ligada);
    if (!mounted) return;
    setState(() => _bolinhaLigada = ligada);
    if (!ligada) {
      await ServicoBolinha().esconder();
      _avisar('Bolinha desligada.');
      return;
    }
    if (!_monitoramentoLigado) {
      // Preferência guardada; aparece ao religar o
      // monitoramento, sem conceder nada de novo.
      await ServicoBolinha().esconder();
      _avisar('Bolinha guardada: ela aparece quando você '
          'religar o monitoramento.');
    } else if (await ServicoBolinha().temPermissao()) {
      if (!mounted) return;
      setState(() => _bolinhaPermitida = true);
      await ServicoBolinha().mostrar();
      _avisar(
        'Bolinha ligada: toque nela para abrir o Controle; '
        'arraste para mudar de lugar.',
      );
    } else {
      _avisar(
        'Falta um passo: libere o Controle para aparecer '
        'por cima de outros apps na tela que vai abrir.',
      );
      await ServicoBolinha().pedirPermissao();
    }
  }

  /// Semáforo: aviso de risco ANTES de ativar. Só liga com o
  /// "Entendi, ligar" — fechar o aviso não liga nada.
  Future<void> _alternarSemaforo(bool ligado) async {
    if (!ligado) {
      await Preferencias().salvarSemaforoCorrida(false);
      if (!mounted) return;
      setState(() => _semaforoLigado = false);
      _avisar('Semáforo desligado.');
      return;
    }
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.warning_amber_outlined),
        title: const Text('Risco de perder sua conta'),
        content: const Text(
          'O semáforo avalia a corrida antes de você aceitar, '
          'usando a leitura da tela.\n\n'
          'A Uber e a 99 podem considerar isso uso indevido e '
          'BLOQUEAR sua conta de motorista — sem aviso e sem '
          'volta garantida.\n\n'
          'O Controle só lê a tela, nunca toca nos apps. Mesmo '
          'assim, o risco existe e a escolha é sua. Se a conta '
          'é seu sustento, pense bem antes de ligar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Não ligar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Entendi, ligar'),
          ),
        ],
      ),
    );
    if (confirmou != true || !mounted) return;
    await Preferencias().salvarSemaforoCorrida(true);
    if (!mounted) return;
    setState(() => _semaforoLigado = true);
    _avisar(
      'Semáforo ligado: sinal de 8 segundos na bolinha '
      '(se ligada e liberada) ou em notificação silenciosa '
      'na gaveta. Só oferta exclusiva.',
    );
  }

  Future<void> _salvarLimiares() async {
    final verde = parseNum(_limiarVerde.text);
    final amarelo = parseNum(_limiarAmarelo.text);
    final limiares = LimiaresSemaforo(
      verdeMinimoPorKm: verde,
      amareloMinimoPorKm: amarelo,
    );
    if (!limiares.valido) {
      _avisar(
        'Confira os valores: o verde precisa ser maior '
        'que o amarelo, e os dois maiores que zero.',
      );
      return;
    }
    await Preferencias().salvarSemaforoLimiares(verde, amarelo);
    _avisar('Valores do semáforo salvos.');
  }

  Future<void> _aplicarLembrete(bool ativo, TimeOfDay hora) async {
    final prefs = Preferencias();
    await prefs.salvarLembreteAtivo(ativo);
    await prefs.salvarLembreteHora(
      '${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')}',
    );
    await ServicoLembrete().agendar(
      ativo: ativo,
      hora: hora.hour,
      minuto: hora.minute,
    );
    if (mounted) {
      setState(() {
        _lembreteAtivo = ativo;
        _lembreteHora = hora;
      });
    }
  }

  /// v54: estado único da seção (manual + automático fundidos).
  EstadoUnicoAtualizacao get _estadoUnico => estadoUnicoAtualizacao(
    manual: _estadoManual,
    versaoNovaManual:
        _novaManual?.versionName ?? _atualizacaoAutomatica.prontaNome,
    percentualManual: _percentualManual,
    automatica: _atualizacaoAutomatica,
    codigoInstalado: _versaoCodigo,
  );

  /// v48: toque no botão manual. Verificar ignora throttle e
  /// chave automática; baixar mostra percentual no próprio
  /// botão; pronta instala com um toque. Com corrida aberta,
  /// avisa e espera — igual ao automático, nada interrompe.
  /// v54: o toque segue o estado único — versão baixada pela
  /// automática instala direto, sem verificar antes.
  Future<void> _tocarAtualizacaoManual() async {
    final servico = ServicoAtualizacao();
    final unico = _estadoUnico.estado;
    if (unico == EstadoBotaoAtualizacao.verificando ||
        unico == EstadoBotaoAtualizacao.baixando) {
      return;
    }
    if (unico == EstadoBotaoAtualizacao.pronta) {
      if (_atualizacaoAutomatica.corridaAberta) {
        _avisar(
          'Você está em corrida: instale quando ela '
          'fechar, para não interromper nada.',
        );
        return;
      }
      final status = await servico.instalarPronta();
      if (!mounted) return;
      await _recarregar();
      if (!mounted) return;
      // v63: recarrega antes de avisar — se o estado final é
      // pronta/baixando, erro residual não aparece junto.
      final mensagem = mensagemAposTentativaAtualizacao(
        status: status,
        estadoApos: _estadoUnico,
      );
      if (mensagem != null) _avisar(mensagem);
      return;
    }
    if (_estadoManual == EstadoBotaoAtualizacao.disponivel &&
        _novaManual != null) {
      if (_atualizacaoAutomatica.corridaAberta) {
        _avisar(
          'Você está em corrida: baixe e instale quando '
          'ela fechar, para não interromper nada.',
        );
        return;
      }
      final nova = _novaManual!;
      // Já baixada pela automática? Instala a pronta, sem
      // baixar de novo.
      if (_atualizacaoAutomatica.prontaCodigo == nova.versionCode) {
        setState(() => _estadoManual = EstadoBotaoAtualizacao.pronta);
        return;
      }
      setState(() {
        _estadoManual = EstadoBotaoAtualizacao.baixando;
        _percentualManual = -1;
      });
      final status = await servico.baixarEInstalar(
        nova,
        aoProgresso: (pct) {
          if (mounted) setState(() => _percentualManual = pct);
        },
      );
      if (!mounted) return;
      if (status == 'instalando') {
        setState(() => _estadoManual = EstadoBotaoAtualizacao.pronta);
        return;
      }
      if (status == 'baixando-fundo') {
        // v63: segue em segundo plano; a Conta acompanha pelo
        // timer de baixando e vira pronta sozinha.
        setState(() => _estadoManual = EstadoBotaoAtualizacao.baixando);
        await _recarregar();
        return;
      }
      await _recarregar();
      if (!mounted) return;
      // v63: a automática pode ter baixado e conferido enquanto
      // a tentativa manual falhava; pronta vence o erro.
      if (_estadoUnico.estado == EstadoBotaoAtualizacao.pronta) {
        setState(() => _estadoManual = EstadoBotaoAtualizacao.pronta);
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        return;
      }
      setState(() => _estadoManual = EstadoBotaoAtualizacao.erro);
      final mensagem = mensagemAposTentativaAtualizacao(
        status: status,
        estadoApos: _estadoUnico,
      );
      if (mensagem != null) _avisar(mensagem);
      return;
    }
    setState(() => _estadoManual = EstadoBotaoAtualizacao.verificando);
    final r = await servico.verificarManual();
    if (!mounted) return;
    setState(() {
      _estadoManual = r.estado;
      _novaManual = r.atualizacao;
      _percentualManual = -1;
      if (r.estado == EstadoBotaoAtualizacao.disponivel &&
          r.atualizacao != null &&
          _atualizacaoAutomatica.prontaCodigo == r.atualizacao!.versionCode) {
        _estadoManual = EstadoBotaoAtualizacao.pronta;
      }
    });
    await _recarregar();
  }

  void _avisar(String msg) {
    mostrarAvisoSeguro(context, SnackBar(content: Text(msg)));
  }

  Future<void> _rodar(Future<void> Function() acao, String? sucesso) async {
    if (_ocupado) return;
    setState(() {
      _ocupado = true;
    });
    try {
      await acao();
      widget.versaoDados.value++;
      await _recarregar();
      if (mounted && sucesso != null) _avisar(sucesso);
    } on ContaGoogleExistenteException catch (e) {
      if (mounted) await _confirmarContaGoogleExistente(e);
    } on ContaException catch (e) {
      if (mounted) _avisar(e.mensagem);
    } catch (_) {
      if (mounted) _avisar('Não consegui completar agora. Tente de novo.');
    } finally {
      // Auditoria v81 (Fila): senha não fica guardada no
      // campo depois da ação de conta.
      senha.clear();
      if (mounted) setState(() => _ocupado = false);
    }
  }

  /// A conta Google já pertence a outra conta do app: nada foi
  /// apagado. Só entra nela se o motorista confirmar aqui.
  Future<void> _confirmarContaGoogleExistente(
    ContaGoogleExistenteException pendente,
  ) async {
    final entrar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Conta Google já vinculada'),
        content: Text(
          'Esta conta Google${pendente.emailGoogle.isEmpty ? '' : ' (${pendente.emailGoogle})'} '
          'já está vinculada a outra conta do app.\n\n'
          'Nada foi apagado. Se você entrar nessa conta, o '
          'histórico deste aparelho migra para ela e passa a '
          'sincronizar com ela.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ficar como estou'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Entrar nessa conta'),
          ),
        ],
      ),
    );
    if (entrar != true) {
      _avisar('Tudo como estava. Nada foi alterado.');
      return;
    }
    try {
      await _conta.entrarNaContaGoogleExistente(pendente);
      widget.versaoDados.value++;
      await _recarregar();
      if (mounted) _avisar('Você entrou com o Google. Dados sincronizando.');
    } on ContaException catch (e) {
      if (mounted) _avisar(e.mensagem);
    }
  }

  Future<void> _exportarBackup() async {
    final backup = await montarBackup(widget.repo);
    final hoje = DateTime.now();
    final nome =
        'controle-backup-'
        '${hoje.year}-${hoje.month.toString().padLeft(2, '0')}-'
        '${hoje.day.toString().padLeft(2, '0')}.json';
    final ok = await ServicoArquivoBackup().salvarBackup(
      nome,
      backupParaJson(backup),
    );
    if (mounted) {
      _avisar(
        ok
            ? 'Backup salvo (${backup.resumo}). Guarde o arquivo em '
                  'lugar seguro.'
            : 'Exportação cancelada.',
      );
    }
  }

  Future<void> _importarBackup() async {
    final texto = await ServicoArquivoBackup().abrirBackup();
    if (texto == null) return;
    BackupDados backup;
    try {
      backup = analisarBackup(texto);
    } on BackupInvalidoException catch (e) {
      if (mounted) _avisar(e.mensagem);
      return;
    }
    if (!mounted) return;
    var aplicarConfig = true;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Importar backup'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('O arquivo tem ${backup.resumo}.'),
              const SizedBox(height: 8),
              const Text(
                'A importação mescla sem apagar nada: dias e '
                'corridas que já existem ficam como estão.',
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Aplicar configurações do backup'),
                subtitle: const Text('Custo do carro, meta, tema e gráfico'),
                value: aplicarConfig,
                onChanged: (v) => setLocal(() => aplicarConfig = v ?? true),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Importar'),
            ),
          ],
        ),
      ),
    );
    if (confirmar != true) return;
    ResultadoImportacao? resultado;
    await _rodar(() async {
      resultado = await importarBackup(
        widget.repo,
        backup,
        aplicarConfig: aplicarConfig,
      );
    }, null);
    if (mounted && resultado != null) _avisar(resultado!.resumo);
  }

  Future<void> _corrigirCorridaAutomatica(Corrida c) async {
    final controller = TextEditingController(
      text: c.valor.toStringAsFixed(2).replaceAll('.', ','),
    );
    final novo = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Corrigir valor da corrida'),
        content: TextField(
          controller: controller,
          inputFormatters: const [formatadorDinheiro],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Valor final R\$',
            helperText: 'O bruto do dia é ajustado pela diferença.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, parseNum(controller.text)),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (novo == null || novo < 0) return;
    await _rodar(
      () => widget.repo.registrarCorridaAutomatica(
        // Confirmar o valor (mesmo igual ao do card) desmarca
        // o reajuste e o valor entra no bruto confirmado.
        c.copiarCom(
          valor: novo,
          status: novo > 0 ? 'fechada' : c.status,
          reajusteAConfirmar: false,
          // v60: confirmar na mão também confirma o valor que
          // veio do OCR — entra no bruto confirmado.
          valorLidoDaTela: false,
          valorAmbiguo: false,
        ),
      ),
      'Valor corrigido.',
    );
  }

  Future<void> _excluirCorridaAutomatica(Corrida c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir registro automático'),
        content: Text(
          'Excluir a corrida ${c.origem} de ${brl(c.valor)} '
          '(${c.data} ${c.hora})? O valor sai do bruto do dia.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _rodar(() => widget.repo.excluirCorrida(c), 'Registro excluído.');
  }

  Future<String> _montarPacote() async {
    await _recarregar();
    final log = await ServicoLeituraCorrida().logDiagnostico();
    return montarPacoteFeedback(
      versaoApp: _versaoApp,
      versaoCodigo: _versaoCodigo,
      estado: _estadoLeitor,
      corridasRecentes: _corridasAutomaticas,
      logMascarado: log,
      agora: DateTime.now(),
    );
  }

  /// v63: compartilhamento do Android (WhatsApp/Drive), com a
  /// última imagem do OCR. Continua como caminho alternativo.
  Future<void> _compartilharFeedback() async {
    final pacote = await _montarPacote();
    final r = await ServicoLeituraCorrida().compartilharFeedback(pacote);
    if (!mounted) return;
    if (!r.ok) {
      _avisar('Não consegui montar o feedback: ${r.detalhe}');
    }
  }

  /// v78: feedback multiusuário para a caixa central no
  /// Supabase, carimbado com a conta (nome/e-mail, sem foto),
  /// versão, aparelho e Android. Relato opcional. Nada sai
  /// sem este toque; sem login ou sem a caixa configurada,
  /// diz o que falta em vez de fingir envio.
  Future<void> _enviarFeedback() async {
    final relatoCtrl = TextEditingController();
    final escolha = await showDialog<({bool compartilhar, String relato})>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enviar feedback'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Um toque manda tudo para a caixa central: seu '
              'nome, e-mail, versão e aparelho, diagnóstico, '
              'últimas corridas, o log do depurador de tela '
              'se ele estiver ligado e a última imagem '
              'coletada se for recente. O registro das '
              'corridas nunca guarda nome de passageiro nem '
              'endereço completo; depurador e imagem são a '
              'exceção deste envio, só neste toque.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: relatoCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'O que aconteceu? (opcional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(ctx, (compartilhar: true, relato: '')),
            child: const Text('Compartilhar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, (
              compartilhar: false,
              relato: relatoCtrl.text,
            )),
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
    if (escolha == null || !mounted) return;
    if (escolha.compartilhar) {
      // Botão Compartilhar: caminho antigo, com imagem do OCR.
      await _compartilharFeedback();
      return;
    }
    final relato = escolha.relato;
    final estado = _conta.estado();
    if (!estado.logado ||
        estado.anonimo ||
        estado.email.isEmpty ||
        !(estado.comGoogle || estado.emailVerificado)) {
      _avisar(
        'Entre com sua conta Google (Conta, no topo) para o '
        'feedback sair carimbado com seu nome e e-mail '
        'confirmados.',
      );
      return;
    }
    // Botão único (Marcus 30/12): diagnóstico + depurador
    // ligado + imagem OCR recente, tudo neste envio.
    final servico = ServicoLeituraCorrida();
    final statusDepurador = await servico.diagnosticoDetalhadoStatus();
    final imagemBase64 = await servico.imagemFeedbackBase64();
    final pacote = montarPacoteFeedbackCompleto(
      pacoteBase: await _montarPacote(),
      depuradorLigado: statusDepurador.ligado,
      logDepurador: statusDepurador.ligado
          ? await servico.textoDiagnosticoDetalhado()
          : '',
      imagemBase64: imagemBase64,
    );
    final aparelho = await servico.infoAparelho();
    try {
      await ServicoFeedbackCentral().enviar(
        montarLinhaFeedback(
          contaNome: estado.nome,
          contaEmail: estado.email,
          contaUid: estado.uid,
          versaoApp: _versaoApp,
          versaoCodigo: _versaoCodigo,
          aparelhoModelo: aparelho.modelo,
          android: aparelho.android,
          relato: relato,
          pacote: pacote,
        ),
      );
      // Imagem só apaga depois do envio confirmado E se ela
      // realmente foi no pacote (auditoria 30/12: declarada
      // fora por limite não pode ser apagada sem enviar).
      if (imagemBase64.isNotEmpty && pacote.contains(imagemBase64)) {
        await servico.apagarImagemFeedback();
      }
      if (mounted) _avisar('Feedback enviado. Obrigado!');
    } on FeedbackCentralException catch (e) {
      if (mounted) _avisar(e.mensagem);
    }
  }

  Future<void> _compartilharLogLeitura() async {
    if (!podeVerDebug(_nivel)) return;
    final log = await ServicoLeituraCorrida().logDiagnostico();
    final texto = log.trim().isEmpty
        ? 'Controle Diário — diagnóstico da leitura de corrida\n'
              'Nenhum evento registrado ainda. Ative a leitura, faça '
              'uma corrida e volte aqui.'
        : 'Controle Diário — diagnóstico da leitura de corrida '
              '(textos mascarados, sem nome nem endereço)\n$log';
    await ServicoLeituraCorrida().compartilharLog(texto);
  }

  Future<void> _compartilharDiagnosticoDetalhado() async {
    if (!podeVerDebug(_nivel)) return;
    // v27: anexo zip via FileProvider (o dump como texto no
    // intent estourava o limite do Android e nada acontecia).
    final r = await ServicoLeituraCorrida().compartilharLogDepurador();
    if (!mounted) return;
    _avisar(
      r.ok
          ? 'Compartilhando ${r.detalhe} — escolha o app de destino.'
          : 'Não consegui compartilhar o log: ${r.detalhe}. '
                'Use "Salvar log em Downloads" e anexe o arquivo.',
    );
  }

  Future<void> _salvarLogDownloads() async {
    final r = await ServicoLeituraCorrida().salvarLogDownloads();
    if (!mounted) return;
    if (!r.ok) {
      _avisar('Não consegui salvar o log: ${r.detalhe}');
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log salvo'),
        content: Text(
          'Arquivo: ${r.detalhe}\n\n'
          'Para enviar: abra o WhatsApp, toque no clipe de '
          'anexo > Documento e escolha esse arquivo na pasta '
          'Downloads.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendi'),
          ),
        ],
      ),
    );
  }

  /// Horas em corrida hoje e no ciclo 6+1 (só aceite→fim
  /// detectados; sem fim detectado fica fora e é avisado).
  String _resumoHorasCorrida(List<Corrida> todas, ConfigMotorista config) {
    String iso(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final hoje = DateTime.now();
    // v77: mesma janela do ciclo dos relatórios/voz (fonte
    // única). No dia do pagamento o ciclo de trabalho já
    // fechou ontem: as corridas de hoje não entram nele, e o
    // rótulo declara isso (antes "Ciclo: 36min" menor que
    // "Hoje: 1h24" parecia bug de soma).
    final vencimento = proximoVencimento(iso(hoje), config.diaVencimentoSemana);
    final (iniCiclo, fimCiclo, _) = janelaPeriodo(
      PeriodoConsulta.cicloAtual,
      config,
      iso(hoje),
    );
    final datasCiclo = {
      for (
        var d = iniCiclo;
        d.isBefore(fimCiclo);
        d = d.add(const Duration(days: 1))
      )
        iso(d),
    };
    final rotuloCiclo = iso(vencimento) == iso(hoje)
        ? 'Ciclo até ontem'
        : 'Ciclo';
    final doDia = horasEmCorrida(todas, {iso(hoje)});
    final doCiclo = horasEmCorrida(todas, datasCiclo);
    if (doDia.comDuracao == 0 && doCiclo.comDuracao == 0) return '';
    final partes = <String>[
      if (doDia.comDuracao > 0)
        'Hoje: ${formatarDuracao(doDia.total)} em corrida',
      if (doCiclo.comDuracao > 0)
        '$rotuloCiclo: ${formatarDuracao(doCiclo.total)} em corrida',
      if (doCiclo.semFim > 0)
        '${doCiclo.semFim} sem fim detectado (fora da soma)',
    ];
    return partes.join(' • ');
  }

  String _resumoCorridaAutomatica(Corrida c) {
    String hhmm(int ms) {
      final d = DateTime.fromMillisecondsSinceEpoch(ms);
      return '${d.hour.toString().padLeft(2, '0')}:'
          '${d.minute.toString().padLeft(2, '0')}';
    }

    final dur = c.duracao;
    final partes = <String>[
      '${c.data.split('-').reversed.join('/')} ${c.hora}',
      if (c.categoria.isNotEmpty) c.categoria,
      if (c.agendada) 'agendada — ganho só confirma no horário com embarque',
      if (c.agendadaVencida) 'agendada vencida sem embarque — conferir',
      if (c.cancelada) 'agendada cancelada — sem valor',
      if (c.rascunho && c.valor <= 0)
        'em andamento — valor do card não capturado, conferir',
      if (c.rascunho && c.valor > 0) 'em andamento — valor do card',
      if (c.valorPendente)
        'valor do card não capturado (fora do bruto) — corrija no menu',
      if (c.reajusteAConfirmar)
        'reajuste a confirmar — valor do card provisório, fora '
            'do bruto; confirme o valor real no menu',
      if (c.valorLidoDaTela) 'valor lido da tela — conferir',
      if (c.inicioMs > 0 && c.fimMs > 0)
        '${hhmm(c.inicioMs)}→${hhmm(c.fimMs)}'
            '${dur != null ? ' (${formatarDuracao(dur)})' : ''}'
      else if (c.inicioMs > 0)
        'início ${hhmm(c.inicioMs)}, fim não detectado',
      if (c.kmTotal > 0) '${numeroBr(c.kmIda)} + ${numeroBr(c.kmDestino)} km',
      if (c.rsKmTotal > 0) '${brl(c.rsKmTotal)}/km total',
      if (c.paradas > 0)
        '${c.paradas} ${c.paradas == 1 ? 'parada' : 'paradas'}',
      if (c.bairroDestino.isNotEmpty)
        '→ ${c.bairroDestino}, ${c.cidadeDestino}'
            '${c.ufDestino.isEmpty ? '' : '-${c.ufDestino}'}',
    ];
    return partes.join(' • ');
  }

  Future<void> _limparDados() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Limpar todos os dados'),
        content: const Text(
          'Apagar todos os lançamentos, corridas e fechamentos deste '
          'aparelho e da nuvem sincronizada? As configurações do '
          'motorista ficam. Isso não tem volta.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE5484D),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Limpar tudo'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _rodar(
      () => widget.repo.limparTodosDados(),
      'Dados limpos. Começando do zero.',
    );
  }

  Widget _campoSenha(String label, TextEditingController c) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        obscureText: true,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  /// Ordem dos cartões na tela, para a entrada escalonada (v32).
  int _ordemCartao = 0;

  /// v57: cartão virou seção expansível com cabeçalho-resumo.
  Widget _secaoExpansivel({
    required String id,
    required String titulo,
    required String resumo,
    required IconData icone,
    String? subtitulo,
    Widget? trailing,
    bool alerta = false,
    required List<Widget> filhos,
  }) {
    return EntradaSuave(
      indice: _ordemCartao++,
      child: SecaoExpansivelConta(
        titulo: titulo,
        resumo: resumo,
        icone: icone,
        subtitulo: subtitulo,
        trailing: trailing,
        alerta: alerta,
        aberta: _secoesAbertas.contains(id),
        onAlternar: () => _alternarSecao(id),
        children: filhos,
      ),
    );
  }

  /// v57: subseção recolhida dentro da Leitura (diagnóstico,
  /// depurador, corridas): fechada por padrão.
  Widget _subsecao({
    required String id,
    required String titulo,
    required String resumo,
    required IconData icone,
    bool alerta = false,
    bool visivel = true,
    required List<Widget> filhos,
  }) {
    if (!visivel) return const SizedBox.shrink();
    return SecaoExpansivelConta(
      titulo: titulo,
      resumo: resumo,
      icone: icone,
      alerta: alerta,
      aninhada: true,
      aberta: _secoesAbertas.contains(id),
      onAlternar: () => _alternarSecao(id),
      children: filhos,
    );
  }

  /// Área Adaptações (v36): interruptores individuais com
  /// texto simples e prévia onde dá. Mudou, vale na hora e
  /// persiste.
  Widget _adaptacoes(BuildContext context) {
    final notifier = AdaptacoesScope.notifierDe(context);
    if (notifier == null) return const SizedBox.shrink();
    return ValueListenableBuilder<Adaptacoes>(
      valueListenable: notifier,
      builder: (context, ad, _) {
        Future<void> salvar(Adaptacoes nova) async {
          notifier.value = nova;
          await Preferencias().salvarAdaptacoes(nova.paraJson());
        }

        Widget grupo(String titulo) => Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 2),
          child: Text(
            titulo.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall,
          ),
        );
        Widget interruptor({
          required IconData icone,
          required String titulo,
          required String ajuda,
          required bool valor,
          required ValueChanged<bool> aoMudar,
        }) => SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: Icon(icone),
          title: Text(titulo),
          subtitle: Text(ajuda),
          value: valor,
          onChanged: aoMudar,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            grupo('Visão'),
            interruptor(
              icone: Icons.text_increase_outlined,
              titulo: 'Fonte maior',
              ajuda:
                  'Letras maiores em todo o app. Arraste para '
                  'escolher o tamanho.',
              valor: ad.fonteMaior,
              aoMudar: (v) => salvar(ad.copyWith(fonteMaior: v)),
            ),
            if (ad.fonteMaior) ...[
              Slider(
                value: ad.escalaFonte,
                min: 1.1,
                max: 1.6,
                divisions: 10,
                label: '${(ad.escalaFonte * 100).round()}%',
                onChanged: (v) => salvar(ad.copyWith(escalaFonte: v)),
              ),
              Text(
                'Prévia: líquido de hoje R\$ 493,19',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
            ],
            interruptor(
              icone: Icons.wb_twilight_outlined,
              titulo: 'Sem clarão',
              ajuda:
                  'Tira o clarão da abertura e deixa os brilhos '
                  'bem discretos. Para quem tem sensibilidade '
                  'à luz.',
              valor: ad.semClarao,
              aoMudar: (v) => salvar(ad.copyWith(semClarao: v)),
            ),
            interruptor(
              icone: Icons.center_focus_strong_outlined,
              titulo: 'Informação no centro',
              ajuda:
                  'O líquido e a meta de hoje ficam no meio da '
                  'tela, fáceis de achar sem olhar para os lados.',
              valor: ad.infoCentro,
              aoMudar: (v) => salvar(ad.copyWith(infoCentro: v)),
            ),
            grupo('Motor'),
            interruptor(
              icone: Icons.touch_app_outlined,
              titulo: 'Botões grandes',
              ajuda:
                  'Botões mais altos e espaçados, mais fáceis de '
                  'acertar com tremor ou pouca precisão.',
              valor: ad.botoesGrandes,
              aoMudar: (v) => salvar(ad.copyWith(botoesGrandes: v)),
            ),
            if (ad.botoesGrandes) ...[
              FilledButton(
                onPressed: () {},
                child: const Text('Prévia do botão grande'),
              ),
              const SizedBox(height: 6),
            ],
            interruptor(
              icone: Icons.thumb_up_alt_outlined,
              titulo: 'Ação no polegar',
              ajuda:
                  'Botão "Falar corrida" embaixo, no alcance do '
                  'polegar, para usar com uma mão só.',
              valor: ad.acaoPolegar,
              aoMudar: (v) => salvar(ad.copyWith(acaoPolegar: v)),
            ),
            grupo('Leitura'),
            interruptor(
              icone: Icons.menu_book_outlined,
              titulo: 'Fonte limpa e espaçada',
              ajuda:
                  'Letras e palavras mais separadas, linhas com '
                  'mais respiro. Ajuda quem tem dislexia.',
              valor: ad.fonteLimpa,
              aoMudar: (v) => salvar(ad.copyWith(fonteLimpa: v)),
            ),
            interruptor(
              icone: Icons.undo_outlined,
              titulo: 'Erro fácil de desfazer',
              ajuda:
                  'Excluir um lançamento oferece o botão '
                  'Desfazer por alguns segundos.',
              valor: ad.fluxoSimples,
              aoMudar: (v) => salvar(ad.copyWith(fluxoSimples: v)),
            ),
            grupo('Audição'),
            interruptor(
              icone: Icons.record_voice_over_outlined,
              titulo: 'Texto e voz sempre',
              ajuda:
                  'Tudo que o app fala aparece escrito, e o '
                  'resumo de hoje ganha o botão de ouvir.',
              valor: ad.canaisDuplos,
              aoMudar: (v) => salvar(ad.copyWith(canaisDuplos: v)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    _ordemCartao = 0;
    final logadoComConta = _estado.logado && !_estado.anonimo;
    final tema = Theme.of(context);
    // v58: a barra do sistema é limite — nada rola atrás dela.
    final conteudo = LimiteInferior(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            _secaoExpansivel(
              id: 'conta',
              titulo: context.texto('conta.suaConta'),
              resumo: logadoComConta
                  ? '● Logado${_estado.email.isEmpty ? '' : ' como ${_estado.email}'}'
                  : '○ Sem conta (uso local/anônimo)',
              icone: Icons.account_circle_outlined,
              subtitulo:
                  'Login é opcional. Entrar vincula o uso '
                  'atual: nada do que já foi lançado se perde.',
              filhos: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: tema.colorScheme.primaryContainer,
                      child: Icon(
                        logadoComConta
                            ? Icons.account_circle
                            : Icons.account_circle_outlined,
                        color: tema.colorScheme.onPrimaryContainer,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        _estado.descricao,
                        style: tema.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (!_estado.comGoogle)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.login),
                    label: const Text('Entrar com Google'),
                    onPressed: _ocupado
                        ? null
                        : () => _rodar(
                            _conta.entrarComGoogle,
                            'Google vinculado. Seus dados continuam e '
                            'agora sincronizam com a conta.',
                          ),
                  ),
                if (!logadoComConta) ...[
                  const SizedBox(height: 16),
                  campo('E-mail', email, hint: 'voce@email.com', email: true),
                  _campoSenha('Senha', senha),
                  FilledButton(
                    onPressed: _ocupado
                        ? null
                        : () => _rodar(
                            () => _conta.criarConta(email.text, senha.text),
                            'Conta criada. Seus dados continuam e agora '
                            'sincronizam com a conta.',
                          ),
                    child: const Text('Criar conta'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _ocupado
                        ? null
                        : () => _rodar(
                            () => _conta.entrar(email.text, senha.text),
                            'Você entrou. Dados sincronizando.',
                          ),
                    child: const Text('Entrar'),
                  ),
                  TextButton(
                    onPressed: _ocupado
                        ? null
                        : () => _rodar(
                            () => _conta.recuperarSenha(email.text),
                            'Se o e-mail tiver conta, o link de recuperação '
                            'foi enviado.',
                          ),
                    child: const Text('Esqueci minha senha'),
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.logout),
                    label: const Text('Sair da conta'),
                    onPressed: _ocupado
                        ? null
                        : () => _rodar(
                            _conta.sair,
                            'Você saiu. Os dados continuam neste aparelho.',
                          ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            // Aparência: resumo do cabeçalho acompanha modo/paleta.
            ValueListenableBuilder<ThemeMode>(
              valueListenable: widget.temaModo,
              builder: (context, modo, _) => ValueListenableBuilder<PaletaTema>(
                valueListenable: widget.temaPaleta,
                builder: (context, paleta, _) => _secaoExpansivel(
                  id: 'aparencia',
                  titulo: context.texto('conta.aparencia'),
                  resumo: resumoAparenciaCabecalho(modo, paleta),
                  icone: Icons.palette_outlined,
                  subtitulo:
                      'Automático: claro das 06h às 18h, escuro à noite.',
                  filhos: [
                    ValueListenableBuilder<ThemeMode>(
                      valueListenable: widget.temaModo,
                      builder: (context, modo, _) => SegmentedButton<ThemeMode>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(Icons.brightness_auto_outlined),
                            label: Text('Automático'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode_outlined),
                            label: Text('Claro'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode_outlined),
                            label: Text('Escuro'),
                          ),
                        ],
                        selected: {modo},
                        onSelectionChanged: (s) async {
                          widget.temaModo.value = s.first;
                          await Preferencias().salvarTemaModo(
                            s.first == ThemeMode.light
                                ? 'claro'
                                : s.first == ThemeMode.dark
                                ? 'escuro'
                                : 'automatico',
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Paleta de cores',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    ValueListenableBuilder<PaletaTema>(
                      valueListenable: widget.temaPaleta,
                      builder: (context, paleta, _) => Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final p in PaletaTema.values)
                            ChoiceChip(
                              avatar: CircleAvatar(
                                radius: 8,
                                backgroundColor: coresDaPaleta(
                                  p,
                                  Theme.of(context).brightness ==
                                      Brightness.dark,
                                ).primario,
                              ),
                              label: Text(p.nome),
                              selected: paleta == p,
                              onSelected: (_) async {
                                widget.temaPaleta.value = p;
                                await Preferencias().salvarTemaPaleta(p.id);
                              },
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Adaptações: resumo conta as ligadas.
            Builder(
              builder: (context) {
                final notifier = AdaptacoesScope.notifierDe(context);
                Widget secaoAdapt(Adaptacoes ad) => _secaoExpansivel(
                  id: 'adaptacoes',
                  titulo: 'Adaptações',
                  resumo: resumoAdaptacoesCabecalho(ad),
                  icone: Icons.accessibility_outlined,
                  subtitulo:
                      'Ligue só o que ajuda você. Cada uma muda o app '
                      'na hora e fica guardada neste aparelho.',
                  filhos: [_adaptacoes(context)],
                );
                if (notifier == null) {
                  return secaoAdapt(const Adaptacoes());
                }
                return ValueListenableBuilder<Adaptacoes>(
                  valueListenable: notifier,
                  builder: (context, ad, _) => secaoAdapt(ad),
                );
              },
            ),
            const SizedBox(height: 12),
            _secaoExpansivel(
              id: 'lembrete',
              titulo: context.texto('conta.lembrete'),
              resumo: _lembreteAtivo
                  ? '● Ligado — todos os dias às '
                        '${_lembreteHora.format(context)}'
                  : '○ Desligado',
              icone: Icons.notifications_outlined,
              subtitulo:
                  'Notificação diária para fechar o dia e '
                  'lançar o km final.',
              filhos: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Lembrar de fechar o dia'),
                  subtitle: Text(
                    _lembreteAtivo
                        ? 'Todos os dias às ${_lembreteHora.format(context)}'
                        : 'Desligado',
                  ),
                  value: _lembreteAtivo,
                  onChanged: (v) async {
                    if (v) {
                      final ok = await ServicoLembrete()
                          .pedirPermissaoNotificacao();
                      if (!ok && mounted) {
                        _avisar(
                          'Sem permissão de notificação, o lembrete '
                          'não aparece. Libere nas configurações do Android.',
                        );
                      }
                    }
                    await _aplicarLembrete(v, _lembreteHora);
                  },
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.schedule_outlined),
                  label: Text('Horário: ${_lembreteHora.format(context)}'),
                  onPressed: () async {
                    final escolhida = await showTimePicker(
                      context: context,
                      initialTime: _lembreteHora,
                    );
                    if (escolhida != null) {
                      await _aplicarLembrete(_lembreteAtivo, escolhida);
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            _secaoExpansivel(
              id: 'atualizacao',
              titulo: 'Atualização do app',
              resumo: resumoAtualizacaoCabecalho(
                _estadoUnico,
                automaticaLigada: _atualizacaoAutomatica.ligada,
                versaoInstalada: _versaoApp,
              ),
              icone: Icons.system_update_outlined,
              alerta:
                  _estadoUnico.estado == EstadoBotaoAtualizacao.pronta ||
                  _estadoUnico.estado == EstadoBotaoAtualizacao.disponivel ||
                  _estadoUnico.estado == EstadoBotaoAtualizacao.erro,
              subtitulo:
                  'O app verifica e baixa sozinho; instalar pede '
                  'um toque seu e a confirmação do Android.',
              filhos: [
                // v54: um bloco só — estado único decide texto e o
                // único botão; nada de bloco do automático embaixo
                // duplicando instalar/baixando/falha.
                BlocoAtualizacaoApp(
                  versaoInstalada: _versaoApp,
                  unico: _estadoUnico,
                  automaticaLigada: _atualizacaoAutomatica.ligada,
                  corridaAberta: _atualizacaoAutomatica.corridaAberta,
                  textoFalha: textoFalhaAtualizacao(
                    _atualizacaoAutomatica.ultimoStatus,
                    temProntaOuBaixando:
                        _estadoUnico.estado == EstadoBotaoAtualizacao.pronta ||
                        _estadoUnico.estado == EstadoBotaoAtualizacao.baixando,
                  ),
                  onBotao: _tocarAtualizacaoManual,
                  onAutomatica: (v) async {
                    final estado = await ServicoAtualizacao().definirAutomatica(
                      v,
                    );
                    if (!mounted) return;
                    setState(() => _atualizacaoAutomatica = estado);
                    _avisar(
                      v
                          ? 'Atualização automática ligada.'
                          : 'Atualização automática desligada: nada '
                                'será baixado sozinho.',
                    );
                    if (v) {
                      await ServicoAtualizacao().verificarAutomatica();
                      await _recarregar();
                    }
                  },
                ),
                // v70: changelog sob demanda, discreto — a
                // tela automática aparece uma vez ao atualizar.
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.new_releases_outlined),
                    label: const Text('O que mudou'),
                    onPressed: () => mostrarChangelog(
                      context,
                      changelogParaConsulta(_versaoCodigo),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _secaoExpansivel(
              id: 'leitura',
              titulo: context.texto('conta.leitura'),
              resumo: resumoLeituraCabecalho(
                monitoramentoLigado: _monitoramentoLigado,
                leituraAtiva: _leituraAtiva,
                aguardandoValor: _corridasAutomaticas
                    .where((c) => c.valorPendente || c.reajusteAConfirmar)
                    .length,
              ),
              icone: Icons.directions_car_outlined,
              alerta:
                  !_monitoramentoLigado ||
                  _semNotificacao ||
                  _corridasAutomaticas.any(
                    (c) => c.valorPendente || c.reajusteAConfirmar,
                  ),
              // v57: interruptor do monitoramento NO cabeçalho —
              // o que ele usa sempre, sem abrir a seção e sem
              // duplicar o controle dentro dela.
              trailing: Semantics(
                label: 'Monitoramento de corridas',
                child: Switch(
                  value: _monitoramentoLigado,
                  onChanged: (v) async {
                    await ServicoLeituraCorrida().definirMonitoramento(v);
                    // Religar restaura a bolinha pela
                    // preferência guardada; desligar esconde.
                    await ServicoBolinha().sincronizar();
                    await _recarregar();
                    if (mounted) {
                      _avisar(
                        v
                            ? 'Monitoramento ligado: voltou como '
                                  'estava.'
                            : 'Desligado: sem leitura e sem '
                                  'notificação. Religue aqui '
                                  'quando quiser — não precisa '
                                  'conceder a acessibilidade de '
                                  'novo.',
                      );
                    }
                  },
                ),
              ),
              subtitulo:
                  'Registra sozinho a corrida já aceita na '
                  'Uber e na 99. Somente registro: o app nunca '
                  'aceita, recusa ou clica em nada.',
              filhos: [
                // v23/v57: interruptor principal fica no cabeçalho
                // da seção (um só); aqui fica a explicação.
                // Desligado = zero leitura de tela, sem revogar a
                // acessibilidade do Android.
                Text(
                  textoMonitoramentoMotorista(
                    monitoramentoLigado: _monitoramentoLigado,
                    leituraAtiva: _leituraAtiva,
                    conectado: !_estadoLeitor.habilitadoSemConexao,
                    notificacaoPermitida: _notificacaoPermitida,
                  ),
                  style: tema.textTheme.bodyMedium,
                ),
                if (_semNotificacao) ...[
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: const Text('Permitir notificação'),
                    onPressed: _permitirNotificacao,
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  icon: const Icon(Icons.send_outlined),
                  label: const Text('Enviar feedback'),
                  onPressed: _enviarFeedback,
                ),
                const SizedBox(height: 4),
                Text(
                  'Um toque: vai para a caixa central carimbado '
                  'com sua conta (nome e e-mail), versão e '
                  'aparelho, com diagnóstico sem nome de '
                  'passageiro nem endereço completo. Nada vai '
                  'pra nuvem sem esse toque. Compartilhar '
                  '(WhatsApp/Drive, com a última imagem do OCR) '
                  'continua disponível no diálogo.',
                  style: tema.textTheme.bodySmall,
                ),
                // v44: leitura do card pela tela (captura + OCR)
                // com divulgação clara; desligada volta ao valor
                // pendente editável, sem captura nenhuma.
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ler valor do card pela tela'),
                  subtitle: Text(
                    _lerTelaLigado
                        ? 'Lê valor, km e tempo quando o card não entrega '
                              'esses dados. A imagem fica no aparelho por '
                              'até 30 minutos, só para envio de feedback.'
                        : 'Desligado: não captura a tela. Sem valor no '
                              'card, você preenche na lista.',
                  ),
                  value: _lerTelaLigado,
                  onChanged: (v) async {
                    await ServicoLeituraCorrida().definirLerTela(v);
                    await _recarregar();
                    if (mounted) {
                      _avisar(
                        v
                            ? 'Leitura do card pela tela ligada.'
                            : 'Leitura pela tela desligada: nenhuma '
                                  'captura será feita.',
                      );
                    }
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Bairro pela localização precisa'),
                  subtitle: Text(
                    textoLocalizacaoPrecisaConta(
                      ligada: _locPrecisaLigada,
                      permitida: _locPrecisaPermitida,
                    ),
                  ),
                  value: _locPrecisaLigada,
                  onChanged: _alternarLocalizacaoPrecisa,
                ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Saiba mais sobre a leitura'),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Quando ligada, a leitura captura a tela uma vez '
                        'se o card não mostrar o valor. A imagem fica '
                        'somente neste aparelho por até 30 minutos e só '
                        'é anexada se você tocar em "Enviar feedback". '
                        'Ela é apagada após o envio ou ao expirar, não é '
                        'enviada sozinha e nunca entra no log. O valor '
                        'lido fica marcado para você conferir.',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      _estadoLeitor.monitorando
                          ? Icons.check_circle_outline
                          : Icons.pause_circle_outline,
                      color: _estadoLeitor.monitorando
                          ? tema.colorScheme.primary
                          : tema.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        !_monitoramentoLigado
                            ? 'Desligado aqui no app: nenhuma tela '
                                  'é lida e nenhuma notificação '
                                  'aparece. Religue no interruptor '
                                  'acima — a acessibilidade do '
                                  'Android continua concedida.'
                            : !_leituraAtiva
                            ? 'Leitura desligada. Ative nas configurações '
                                  'de acessibilidade do Android.'
                            : _estadoLeitor.habilitadoSemConexao
                            ? 'Acessibilidade habilitada, mas o '
                                  'serviço não está conectado — '
                                  'nenhuma tela está sendo lida. '
                                  'Desligue e ligue de novo nas '
                                  'configurações de acessibilidade '
                                  '(botão abaixo): Configurações > '
                                  'Acessibilidade > Apps instalados > '
                                  'Controle Diário — registro de '
                                  'corrida.'
                            : 'Leitura ligada neste aparelho. A '
                                  'notificação "Leitor de corridas '
                                  'ativo" fica visível enquanto '
                                  'estiver ligada, e cada corrida '
                                  'anotada gera um aviso na tela.',
                        style: tema.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _subsecao(
                  id: 'leitura-diagnostico',
                  visivel: podeVerDebug(_nivel),
                  titulo: 'Diagnóstico',
                  resumo: _sinalVida.isEmpty
                      ? '○ Sem sinal de vida ainda'
                      : '● $_sinalVida',
                  icone: Icons.monitor_heart_outlined,
                  filhos: [
                    if (_sinalVida.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.monitor_heart_outlined,
                            size: 20,
                            color: tema.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _sinalVida,
                              style: tema.textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.analytics_outlined,
                          size: 20,
                          color: tema.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            textoContadores(_estadoLeitor, DateTime.now()) +
                                (_diagErroLeitura.isEmpty
                                    ? ''
                                    : '\nErro ao ler o log do depurador: '
                                          '$_diagErroLeitura'),
                            style: tema.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                    // v26 sobrevivencia no HyperOS/MIUI: sem sinal ou
                    // bateria restrita = orientacao curta + botoes que
                    // abrem as telas certas, sem religar no escuro.
                    if (_leituraAtiva &&
                        (_estadoLeitor.habilitadoSemSinal(DateTime.now()) ||
                            !_estadoLeitor.bateriaSemRestricoes)) ...[
                      const SizedBox(height: 12),
                      Text(
                        _estadoLeitor.bateriaSemRestricoes
                            ? 'Bateria do Controle já está sem restrições. '
                                  'Se o sinal parar de novo: ligue o início '
                                  'automático do app (Configurações > Apps > '
                                  'Controle > Início automático) e trave o '
                                  'Controle nos recentes (segurar o cartão > '
                                  'cadeado).'
                            : 'Para o leitor não ser morto em segundo plano '
                                  'no Redmi/HyperOS: 1) libere a bateria do '
                                  'Controle no botão abaixo ("Sem '
                                  'restrições"); 2) ligue o início automático '
                                  '(Configurações > Apps > Controle > Início '
                                  'automático); 3) trave o Controle nos '
                                  'recentes (segurar o cartão > cadeado).',
                        style: tema.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 8),
                      if (!_estadoLeitor.bateriaSemRestricoes)
                        OutlinedButton.icon(
                          icon: const Icon(
                            Icons.battery_charging_full_outlined,
                          ),
                          label: const Text('Liberar bateria do Controle'),
                          onPressed: () async {
                            await ServicoLeituraCorrida()
                                .abrirLiberacaoBateria();
                          },
                        ),
                      if (!_estadoLeitor.bateriaSemRestricoes)
                        const SizedBox(height: 8),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.settings_applications_outlined),
                        label: const Text('Abrir configurações do app'),
                        onPressed: () async {
                          await ServicoLeituraCorrida().abrirConfiguracoesApp();
                        },
                      ),
                    ],
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.restart_alt_outlined),
                      label: const Text('Zerar contadores de diagnóstico'),
                      onPressed: () async {
                        await ServicoLeituraCorrida().zerarContadores();
                        await _recarregar();
                        if (mounted) _avisar('Contadores zerados.');
                      },
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.bug_report_outlined),
                      label: const Text('Compartilhar log de diagnóstico'),
                      onPressed: _compartilharLogLeitura,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _subsecao(
                  id: 'leitura-como-funciona',
                  titulo: 'Como funciona e privacidade',
                  resumo: 'O que é lido, o que nunca entra e avisos',
                  icone: Icons.privacy_tip_outlined,
                  filhos: [
                    Text(
                      'Não force a parada do app: isso derruba o serviço '
                      'de leitura e o Android não religa sozinho — '
                      'religue o serviço na acessibilidade se o sinal '
                      'parar.\n'
                      'Como lê: o app escreve continuamente o que '
                      'a tela da Uber/99 expõe, sem máscara no '
                      'processo; quando você aceita uma corrida, '
                      'extrai só o útil dela — valor, km, '
                      'tempo, categoria, paradas e bairro/cidade/'
                      'estado de embarque e destino.\n'
                      'O que é descartado logo após o uso: nome do '
                      'passageiro e endereço completo (rua/número). '
                      'Eles nunca são gravados — nem no registro da '
                      'corrida, nem no log compartilhado, nem no '
                      'banco, nem na nuvem. A máscara vale para o '
                      'que fica guardado e para o que sai do app.\n'
                      'Os registros de corrida ficam neste aparelho '
                      'e na sua conta sincronizada.\n'
                      '${textoDepuradorPrivacidade(interruptorVisivel: podeVerDebug(_nivel))}\n'
                      'O valor da corrida vem do card da oferta, '
                      'confirmado no aceite. Se o card não for '
                      'capturado, fica marcada "valor do card não '
                      'capturado", fora do '
                      'bruto, pra você corrigir aqui embaixo. Não lance '
                      'a mesma corrida por voz/manual para não duplicar.',
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.accessibility_new_outlined),
                      label: const Text(
                        'Abrir configurações de acessibilidade',
                      ),
                      onPressed: () async {
                        await ServicoLeituraCorrida()
                            .abrirConfiguracoesAcessibilidade();
                      },
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: const Text('Testar aviso de corrida anotada'),
                      onPressed: () async {
                        if (!_monitoramentoLigado) {
                          _avisar(
                            'Monitoramento desligado: nenhum '
                            'aviso aparece. Religue o '
                            'monitoramento pra testar.',
                          );
                          return;
                        }
                        final ok = await ServicoLembrete()
                            .pedirPermissaoNotificacao();
                        await ServicoLeituraCorrida().sincronizarPersistente();
                        await ServicoLeituraCorrida().notificarAnotada(
                          Corrida(
                            data: DateTime.now().toIso8601String().substring(
                              0,
                              10,
                            ),
                            hora: 'agora',
                            valor: 25,
                            origem: 'Teste',
                            automatica: true,
                            kmDestino: 10,
                          ),
                          teste: true,
                        );
                        if (mounted) {
                          _avisar(
                            ok
                                ? 'Aviso de teste enviado — confira a barra de '
                                      'notificações.'
                                : 'Notificações estão negadas para o app; o '
                                      'registro continua, mas sem aviso na tela.',
                          );
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _subsecao(
                  id: 'leitura-depurador',
                  visivel: podeVerDebug(_nivel),
                  titulo: 'Depurador de tela (temporário)',
                  resumo: !_monitoramentoLigado
                      ? '○ Pausado — monitoramento desligado'
                      : _diagLigado
                      ? '● Ligado — $_diagQuantidade tela(s) no log local'
                      : '○ Desligado',
                  icone: Icons.bug_report_outlined,
                  filhos: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Depurador de tela (temporário)'),
                      subtitle: Text(
                        !_monitoramentoLigado
                            ? 'Pausado enquanto o monitoramento estiver '
                                  'desligado: nenhum dump é registrado.'
                            : _diagLigado
                            ? 'Ligado: o app desenha as telas da Uber/99 '
                                  'no log local pra aprender os textos '
                                  'reais. $_diagQuantidade tela(s) '
                                  'guardada(s) neste aparelho (máx. 900, '
                                  'apaga em 144h — 6 dias).'
                            : 'Desligado: nenhum dump novo é registrado.',
                      ),
                      value: _diagLigado,
                      onChanged: (v) async {
                        await ServicoLeituraCorrida()
                            .definirDiagnosticoDetalhado(v);
                        if (!context.mounted) return;
                        if (!v && _diagQuantidade > 0) {
                          final apagar = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Depurador desligado'),
                              content: Text(
                                'Novos dumps não serão registrados. '
                                'Apagar também o log existente '
                                '($_diagQuantidade tela(s))?',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text('Manter log'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Apagar log'),
                                ),
                              ],
                            ),
                          );
                          if (apagar == true) {
                            await ServicoLeituraCorrida()
                                .limparDiagnosticoDetalhado();
                          }
                        }
                        await _recarregar();
                        if (mounted) {
                          _avisar(
                            v
                                ? 'Depurador de tela ligado.'
                                : 'Depurador desligado: nenhum dump novo '
                                      'será registrado.',
                          );
                        }
                      },
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.account_tree_outlined),
                      label: const Text('Compartilhar log do depurador'),
                      onPressed: _compartilharDiagnosticoDetalhado,
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.download_outlined),
                      label: const Text('Salvar log em Downloads'),
                      onPressed: _salvarLogDownloads,
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.delete_sweep_outlined),
                      label: const Text('Apagar log agora'),
                      onPressed: () async {
                        await ServicoLeituraCorrida()
                            .limparDiagnosticoDetalhado();
                        await _recarregar();
                        if (mounted) {
                          _avisar('Log do depurador apagado.');
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _subsecao(
                  id: 'leitura-corridas',
                  visivel: ehTestadorOuMais(_nivel),
                  titulo: 'Corridas registradas automaticamente',
                  resumo: _corridasAutomaticas.isEmpty
                      ? '○ Nenhuma ainda'
                      : '${_corridasAutomaticas.length} registrada(s)'
                            '${_corridasAutomaticas.any((c) => c.valorPendente || c.reajusteAConfirmar) ? ' • ⚠ ${_corridasAutomaticas.where((c) => c.valorPendente || c.reajusteAConfirmar).length} aguardando valor' : ''}',
                  icone: Icons.list_alt_outlined,
                  alerta: _corridasAutomaticas.any(
                    (c) => c.valorPendente || c.reajusteAConfirmar,
                  ),
                  filhos: [
                    if (_corridasAutomaticas.isEmpty)
                      const Text(
                        'Nenhuma corrida automática ainda. Faça uma '
                        'corrida com o monitoramento ligado e ela '
                        'aparece aqui.',
                      ),
                    if (_horasCorridaResumo.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        _horasCorridaResumo,
                        style: tema.textTheme.bodyMedium,
                      ),
                    ],
                    for (final c in _corridasAutomaticas.take(30))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${c.origem}'
                          '${c.categoria.isEmpty ? '' : ' ${c.categoria}'} • '
                          '${c.valor > 0 ? brl(c.valor) : 'valor do card não capturado — conferir'}',
                        ),
                        subtitle: Text(_resumoCorridaAutomatica(c)),
                        trailing: PopupMenuButton<String>(
                          tooltip: 'Corrigir ou excluir',
                          onSelected: (v) => v == 'corrigir'
                              ? _corrigirCorridaAutomatica(c)
                              : _excluirCorridaAutomatica(c),
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'corrigir',
                              child: Text('Corrigir valor'),
                            ),
                            PopupMenuItem(
                              value: 'excluir',
                              child: Text('Excluir'),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            _secaoExpansivel(
              id: 'bolinha_semaforo',
              titulo: 'Bolinha e semáforo',
              resumo:
                  '${_bolinhaLigada ? '●' : '○'} Bolinha '
                  '${_bolinhaLigada ? 'ligada' : 'desligada'} · '
                  '${_semaforoLigado ? '●' : '○'} Semáforo '
                  '${_semaforoLigado ? 'ligado' : 'desligado'}',
              icone: Icons.traffic_outlined,
              subtitulo: !_monitoramentoLigado
                  ? 'Pausados enquanto o monitoramento estiver '
                        'desligado: nada aparece na tela nem na '
                        'gaveta. Suas escolhas ficam guardadas e '
                        'voltam ao religar.'
                  : 'Opcionais, desligados até você ligar. A '
                        'bolinha fica por cima dos outros apps; o '
                        'semáforo diz se a corrida vale a pena '
                        'antes de aceitar.',
              filhos: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Bolinha flutuante'),
                  subtitle: Text(
                    _bolinhaLigada && !_bolinhaPermitida
                        ? 'Ligada, mas falta liberar no Android. '
                              'Toque em "Liberar no Android" aqui '
                              'embaixo.'
                        : 'Um botão redondo por cima da Uber/99. '
                              'Toque abre o Controle, arrastar muda '
                              'de lugar. Não atrapalha os toques '
                              'fora dela.',
                  ),
                  value: _bolinhaLigada,
                  onChanged: _alternarBolinha,
                ),
                if (_bolinhaLigada && !_bolinhaPermitida) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.open_in_new_outlined),
                      label: const Text('Liberar no Android'),
                      onPressed: () async {
                        await ServicoBolinha().pedirPermissao();
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                const Divider(),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Semáforo de corrida'),
                  subtitle: Text(
                    textoSemaforoConta(
                      bolinhaLigada: _bolinhaLigada,
                      bolinhaPermitida: _bolinhaPermitida,
                      temConfigSalva: _temConfigSalva,
                    ),
                  ),
                  value: _semaforoLigado,
                  onChanged: _alternarSemaforo,
                ),
                if (avisoSemaforoSemLeitura(
                      semaforoLigado: _semaforoLigado,
                      monitoramentoLigado: _monitoramentoLigado,
                      leituraAtiva: _leituraAtiva,
                    ) !=
                    null) ...[
                  const SizedBox(height: 8),
                  Text(
                    avisoSemaforoSemLeitura(
                      semaforoLigado: _semaforoLigado,
                      monitoramentoLigado: _monitoramentoLigado,
                      leituraAtiva: _leituraAtiva,
                    )!,
                    style: tema.textTheme.bodyMedium?.copyWith(
                      color: tema.colorScheme.error,
                    ),
                  ),
                ],
                if (!_temConfigSalva) ...[
                  const SizedBox(height: 8),
                  Text(
                    '⚠ Você ainda não configurou o custo do seu '
                    'carro. Sem ele, o semáforo não mostra sinal. '
                    'Configure na tela inicial e volte aqui.',
                    style: tema.textTheme.bodyMedium?.copyWith(
                      color: tema.colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'Quanto precisa sobrar por km, já descontado '
                  'o ${rotuloCustoSemaforo(temConfigSalva: _temConfigSalva, custoFormatado: brl(_custoTotalKm))}:',
                  style: tema.textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                campo(
                  '🟢 Verde a partir de (R\$/km que sobra)',
                  _limiarVerde,
                  hint: 'Ex.: 2,00',
                  enabled: _temConfigSalva,
                ),
                campo(
                  '🟡 Amarelo a partir de (R\$/km que sobra)',
                  _limiarAmarelo,
                  hint: 'Ex.: 1,40',
                  enabled: _temConfigSalva,
                ),
                Text(
                  'Abaixo do amarelo é 🔴 vermelho. Exemplo: '
                  'corrida de R\$ 30 em 10 km paga R\$ 3,00/km; '
                  'tirando o ${rotuloCustoSemaforo(temConfigSalva: _temConfigSalva, custoFormatado: brl(_custoTotalKm))}, '
                  'sobra ${brl(3 - _custoTotalKm)}/km.',
                  style: tema.textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  icon: const Icon(Icons.check_outlined),
                  label: const Text('Salvar valores do semáforo'),
                  onPressed: _temConfigSalva ? _salvarLimiares : null,
                ),
              ],
            ),
            const SizedBox(height: 12),
            _secaoExpansivel(
              id: 'backup',
              titulo: context.texto('conta.backup'),
              resumo: 'Exportar / importar arquivo de backup',
              icone: Icons.backup_outlined,
              subtitulo:
                  'Arquivo com lançamentos, corridas, '
                  'fechamentos e configurações. Importar mescla '
                  'sem apagar o que já existe.',
              filhos: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.upload_file_outlined),
                  label: const Text('Exportar backup'),
                  onPressed: _ocupado ? null : _exportarBackup,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Importar backup'),
                  onPressed: _ocupado ? null : _importarBackup,
                ),
              ],
            ),
            const SizedBox(height: 12),
            _secaoExpansivel(
              id: 'dados',
              titulo: context.texto('conta.dados'),
              resumo: '⚠ Limpar todos os dados',
              icone: Icons.delete_outline,
              subtitulo:
                  'Apaga lançamentos, corridas e fechamentos '
                  '(inclusive dados de teste antigos), neste aparelho '
                  'e na nuvem sincronizada. Configurações do '
                  'motorista ficam.',
              filhos: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: tema.colorScheme.error,
                    side: BorderSide(
                      color: tema.colorScheme.error.withValues(alpha: 0.45),
                    ),
                  ),
                  icon: const Icon(Icons.delete_forever_outlined),
                  label: const Text('Limpar todos os dados'),
                  onPressed: _ocupado ? null : _limparDados,
                ),
              ],
            ),
            if (_ocupado) ...[
              const SizedBox(height: 20),
              const Center(child: CircularProgressIndicator()),
            ],
          ],
        ),
    );
    if (widget.comoAba) return conteudo;
    return Scaffold(
      appBar: AppBar(title: Text(context.texto('conta.titulo'))),
      body: conteudo,
    );
  }
}
