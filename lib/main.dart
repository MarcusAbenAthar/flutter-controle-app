import 'package:flutter/material.dart';

import 'dart:async';

import 'screens/tela_conta.dart';
import 'widgets/polimento.dart';
import 'widgets/temas.dart';
import 'widgets/adaptacoes.dart';
import 'screens/tela_onboarding.dart';
import 'screens/tela_dirigindo.dart';
import 'screens/tela_corridas.dart';
import 'screens/telas.dart';
import 'services/atualizacao.dart';
import 'services/changelog.dart';
import 'widgets/changelog_dialog.dart';
import 'services/firebase_repository.dart';
import 'services/leitura_corrida.dart';
import 'services/bolinha.dart';
import 'services/lembrete.dart';
import 'services/preferencias.dart';
import 'services/repository.dart';
import 'services/textos.dart';
import 'dart:convert';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // v56 desempenho: leituras de abertura em paralelo — antes
  // eram 4 esperas em fila antes da primeira tela (splash
  // aprovada continua; nada pode travar depois dela).
  // criarRepository nunca lança: sem Firebase/rede, volta o
  // local puro.
  final prefs = Preferencias();
  final abertura = await Future.wait<Object?>([
    criarRepository(),
    prefs.temaModo(),
    prefs.temaPaleta(),
    prefs.adaptacoes(),
    prefs.textosCache(),
  ]);
  final repo = abertura[0] as ControleRepository;
  final modo = abertura[1] as String;
  final paleta = PaletaTema.de(abertura[2] as String);
  final adaptacoes = Adaptacoes.deJson(abertura[3] as String?);
  // Textos: abre com padrões + cache local; o documento remoto do
  // Firestore (se existir) atualiza em segundo plano, sem segurar
  // a abertura nem quebrar nada se não existir/for negado.
  var textosIniciais = TextosApp.padrao;
  try {
    final cache = abertura[4] as String?;
    if (cache != null && cache.isNotEmpty) {
      textosIniciais = TextosApp.mesclar(
        jsonDecode(cache) as Map<String, dynamic>,
      );
    }
  } catch (_) {
    textosIniciais = TextosApp.padrao;
  }
  final textos = ValueNotifier<TextosApp>(textosIniciais);
  runApp(
    ControleApp(
      repo: repo,
      temaInicial: temaModoDe(modo),
      paletaInicial: paleta,
      adaptacoesIniciais: adaptacoes,
      textos: textos,
    ),
  );
  // Bolinha opcional: volta se estava ligada e permitida
  // (sem foreground service, ela morre com o processo).
  unawaited(ServicoBolinha().sincronizar());
  buscarTextosRemotos().then((remoto) async {
    if (remoto == null) return;
    final novos = TextosApp.mesclar(remoto);
    textos.value = novos;
    await Preferencias().salvarTextosCache(jsonEncode(novos.diferencas));
  });
}

/// Modos de tema (v36): claro, escuro e automático.
/// ThemeMode.system aqui significa AUTOMÁTICO por horário —
/// claro das 06h às 18h, escuro à noite — e não mais o tema
/// do sistema. 'sistema' gravado por versões antigas migra
/// para automático.
ThemeMode temaModoDe(String modo) => switch (modo) {
  'claro' => ThemeMode.light,
  'escuro' => ThemeMode.dark,
  _ => ThemeMode.system,
};

String temaModoNome(ThemeMode modo) => switch (modo) {
  ThemeMode.light => 'claro',
  ThemeMode.dark => 'escuro',
  ThemeMode.system => 'automatico',
};

/// Corte do automático: 06h–18h claro, resto escuro.
ThemeMode temaAutomaticoParaHora(int hora) =>
    (hora >= 6 && hora < 18) ? ThemeMode.light : ThemeMode.dark;

/// Tema que vale agora: manual manda; automático segue o relógio.
ThemeMode temaEfetivo(ThemeMode modo, DateTime agora) =>
    modo == ThemeMode.system ? temaAutomaticoParaHora(agora.hour) : modo;

