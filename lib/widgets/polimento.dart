import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Polimento visual (v32, desacelerado na v33 a pedido do
/// Marcus — "estão rápidas e quase não dá pra notar"): só framework,
/// sem biblioteca nova. Tudo respeita o "reduzir animações" do
/// sistema (MediaQuery.disableAnimations) e nenhuma animação é
/// infinita em tela parada — a única repetição é o pulso do
/// esqueleto enquanto carrega e o anel do microfone ouvindo.

bool reduzirAnimacoes(BuildContext context) =>
    MediaQuery.maybeOf(context)?.disableAnimations ?? false;

/// Limite físico inferior do conteúdo (v58, pedido do Marcus
/// 25/12: "essa barra na parte de baixo... ela não deveria ser
/// um limite?"). Com targetSdk 35 o Android desenha edge-to-edge:
/// tela empilhada sem barra própria (Conta) rolava por trás da
/// barra de navegação do sistema. Este wrapper encerra a área
/// rolável acima dela — o conteúdo para na barra, não passa
/// atrás. Nas abas, quem faz esse papel é o `bottomNavigationBar`
/// do Scaffold principal (o corpo já nasce acima dele); no
/// onboarding, o SafeArea completo. Teclado aberto: o Scaffold
/// encolhe o corpo e o inset inferior some, sem espaço dobrado.
class LimiteInferior extends StatelessWidget {
  final Widget child;
  const LimiteInferior({super.key, required this.child});

  @override
  Widget build(BuildContext context) =>
      SafeArea(top: false, left: false, right: false, child: child);
}

/// Inset inferior do sistema (barra de navegação do Android:
/// voltar/início/visão geral) ou do teclado, o maior dos
/// dois. Fonte única para nenhuma superfície ficar atrás da
/// barra — pedido do Marcus repetido em 28/12 08:12: "nada
/// ficasse atrás da barra de navegação".
double insetInferiorSistema(BuildContext context) {
  final mq = MediaQuery.of(context);
  return math.max(mq.viewPadding.bottom, mq.viewInsets.bottom);
}

/// Folha inferior (bottom sheet) com respiro garantido
/// acima da barra de navegação do Android e do teclado.
/// Usar em TODA folha modal, em vez de padding manual por
/// tela — foi o padding só-de-teclado do detalhe da corrida
/// que deixou os botões atrás das teclas do sistema.
class FolhaInferiorSegura extends StatelessWidget {
  final Widget child;
  final double respiro;
  const FolhaInferiorSegura({
    super.key,
    required this.child,
    this.respiro = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        respiro,
        respiro,
        respiro,
        respiro + insetInferiorSistema(context),
      ),
      child: child,
    );
  }
}

/// Aviso (SnackBar) flutuante com margem inferior que soma
/// o inset do sistema: nunca atrás da barra de navegação do
/// Android, nem em tela empilhada sem barra própria. Todo
/// aviso do app passa por aqui.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> mostrarAvisoSeguro(
  BuildContext context,
  SnackBar aviso,
) => mostrarAvisoSeguroCom(
  ScaffoldMessenger.of(context),
  MediaQuery.of(context).viewPadding.bottom,
  aviso,
);

/// Variante para quem capturou o messenger antes de fechar
/// uma folha (contexto já desmontado): inset capturado junto.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> mostrarAvisoSeguroCom(
  ScaffoldMessengerState messenger,
  double insetInferior,
  SnackBar aviso,
) {
  final margem = (aviso.margin ?? const EdgeInsets.fromLTRB(16, 0, 16, 16))
      .resolve(TextDirection.ltr);
  final seguro = SnackBar(
    content: aviso.content,
    action: aviso.action,
    duration: aviso.duration,
    behavior: SnackBarBehavior.floating,
    margin: EdgeInsets.fromLTRB(
      margem.left,
      margem.top,
      margem.right,
      margem.bottom + insetInferior,
    ),
    backgroundColor: aviso.backgroundColor,
    shape: aviso.shape,
    elevation: aviso.elevation,
    padding: aviso.padding,
    width: aviso.width,
    dismissDirection: aviso.dismissDirection,
    onVisible: aviso.onVisible,
    showCloseIcon: aviso.showCloseIcon,
    closeIconColor: aviso.closeIconColor,
  );
  return messenger.showSnackBar(seguro);
}