/// Temas do app (v13): escuro na paleta da marca do controle-app
/// web (fundo #0F1115, verde-água #18D6B0 do ícone/logo) e claro
/// limpo com o mesmo verde-água escurecido (#0A7A63) para manter
/// contraste de texto/botão acima de 4.5:1 no branco. Todas as
/// telas herdam daqui — cor solta por tela só em gráfico/perigo.
ThemeData temaControle(
  Brightness brilho, [
  PaletaTema paleta = PaletaTema.padrao,
  Adaptacoes adaptacoes = const Adaptacoes(),
]) {
  final escuro = brilho == Brightness.dark;
  final c = coresDaPaleta(paleta, escuro);
  final fundo = c.fundo;
  final superficie = c.superficie;
  final superficieAlta = c.superficieAlta;
  final primario = c.primario;
  final sobrePrimario = c.sobrePrimario;
  final texto = c.texto;
  final textoSuave = c.textoSuave;
  final borda = c.borda;
  final esquema = ColorScheme.fromSeed(seedColor: primario, brightness: brilho)
      .copyWith(
        primary: primario,
        onPrimary: sobrePrimario,
        primaryContainer: c.primarioContainer,
        onPrimaryContainer: c.sobrePrimarioContainer,
        surface: superficie,
        onSurface: texto,
        onSurfaceVariant: textoSuave,
        outline: borda,
        outlineVariant: borda,
        error: c.erro,
      );
  final base = ThemeData(
    brightness: brilho,
    useMaterial3: true,
    fontFamily: 'Roboto',
  );
  TextStyle titulo(double tamanho, FontWeight peso) => TextStyle(
    fontSize: tamanho,
    fontWeight: peso,
    letterSpacing: -0.4,
    color: texto,
  );
  return base.copyWith(
    colorScheme: esquema,
    scaffoldBackgroundColor: fundo,
    appBarTheme: AppBarTheme(
      backgroundColor: fundo,
      foregroundColor: texto,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: titulo(20, FontWeight.w800),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: TransicaoSuave(),
        TargetPlatform.iOS: TransicaoSuave(),
      },
    ),
    cardTheme: CardThemeData(
      color: superficie,
      elevation: escuro ? 0 : 1,
      shadowColor: primario.withValues(alpha: 0.10),
      surfaceTintColor: Colors.transparent,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: borda),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: superficie,
      labelStyle: TextStyle(color: textoSuave, fontWeight: FontWeight.w500),
      hintStyle: TextStyle(color: textoSuave.withValues(alpha: 0.65)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: borda),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: borda),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: primario, width: 1.8),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primario,
        foregroundColor: sobrePrimario,
        elevation: 0,
        minimumSize: Size(0, adaptacoes.botoesGrandes ? 68 : 54),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: texto,
        minimumSize: Size(0, adaptacoes.botoesGrandes ? 68 : 54),
        side: BorderSide(color: borda),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: primario),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: superficie,
      indicatorColor: primario.withValues(alpha: escuro ? 0.20 : 0.14),
      height: 70,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (estados) => TextStyle(
          fontSize: 12,
          fontWeight: estados.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: estados.contains(WidgetState.selected) ? texto : textoSuave,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (estados) => IconThemeData(
          color: estados.contains(WidgetState.selected) ? primario : textoSuave,
        ),
      ),
    ),
    dividerTheme: DividerThemeData(color: borda, thickness: 1, space: 1),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      titleTextStyle: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: texto,
      ),
      subtitleTextStyle: TextStyle(fontSize: 13, color: textoSuave),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: superficie,
        selectedBackgroundColor: primario.withValues(
          alpha: escuro ? 0.22 : 0.14,
        ),
        selectedForegroundColor: texto,
        foregroundColor: textoSuave,
        side: BorderSide(color: borda),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: superficieAlta,
      contentTextStyle: TextStyle(color: texto),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: superficie,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (estados) =>
            estados.contains(WidgetState.selected) ? sobrePrimario : textoSuave,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (estados) => estados.contains(WidgetState.selected) ? primario : borda,
      ),
    ),
    extensions: [CoresControle.de(c)],
    chipTheme: ChipThemeData(
      padding: adaptacoes.botoesGrandes
          ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12)
          : null,
    ),
    textTheme: base.textTheme
        .apply(fontFamily: 'Roboto')
        .copyWith(
          headlineSmall: titulo(24, FontWeight.w800),
          titleLarge: titulo(20, FontWeight.w800),
          titleMedium: titulo(16.5, FontWeight.w700),
          bodyLarge: TextStyle(
            fontSize: 16,
            color: texto,
            letterSpacing: adaptacoes.fonteLimpa ? 0.5 : null,
            wordSpacing: adaptacoes.fonteLimpa ? 1.6 : null,
            height: adaptacoes.fonteLimpa ? 1.55 : null,
          ),
          bodyMedium: TextStyle(
            fontSize: 14.5,
            color: texto,
            height: adaptacoes.fonteLimpa ? 1.6 : 1.35,
            letterSpacing: adaptacoes.fonteLimpa ? 0.5 : null,
            wordSpacing: adaptacoes.fonteLimpa ? 1.6 : null,
          ),
          bodySmall: TextStyle(
            fontSize: 12.5,
            color: textoSuave,
            height: adaptacoes.fonteLimpa ? 1.6 : 1.35,
            letterSpacing: adaptacoes.fonteLimpa ? 0.4 : null,
            wordSpacing: adaptacoes.fonteLimpa ? 1.4 : null,
          ),
          labelSmall: TextStyle(
            fontSize: 10.5,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w700,
            color: textoSuave,
          ),
        ),
  );
}

/// Marca do controle-app (mesma arte do ícone do web, em
/// assets/logo_marca.png) + nome, como no cabeçalho do site:
/// kicker "CONTROLE FINANCEIRO" e título "Controle Diário".
class CabecalhoMarca extends StatelessWidget {
  const CabecalhoMarca({super.key});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 46,
          height: 46,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: const Color(0xFF0F1115),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: tema.colorScheme.primary.withValues(alpha: 0.35),
            ),
          ),
          child: const LogoMarca(tamanho: 36),
        ),
        const SizedBox(width: 12),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.texto('app.kicker'),
              style: tema.textTheme.labelSmall?.copyWith(
                color: tema.colorScheme.primary,
                fontSize: 9.5,
              ),
            ),
            Text(context.texto('app.nome'), style: tema.textTheme.titleLarge),
          ],
        ),
      ],
    );
  }
}

class ControleApp extends StatefulWidget {
  final ControleRepository repo;
  final ThemeMode temaInicial;
  final PaletaTema paletaInicial;
  final Adaptacoes adaptacoesIniciais;
  final ValueNotifier<TextosApp>? textos;
  const ControleApp({
    super.key,
    required this.repo,
    this.temaInicial = ThemeMode.system,
    this.paletaInicial = PaletaTema.padrao,
    this.adaptacoesIniciais = const Adaptacoes(),
    this.textos,
  });

  @override
  State<ControleApp> createState() => _ControleAppState();
}

class _ControleAppState extends State<ControleApp> {
  late final temaModo = ValueNotifier<ThemeMode>(widget.temaInicial);
  late final temaPaleta = ValueNotifier<PaletaTema>(widget.paletaInicial);
  late final adaptacoes = ValueNotifier<Adaptacoes>(widget.adaptacoesIniciais);
  Timer? _relogioTema;