/// Entrada suave de card/seção: fade + subida leve, escalonada
/// pelo [indice] (0, 1, 2...). Duração apreciável (650ms +
/// 90ms por índice, teto ~920ms) sem virar espera para ler.
class EntradaSuave extends StatefulWidget {
  final int indice;
  final Widget child;
  const EntradaSuave({super.key, this.indice = 0, required this.child});

  @override
  State<EntradaSuave> createState() => _EntradaSuaveState();
}

class _EntradaSuaveState extends State<EntradaSuave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controle;
  Timer? _espera;

  @override
  void initState() {
    super.initState();
    _controle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    final atraso = Duration(milliseconds: math.min(widget.indice, 3) * 90);
    _espera = Timer(atraso, () {
      if (mounted) _controle.forward();
    });
  }

  @override
  void dispose() {
    _espera?.cancel();
    _controle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduzirAnimacoes(context)) return widget.child;
    final curva = CurvedAnimation(
      parent: _controle,
      curve: Curves.easeOutCubic,
    );
    return FadeTransition(
      opacity: curva,
      child: AnimatedBuilder(
        animation: curva,
        builder: (context, filho) => Transform.translate(
          offset: Offset(0, 14 * (1 - curva.value)),
          child: filho,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Transição curta ao trocar de aba, sem destruir o estado da
/// aba (o IndexedStack continua guardando formulário/filtros):
/// quando a aba vira ativa, fade + subida leve uma vez. A aba
/// inicial (Lançamentos) usa [animada] = false: o número
/// crítico ("quanto fiz, quanto falta") tem que estar legível
/// na hora entre corridas, sem fade — animação bonita fica nas
/// telas secundárias.
class AbaAnimada extends StatefulWidget {
  final bool ativa;
  final bool animada;
  final Widget child;
  const AbaAnimada({
    super.key,
    required this.ativa,
    this.animada = true,
    required this.child,
  });

  @override
  State<AbaAnimada> createState() => _AbaAnimadaState();
}

class _AbaAnimadaState extends State<AbaAnimada>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controle;

  @override
  void initState() {
    super.initState();
    _controle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
      value: widget.ativa ? 0 : 1,
    );
    if (widget.ativa && widget.animada) _controle.forward();
  }

  @override
  void didUpdateWidget(AbaAnimada antiga) {
    super.didUpdateWidget(antiga);
    if (widget.animada && widget.ativa && !antiga.ativa) {
      _controle.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animada || reduzirAnimacoes(context)) return widget.child;
    final curva = CurvedAnimation(
      parent: _controle,
      curve: Curves.easeOutCubic,
    );
    return FadeTransition(
      opacity: curva,
      child: AnimatedBuilder(
        animation: curva,
        builder: (context, filho) => Transform.translate(
          offset: Offset(0, 10 * (1 - curva.value)),
          child: filho,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Número com contagem apreciável ao abrir/atualizar, só em
/// telas secundárias (preço final do Orçamento, KPIs de
/// Relatórios). O número crítico da home NÃO usa isto: lá o
/// valor aparece direto, sem contagem atrasando a leitura.
/// Formata com o mesmo formatador do restante do app; sem
/// animação se o sistema pede redução.
class NumeroAnimado extends StatelessWidget {
  final double valor;
  final String Function(double) formatar;
  final TextStyle? style;
  final int maxLines;
  const NumeroAnimado({
    super.key,
    required this.valor,
    required this.formatar,
    this.style,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    if (reduzirAnimacoes(context)) {
      return Text(
        formatar(valor),
        style: style,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
      );
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: valor),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(
        formatar(v),
        style: style,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// Barra de progresso (meta, ponto de equilíbrio, custos) que
/// anima até a fração em vez de pular direto para o valor.
class BarraProgressoAnimada extends StatelessWidget {
  final double fracao;
  final Color cor;
  final Color fundo;
  final double altura;
  const BarraProgressoAnimada({
    super.key,
    required this.fracao,
    required this.cor,
    required this.fundo,
    this.altura = 12,
  });

  @override
  Widget build(BuildContext context) {
    final alvo = fracao.clamp(0.0, 1.0);
    Widget barra(double v) => ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: LinearProgressIndicator(
        value: v,
        minHeight: altura,
        color: cor,
        backgroundColor: fundo,
      ),
    );
    if (reduzirAnimacoes(context)) return barra(alvo);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: alvo),
      duration: const Duration(milliseconds: 1200),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => barra(v),
    );
  }
}

/// Logo oficial desenhada em vetor (mesma geometria do
/// assets/logo.svg: círculo + gráfico subindo + ponta de seta,
/// verde #18D6B0). Parada, é a logo completa. Na splash (v35)
/// cada traço tem o seu tempo: [circulo], [grafico] e [seta]
/// são progressos 0..1 independentes; [viagem] é o ponto de
/// luz percorrendo o gráfico (0..1 ao longo da linha, null =
/// sem viagem) e [brilhoPonta] é o clarão na ponta da seta
/// (0..1, cresce e apaga). Sem os tempos, [progresso] desenha
/// tudo junto como antes.
class LogoMarca extends StatelessWidget {
  final double tamanho;
  final double progresso;
  final double? circulo;
  final double? grafico;
  final double? seta;
  final double? viagem;
  final double brilhoPonta;
  const LogoMarca({
    super.key,
    this.tamanho = 120,
    this.progresso = 1,
    this.circulo,
    this.grafico,
    this.seta,
    this.viagem,
    this.brilhoPonta = 0,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(tamanho),
      painter: _LogoPainter(
        progresso: progresso.clamp(0.0, 1.0),
        circulo: circulo?.clamp(0.0, 1.0),
        grafico: grafico?.clamp(0.0, 1.0),
        seta: seta?.clamp(0.0, 1.0),
        viagem: viagem?.clamp(0.0, 1.0),
        brilhoPonta: brilhoPonta.clamp(0.0, 1.0),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  final double progresso;
  final double? circulo;
  final double? grafico;
  final double? seta;
  final double? viagem;
  final double brilhoPonta;
  const _LogoPainter({
    required this.progresso,
    this.circulo,
    this.grafico,
    this.seta,
    this.viagem,
    this.brilhoPonta = 0,
  });

  static const _verde = Color(0xFF18D6B0);

  static double _trecho(double p, double inicio, double fim) =>
      ((p - inicio) / (fim - inicio)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final escala = size.width / 512;
    Offset ponto(double x, double y) => Offset(x * escala, y * escala);
    Paint tinta(double largura, {double alfa = 1}) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = largura * escala
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = _verde.withValues(alpha: alfa);

    // Círculo (centro 230,282, raio 126 no viewBox 512).
    final pCirculo = circulo ?? _trecho(progresso, 0, 0.45);
    if (pCirculo > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: ponto(230, 282), radius: 126 * escala),
        -math.pi / 2,
        2 * math.pi * pCirculo,
        false,
        tinta(25),
      );
    }

    // Gráfico: M132 352 L222 260 l54 50 L422 152.
    final caminhoGrafico = Path()
      ..moveTo(ponto(132, 352).dx, ponto(132, 352).dy)
      ..lineTo(ponto(222, 260).dx, ponto(222, 260).dy)
      ..lineTo(ponto(276, 310).dx, ponto(276, 310).dy)
      ..lineTo(ponto(422, 152).dx, ponto(422, 152).dy);
    final pGrafico = grafico ?? _trecho(progresso, 0.22, 0.78);
    if (pGrafico > 0) {
      for (final metrica in caminhoGrafico.computeMetrics()) {
        canvas.drawPath(
          metrica.extractPath(0, metrica.length * pGrafico),
          tinta(28),
        );
      }
    }

    // Movimento de crescimento: ponto de luz percorre o gráfico
    // já desenhado, deixando o trecho percorrido mais aceso.
    final pViagem = viagem;
    if (pViagem != null && pViagem > 0) {
      for (final metrica in caminhoGrafico.computeMetrics()) {
        final distancia = metrica.length * pViagem;
        canvas.drawPath(
          metrica.extractPath(0, distancia),
          tinta(28, alfa: 0.55)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 10 * escala),
        );
        final posicao = metrica.getTangentForOffset(distancia)?.position;
        if (posicao != null) {
          canvas.drawCircle(
            posicao,
            30 * escala,
            Paint()
              ..color = _verde.withValues(alpha: 0.35)
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, 18 * escala),
          );
          canvas.drawCircle(
            posicao,
            13 * escala,
            Paint()..color = const Color(0xFFE8FFF8),
          );
        }
      }
    }

    // Ponta da seta: m365 151 l62-17 l-17 62.
    final pSeta = seta ?? _trecho(progresso, 0.72, 1);
    if (pSeta > 0) {
      final caminho = Path()
        ..moveTo(ponto(365, 151).dx, ponto(365, 151).dy)
        ..lineTo(ponto(427, 134).dx, ponto(427, 134).dy)
        ..lineTo(ponto(410, 196).dx, ponto(410, 196).dy);
      for (final metrica in caminho.computeMetrics()) {
        canvas.drawPath(
          metrica.extractPath(0, metrica.length * pSeta),
          tinta(27),
        );
      }
    }

    // Clarão na ponta: nasce pequeno e forte, expande apagando.
    if (brilhoPonta > 0) {
      final centro = ponto(422, 146);
      final raio = (16 + 64 * brilhoPonta) * escala;
      canvas.drawCircle(
        centro,
        raio,
        Paint()
          ..color = _verde.withValues(alpha: 0.5 * (1 - brilhoPonta))
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 22 * escala),
      );
      canvas.drawCircle(
        centro,
        12 * escala,
        Paint()
          ..color = const Color(0xFFE8FFF8).withValues(alpha: 1 - brilhoPonta),
      );
    }
  }

  @override
  bool shouldRepaint(_LogoPainter antigo) =>
      antigo.progresso != progresso ||
      antigo.circulo != circulo ||
      antigo.grafico != grafico ||
      antigo.seta != seta ||
      antigo.viagem != viagem ||
      antigo.brilhoPonta != brilhoPonta;
}

/// Tempos da coreografia de entrada (v35), em milissegundos
/// desde a abertura fria. Quatro tempos em 2,05s de animação
/// + 400ms de fade para a home (2,45s no total):
/// 1. Surgimento (0–350): tela preta, ponto verde com brilho.
/// 2. Construção (300–1150): círculo se desenha, depois a
///    linha do gráfico.
/// 3. Crescimento (1100–1850): ponto de luz percorre o
///    gráfico, a seta se forma e dispara o clarão na ponta.
/// 4. Assinatura (1500–2050): "CONTROLE FINANCEIRO" e depois
///    "Controle Diário", pausa curta e fade para o app.
class TemposSplash {
  static const total = Duration(milliseconds: 2050);
  static const pontoApareceFim = 220;
  static const pontoSomeInicio = 380;
  static const pontoSomeFim = 700;
  static const circuloInicio = 300;
  static const circuloFim = 820;
  static const graficoInicio = 720;
  static const graficoFim = 1150;
  static const viagemInicio = 1100;
  static const viagemFim = 1480;
  static const setaInicio = 1400;
  static const setaFim = 1620;
  static const brilhoInicio = 1500;
  static const brilhoFim = 1880;
  static const kickerInicio = 1520;
  static const kickerFim = 1780;
  static const nomeInicio = 1660;
  static const nomeFim = 1960;
}

/// Splash de entrada em quatro tempos (coreografia aprovada
/// pelo Marcus, 24/12): ponto verde na tela preta, círculo e
/// gráfico se desenhando, seta percorrendo com clarão na
/// ponta e assinatura. Fundo da marca (#0F1115) nos dois
/// temas — é a tela da marca, a home respeita o tema depois.
/// Só na abertura fria; toque na tela pula direto para a
/// home; com redução de animações do sistema, mostra o estado
/// final e sai de imediato.
class TelaSplash extends StatefulWidget {
  final VoidCallback aoTerminar;

  /// Adaptação sem clarão (sensibilidade à luz): sem o clarão
  /// da ponta da seta e com brilhos bem mais discretos.
  final bool semClarao;
  const TelaSplash({
    super.key,
    required this.aoTerminar,
    this.semClarao = false,
  });

  @override
  State<TelaSplash> createState() => _TelaSplashState();
}

class _TelaSplashState extends State<TelaSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controle;
  bool _avisou = false;

  void _terminar() {
    if (_avisou) return;
    _avisou = true;
    widget.aoTerminar();
  }

  /// Toque pula a entrada: para a animação e avisa já — quem
  /// abre o app toda hora não fica preso na splash.
  void _pular() {
    if (_avisou) return;
    _controle.stop();
    _terminar();
  }

  @override
  void initState() {
    super.initState();
    _controle = AnimationController(vsync: this, duration: TemposSplash.total);
    _controle.addStatusListener((status) {
      if (status == AnimationStatus.completed) _terminar();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (reduzirAnimacoes(context)) {
        _controle.value = 1;
        _terminar();
      } else {
        _controle.forward();
      }
    });
  }

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  /// Progresso 0..1 de um trecho da coreografia, em ms.
  static double _trecho(double ms, int inicio, int fim) =>
      ((ms - inicio) / (fim - inicio)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF0F1115),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _pular,
        child: AnimatedBuilder(
          animation: _controle,
          builder: (context, _) {
            final ms = _controle.value * TemposSplash.total.inMilliseconds;
            // 1. Surgimento: ponto nasce com brilho e some
            // enquanto o círculo toma o lugar dele.
            final pPontoSurge = Curves.easeOutCubic.transform(
              _trecho(ms, 0, TemposSplash.pontoApareceFim),
            );
            final pPontoSome = _trecho(
              ms,
              TemposSplash.pontoSomeInicio,
              TemposSplash.pontoSomeFim,
            );
            final opacidadePonto = pPontoSurge * (1 - pPontoSome);
            // 2. Construção da marca.
            final pCirculo = Curves.easeInOutCubic.transform(
              _trecho(ms, TemposSplash.circuloInicio, TemposSplash.circuloFim),
            );
            final pGrafico = Curves.easeInOutCubic.transform(
              _trecho(ms, TemposSplash.graficoInicio, TemposSplash.graficoFim),
            );
            // 3. Movimento de crescimento.
            final pViagem = ms < TemposSplash.viagemInicio
                ? null
                : Curves.easeInOutCubic.transform(
                    _trecho(
                      ms,
                      TemposSplash.viagemInicio,
                      TemposSplash.viagemFim,
                    ),
                  );
            final pSeta = Curves.easeOutCubic.transform(
              _trecho(ms, TemposSplash.setaInicio, TemposSplash.setaFim),
            );
            final pBrilho = _trecho(
              ms,
              TemposSplash.brilhoInicio,
              TemposSplash.brilhoFim,
            );
            // 4. Assinatura: kicker primeiro, nome depois.
            final pKicker = Curves.easeOutCubic.transform(
              _trecho(ms, TemposSplash.kickerInicio, TemposSplash.kickerFim),
            );
            final pNome = Curves.easeOutCubic.transform(
              _trecho(ms, TemposSplash.nomeInicio, TemposSplash.nomeFim),
            );
            return LayoutBuilder(
              builder: (context, constraints) {
                // v36: logo maior a pedido do Marcus (200→280dp,
                // 1,4x), com teto pela tela para não estourar em
                // aparelho menor nem espremer a assinatura.
                final largura = constraints.maxWidth.isFinite
                    ? constraints.maxWidth
                    : 360.0;
                final altura = constraints.maxHeight.isFinite
                    ? constraints.maxHeight
                    : 640.0;
                final tamanhoLogo = math
                    .min(280.0, math.min(largura * 0.78, altura * 0.44))
                    .clamp(160.0, 280.0);
                final escalaLogo = tamanhoLogo / 200;
                return Stack(
                  children: [
                    // Brilho ambiente atrás da marca, acende com o
                    // ponto e fica discreto até o fim.
                    Center(
                      child: Container(
                        width: tamanhoLogo * 1.8,
                        height: tamanhoLogo * 1.8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              const Color(0xFF18D6B0).withValues(
                                alpha: (widget.semClarao
                                    ? 0.02
                                    : 0.05 + 0.11 * pPontoSurge),
                              ),
                              const Color(0xFF18D6B0).withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: tamanhoLogo,
                            height: tamanhoLogo,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                LogoMarca(
                                  key: const ValueKey('splash-logo'),
                                  tamanho: tamanhoLogo,
                                  circulo: pCirculo,
                                  grafico: pGrafico,
                                  seta: pSeta,
                                  viagem: pViagem,
                                  brilhoPonta: widget.semClarao ? 0 : pBrilho,
                                ),
                                if (opacidadePonto > 0)
                                  Opacity(
                                    key: const ValueKey('splash-ponto'),
                                    opacity: opacidadePonto,
                                    child: Transform.scale(
                                      scale: 0.4 + 0.6 * pPontoSurge,
                                      child: Container(
                                        width: 16 * escalaLogo,
                                        height: 16 * escalaLogo,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: const Color(0xFF18D6B0),
                                          boxShadow: [
                                            BoxShadow(
                                              color: const Color(0xFF18D6B0)
                                                  .withValues(
                                                    alpha: widget.semClarao
                                                        ? 0.25
                                                        : 0.75,
                                                  ),
                                              blurRadius: 26 * escalaLogo,
                                              spreadRadius: 6 * escalaLogo,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 34),
                          // Altura reservada: o texto entra sem
                          // empurrar a logo para cima.
                          SizedBox(
                            width: math.min(330.0, largura - 32),
                            height: 100,
                            child: Column(
                              children: [
                                Opacity(
                                  key: const ValueKey('splash-kicker'),
                                  opacity: pKicker,
                                  child: Transform.translate(
                                    offset: Offset(0, 10 * (1 - pKicker)),
                                    child: const FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        'CONTROLE FINANCEIRO',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Color(0xFF18D6B0),
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 2.6,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Opacity(
                                  key: const ValueKey('splash-nome'),
                                  opacity: pNome,
                                  child: Transform.translate(
                                    offset: Offset(0, 14 * (1 - pNome)),
                                    child: const FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        'Controle Diário',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Color(0xFFF2F5F7),
                                          fontSize: 34,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.6,
                                        ),
                                      ),
                                    ),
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
              },
            );
          },
        ),
      ),
    );
  }
}

/// Esqueleto de carregamento: blocos no formato dos cards, com
/// pulso leve, em vez de tela vazia/texto sobreposto enquanto
/// os dados chegam. Some assim que o conteúdo entra.
class EsqueletoCarregamento extends StatefulWidget {
  const EsqueletoCarregamento({super.key});

  @override
  State<EsqueletoCarregamento> createState() => _EsqueletoCarregamentoState();
}

class _EsqueletoCarregamentoState extends State<EsqueletoCarregamento>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controle;

  @override
  void initState() {
    super.initState();
    _controle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !reduzirAnimacoes(context)) {
        _controle.repeat(reverse: true);
      }
    });
  }

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    Widget bloco(double altura, {double? largura}) => Container(
      height: altura,
      width: largura,
      decoration: BoxDecoration(
        color: tema.colorScheme.onSurfaceVariant.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
      ),
    );
    Widget cartao(List<Widget> filhos) => Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: filhos,
        ),
      ),
    );
    final conteudo = ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      physics: const NeverScrollableScrollPhysics(),
      children: [
        cartao([
          bloco(14, largura: 120),
          const SizedBox(height: 14),
          bloco(34, largura: 190),
          const SizedBox(height: 16),
          bloco(12),
          const SizedBox(height: 12),
          bloco(14, largura: 220),
        ]),
        Row(
          children: [
            Expanded(
              child: cartao([
                bloco(12, largura: 90),
                const SizedBox(height: 10),
                bloco(24, largura: 120),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: cartao([
                bloco(12, largura: 90),
                const SizedBox(height: 10),
                bloco(24, largura: 120),
              ]),
            ),
          ],
        ),
        cartao([
          bloco(16, largura: 160),
          const SizedBox(height: 14),
          bloco(12),
          const SizedBox(height: 10),
          bloco(12, largura: 240),
        ]),
      ],
    );
    if (reduzirAnimacoes(context)) return conteudo;
    return AnimatedBuilder(
      animation: _controle,
      builder: (context, filho) => Opacity(
        opacity: 0.55 + 0.45 * Curves.easeInOut.transform(_controle.value),
        child: filho,
      ),
      child: conteudo,
    );
  }
}

/// Anel pulsante atrás do microfone enquanto ouve: repete só
/// durante a escuta (feedback de estado), para ao parar e
/// respeita a redução de animações do sistema.
class PulsoOuvindo extends StatefulWidget {
  final bool ativo;
  final Color cor;
  final Widget child;
  const PulsoOuvindo({
    super.key,
    required this.ativo,
    required this.cor,
    required this.child,
  });

  @override
  State<PulsoOuvindo> createState() => _PulsoOuvindoState();
}

class _PulsoOuvindoState extends State<PulsoOuvindo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controle;

  @override
  void initState() {
    super.initState();
    _controle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sincronizar();
  }

  @override
  void didUpdateWidget(PulsoOuvindo antigo) {
    super.didUpdateWidget(antigo);
    if (widget.ativo != antigo.ativo) _sincronizar();
  }

  void _sincronizar() {
    if (widget.ativo && !reduzirAnimacoes(context)) {
      if (!_controle.isAnimating) _controle.repeat();
    } else {
      _controle.stop();
      _controle.value = 0;
    }
  }

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.ativo || reduzirAnimacoes(context)) return widget.child;
    return AnimatedBuilder(
      animation: _controle,
      builder: (context, filho) {
        final p = Curves.easeOut.transform(_controle.value);
        return Stack(
          alignment: Alignment.center,
          children: [
            Transform.scale(
              scale: 1 + 0.14 * p,
              child: Container(
                width: 204,
                height: 204,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: widget.cor.withValues(alpha: 0.45 * (1 - p)),
                    width: 2,
                  ),
                ),
              ),
            ),
            filho!,
          ],
        );
      },
      child: widget.child,
    );
  }
}

/// Rota com transição mais lenta que o padrão (300ms): 550ms
/// ida, 450ms volta — dá para notar sem virar espera.
class RotaSuave<T> extends MaterialPageRoute<T> {
  RotaSuave({required super.builder});

  @override
  Duration get transitionDuration => const Duration(milliseconds: 550);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 450);
}

/// Transição de página refinada (Conta, diálogos de rota):
/// fade + subida curta, no lugar do zoom padrão.
class TransicaoSuave extends PageTransitionsBuilder {
  const TransicaoSuave();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (reduzirAnimacoes(context)) return child;
    final curva = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curva,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.035),
          end: Offset.zero,
        ).animate(curva),
        child: child,
      ),
    );
  }
}