  @override
  void initState() {
    super.initState();
    // Automático troca sozinho nos cortes 06h/18h mesmo com o
    // app aberto: relógio leve de 30s só reavalia o tema.
    // v56 desempenho: só reconstrói se o tema efetivo virar
    // (06h/18h). Antes, setState na raiz a cada 30 s reconstruía
    // o app inteiro — engasgo periódico digitando/rolando.
    var ultimoEfetivo = temaEfetivo(temaModo.value, DateTime.now());
    _relogioTema = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted || temaModo.value != ThemeMode.system) return;
      final efetivo = temaEfetivo(temaModo.value, DateTime.now());
      if (efetivo != ultimoEfetivo) {
        ultimoEfetivo = efetivo;
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _relogioTema?.cancel();
    temaModo.dispose();
    temaPaleta.dispose();
    adaptacoes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Adaptacoes>(
      valueListenable: adaptacoes,
      builder: (context, ad, _) => ValueListenableBuilder<PaletaTema>(
        valueListenable: temaPaleta,
        builder: (context, paleta, _) => ValueListenableBuilder<ThemeMode>(
          valueListenable: temaModo,
          builder: (context, modo, _) => ValueListenableBuilder<TextosApp>(
            valueListenable:
                widget.textos ?? ValueNotifier<TextosApp>(TextosApp.padrao),
            builder: (context, textos, _) => TextosScope(
              textos: textos,
              child: MaterialApp(
                title: 'Controle Diário',
                debugShowCheckedModeBanner: false,
                theme: temaControle(Brightness.light, paleta, ad),
                darkTheme: temaControle(Brightness.dark, paleta, ad),
                themeMode: temaEfetivo(modo, DateTime.now()),
                builder: (context, child) {
                  final mq = MediaQuery.of(context);
                  return AdaptacoesScope(
                    adaptacoes: ad,
                    notifier: adaptacoes,
                    child: MediaQuery(
                      data: mq.copyWith(
                        textScaler: ad.fonteMaior
                            ? TextScaler.linear(
                                mq.textScaler.scale(1) * ad.escalaFonte,
                              )
                            : mq.textScaler,
                      ),
                      child: child ?? const SizedBox(),
                    ),
                  );
                },
                home: HomePage(
                  repo: widget.repo,
                  temaModo: temaModo,
                  temaPaleta: temaPaleta,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  final ControleRepository repo;
  final ValueNotifier<ThemeMode> temaModo;
  final ValueNotifier<PaletaTema> temaPaleta;
  const HomePage({
    super.key,
    required this.repo,
    required this.temaModo,
    required this.temaPaleta,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  ControleRepository get repo => widget.repo;
  int aba = 0;
  // v56 desempenho: só a aba inicial nasce na abertura; as
  // outras são construídas no primeiro toque (ou aquecidas
  // depois da splash, uma a uma) e ficam vivas no
  // IndexedStack como antes. Antes as 4 telas — com suas
  // consultas — nasciam juntas atrás da splash.
  final _abasNascidas = <int>{0};

  void _irParaAba(int i) {
    setState(() {
      aba = i;
      _abasNascidas.add(i);
    });
  }

  void _aquecerAbas() {
    // Uma por vez, fora do caminho da abertura: quando ele
    // tocar, a aba já existe; se tocar antes, nasce na hora.
    for (var i = 1; i < 5; i++) {
      Future<void>.delayed(Duration(milliseconds: 350 * i), () {
        if (mounted && !_abasNascidas.contains(i)) {
          setState(() => _abasNascidas.add(i));
        }
      });
    }
  }

  /// Splash de entrada em quatro tempos (v35) sobre a home,
  /// só na abertura fria: sai em fade ao terminar (2,05s de
  /// coreografia ou toque para pular) e só então diálogos de
  /// abertura (remoção do retroativo, atualização) podem
  /// aparecer. Voltar ao app não repete a entrada.
  bool _splashVisivel = true;
  bool _splashSaindo = false;
  final _splashConcluida = Completer<void>();

  void _aoTerminarSplash() {
    if (!_splashConcluida.isCompleted) _splashConcluida.complete();
    if (!mounted) return;
    setState(() => _splashSaindo = true);
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      if (mounted) {
        setState(() => _splashVisivel = false);
        _aquecerAbas();
      }
    });
  }

  /// null = ainda verificando; true = mostrar primeira abertura.
  bool? mostrarOnboarding;

  /// Incrementado quando a tela Dirigindo (voz) altera os dados,
  /// para a aba Hoje recarregar sem reiniciar o app.
  final versaoDados = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _verificarOnboarding();
    _removerRetroativoSePreciso();
    _processarLeitura();
    // v41: atualização automática de verdade — verifica e baixa
    // em segundo plano ao abrir (throttle nativo de 30 min; em
    // segundo plano o JobScheduler repete a cada ~6h). Sem
    // diálogo interrompendo: pronta vira notificação fora de
    // corrida, e instalar continua sendo um toque + confirmação
    // do Android. Chave desligada na Conta = nada disso.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_atualizacaoAutomaticaAoAbrir());
    });
  }

  Future<void> _atualizacaoAutomaticaAoAbrir() async {
    final servico = ServicoAtualizacao();
    final prefs = Preferencias();
    final versao = await servico.versaoApp();
    final ultimaVista = await prefs.ultimaVersaoVista();
    if (versao.codigo > 0 && versao.codigo != ultimaVista) {
      await prefs.salvarUltimaVersaoVista(versao.codigo);
    }
    // v70 (Marcus 20:12): "O que mudou" uma única vez na
    // primeira abertura após atualizar — depois da splash,
    // sem atrasar número nenhum. Salto de versão acumula
    // etiquetado; instalação nova não despeja histórico
    // (onboarding cuida da estreia) e marca em silêncio.
    // Fecha no "Entendi" e só então persiste como visto: se
    // o app morrer com a tela aberta, ela volta na próxima.
    if (versao.codigo > 0 && mostrarOnboarding != true) {
      final visto = await prefs.changelogUltimoVisto();
      final base = visto ?? ultimaVista;
      final entradas = changelogParaMostrar(
        codigoAtual: versao.codigo,
        ultimoVisto: base,
        instalacaoNova: base <= 0,
      );
      if (entradas.isNotEmpty) {
        await _splashConcluida.future;
        if (mounted) {
          await mostrarChangelog(context, entradas);
          await prefs.salvarChangelogVisto(versao.codigo);
        }
      } else if (visto == null) {
        await prefs.salvarChangelogVisto(versao.codigo);
      }
    }
    if (await prefs.atualizacaoAutomatica()) {
      await servico.verificarAutomatica();
    }
  }

  /// v83 (Marcus 17:58): detecção + guia, sem botão grande
  /// permanente. Acessibilidade desativada ou ligada sem
  /// sinal -> popup de um toque até o lugar certo no
  /// Android; ligado e conectado -> nada. Uma vez por
  /// abertura do app: dispensar não prende, voltar das
  /// configurações ainda desligado não reabre na cara dele
  /// (o indicador da tela principal continua mostrando e a
  /// próxima abertura reavisa).
  bool _guiaLeituraMostrado = false;

  Future<void> _guiarLeituraSePreciso(EstadoLeitor estado) async {
    if (_guiaLeituraMostrado || mostrarOnboarding == true) return;
    final guia = leituraHomeDe(estado, DateTime.now());
    if (!guia.deveGuiar) return;
    _guiaLeituraMostrado = true;
    await _splashConcluida.future;
    if (!mounted) return;
    final abrir = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(guia.titulo),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(guia.proximoPasso),
            const SizedBox(height: 12),
            for (var i = 0; i < guia.passos.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('${i + 1}. ${guia.passos[i]}'),
              ),
            const Text(
              'Não force a parada do app — isso derruba a '
              'leitura de novo.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Agora não'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(guia.rotuloBotao ?? 'Ligar agora'),
          ),
        ],
      ),
    );
    if (abrir == true) {
      await ServicoLeituraCorrida().abrirConfiguracoesAcessibilidade();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    // Voltou ao app (ex.: depois de encerrar corrida na Uber/99):
    // processa o que o serviço de acessibilidade registrou.
    if (estado == AppLifecycleState.resumed) {
      _processarLeitura();
      // v41: voltar ao app também reavalia a automática (com
      // throttle) e libera a notificação pronta se a corrida
      // que segurava o aviso já fechou.
      unawaited(() async {
        if (await Preferencias().atualizacaoAutomatica()) {
          await ServicoAtualizacao().verificarAutomatica();
        }
      }());
    }
  }

  /// v30: primeira abertura após atualizar apaga o histórico
  /// retroativo importado na v29 (decisão do Marcus), com aviso
  /// do que saiu. Segunda abertura não repete; se a nuvem ficou
  /// pendente, tenta sincronizar em silêncio.
  Future<void> _removerRetroativoSePreciso() async {
    final prefs = Preferencias();
    final estado = await prefs.retroativoRemovido();
    if (estado == 'feito') return;
    if (estado == 'pendente-sync') {
      if (await repo.sincronizarRemocaoRetroativo()) {
        await prefs.salvarRetroativoRemovido('feito');
      }
      return;
    }
    final resultado = await repo.removerRetroativoImportado();
    await prefs.salvarRetroativoRemovido(
      resultado.sincronizadoNuvem ? 'feito' : 'pendente-sync',
    );
    if (!resultado.removeuAlgo) return;
    versaoDados.value++;
    await _splashConcluida.future;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Histórico retroativo removido'),
        content: Text(resultado.aviso),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendi'),
          ),
        ],
      ),
    );
  }

  Future<void> _verificarOnboarding() async {
    final prefs = Preferencias();
    final flag = await prefs.onboardingConcluido();
    final marcaExemplo = await prefs.configExemplo();
    var mostrar = false;
    if (!flag || marcaExemplo == null) {
      final lancamentos = await repo.listarLancamentos();
      final temConfig = await prefs.temConfigSalva();
      mostrar = deveMostrarOnboarding(
        flagConcluido: flag,
        temLancamentos: lancamentos.isNotEmpty,
        temConfigSalva: temConfig,
      );
      if (!flag && !mostrar) {
        // Quem já usa o app: marca em silêncio, nunca vê a tela.
        await prefs.salvarOnboardingConcluido();
      }
      // v53: resolve a marca de exemplo sem incomodar quem já
      // configurou; quem pulou antes herda o aviso.
      final resolver = resolverConfigExemplo(
        flag: marcaExemplo,
        onboardingConcluido: flag,
        temConfigSalva: temConfig,
        temLancamentos: lancamentos.isNotEmpty,
      );
      if (resolver != null) await prefs.salvarConfigExemplo(resolver);
    }
    if (mounted) setState(() => mostrarOnboarding = mostrar);
  }

  bool _pediuPermissaoNotificacao = false;

  Future<void> _processarLeitura() async {
    final servico = ServicoLeituraCorrida();
    final resultado = await servico.processarFilaDetalhado(repo);
    if (resultado.anotadas.isNotEmpty) {
      versaoDados.value++;
      // Confirmação visível ao abrir/voltar ao app (v19): ele não
      // fica sem saber se registrou.
      if (mounted) {
        final ultima = resultado.anotadas.last;
        mostrarAvisoSeguro(
          context,
          SnackBar(
            content: Text(
              resultado.anotadas.length == 1
                  ? 'Corrida anotada: ${textoCorridaAnotada(ultima)}'
                  : '${resultado.anotadas.length} corridas anotadas. '
                        'Última: ${textoCorridaAnotada(ultima)}',
            ),
            duration: const Duration(seconds: 6),
          ),
        );
      }
    }
    // Leitor ligado sem permissão de notificação: pede uma vez por
    // abertura, pelo fluxo amigável já existente. Se negar, o
    // registro continua e o aviso aparece aqui dentro.
    final estadoLeitor = await servico.estadoLeitor();
    unawaited(_guiarLeituraSePreciso(estadoLeitor));
    if (estadoLeitor.monitorando && !_pediuPermissaoNotificacao) {
      _pediuPermissaoNotificacao = true;
      if (!await servico.permissaoNotificacao()) {
        await ServicoLembrete().pedirPermissaoNotificacao();
        await servico.sincronizarPersistente();
      }
    }
    // v41: fila processada (corrida pode ter fechado agora) —
    // se havia atualização pronta esperando ocioso, notifica.
    await ServicoAtualizacao().tentarNotificarPronta();
    // v78 (Marcus 28/12): toque em qualquer notificação do
    // app vai para a página inicial — nunca para a
    // configuração (Conta). Fecha o que estiver por cima e
    // volta para a primeira aba.
    if (await servico.abriuPeloLeitor() && mounted) {
      Navigator.popUntil(context, (rota) => rota.isFirst);
      _irParaAba(0);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    versaoDados.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget conteudo;
    if (mostrarOnboarding == true) {
      conteudo = TelaOnboarding(
        repo: repo,
        aoConcluir: () {
          setState(() => mostrarOnboarding = false);
          versaoDados.value++;
        },
      );
    } else {
      conteudo = _home(context);
    }
    if (!_splashVisivel) return conteudo;
    return Stack(
      children: [
        conteudo,
        Positioned.fill(
          child: IgnorePointer(
            ignoring: _splashSaindo,
            child: AnimatedOpacity(
              opacity: _splashSaindo ? 0 : 1,
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOut,
              child: TelaSplash(
                aoTerminar: _aoTerminarSplash,
                semClarao: AdaptacoesScope.de(context).semClarao,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Navegação 30/12: Dirigindo (voz) e Lançamento do dia são
  /// telas internas, abertas por cima da barra — que continua
  /// visível nas 5 abas (Hoje, Corridas, Orçamento,
  /// Relatórios, Conta por último) e nunca esconde opção atrás dela.
  void _abrirDirigindo() {
    Navigator.push(
      context,
      RotaSuave(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(context.texto('nav.dirigindo'))),
          body: TelaDirigindo(repo: repo, versaoDados: versaoDados),
        ),
      ),
    );
  }

  void _abrirLancamentos() {
    Navigator.push(
      context,
      RotaSuave(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(context.texto('nav.lancamentos'))),
          body: TelaLancamentos(
            repo: repo,
            versaoDados: versaoDados,
            aoConfigurarCustos: () {
              Navigator.pop(context);
              _irParaAba(4);
            },
          ),
        ),
      ),
    );
  }

  Widget _home(BuildContext context) {
    final telas = [
      TelaHoje(
        repo: repo,
        versaoDados: versaoDados,
        aoAbrirAba: _irParaAba,
        aoAbrirLancamentos: _abrirLancamentos,
        aoAbrirDirigindo: _abrirDirigindo,
        aoConfigurarCustos: () => _irParaAba(4),
      ),
      TelaCorridas(repo: repo, versaoDados: versaoDados),
      TelaOrcamento(repo: repo, versaoDados: versaoDados),
      TelaRelatorios(repo: repo, versaoDados: versaoDados),
      // Conta por último na barra (Marcus 30/12 11:03).
      TelaConta(
        repo: repo,
        versaoDados: versaoDados,
        temaModo: widget.temaModo,
        temaPaleta: widget.temaPaleta,
        comoAba: true,
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: const CabecalhoMarca(),
        actions: [
          IconButton(
            icon: const Icon(Icons.mic_none_outlined),
            tooltip: 'Dirigindo — falar corrida',
            onPressed: _abrirDirigindo,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: IndexedStack(
        index: aba,
        children: [
          for (var i = 0; i < telas.length; i++)
            // Lançamentos sem fade: número crítico legível na hora.
            AbaAnimada(
              ativa: aba == i,
              animada: i != 0,
              child: _abasNascidas.contains(i)
                  ? telas[i]
                  : const SizedBox.shrink(),
            ),
        ],
      ),
      floatingActionButton: AdaptacoesScope.de(context).acaoPolegar
          ? FloatingActionButton.extended(
              onPressed: _abrirDirigindo,
              icon: const Icon(Icons.mic),
              label: const Text('Falar corrida'),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: Theme.of(context).colorScheme.outline),
          ),
        ),
        child: NavigationBar(
          selectedIndex: aba,
          onDestinationSelected: _irParaAba,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: context.texto('nav.hoje'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.directions_car_outlined),
              selectedIcon: const Icon(Icons.directions_car),
              label: context.texto('nav.corridas'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.calculate_outlined),
              selectedIcon: const Icon(Icons.calculate),
              label: context.texto('nav.orcamento'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.bar_chart_outlined),
              selectedIcon: const Icon(Icons.bar_chart),
              label: context.texto('nav.relatorios'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings),
              label: context.texto('nav.conta'),
            ),
          ],
        ),
      ),
    );
  }
}
