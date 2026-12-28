import 'package:controle/models/lancamento.dart';
import 'package:controle/screens/tela_onboarding.dart';
import 'package:controle/screens/telas.dart';
import 'package:controle/services/preferencias.dart';
import 'package:controle/services/repository.dart';
import 'helpers/controle_repository_insert_if_absent_fake.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _RepoMemoria extends ControleRepository
    with ControleRepositoryInsertIfAbsentFake {
  ConfigMotorista config = const ConfigMotorista();
  @override
  Future<List<Lancamento>> listarLancamentos() async => [];
  @override
  Future<void> salvarLancamento(Lancamento l) async {}
  @override
  Future<void> excluirLancamento(String data) async {}
  @override
  Future<ConfigMotorista> carregarConfig() async => config;
  @override
  Future<void> salvarConfig(ConfigMotorista c) async => config = c;
  @override
  Future<List<Corrida>> listarCorridas(String data) async => [];
  @override
  Future<List<Corrida>> listarTodasCorridas() async => [];
  @override
  Future<void> adicionarCorrida(Corrida c) async {}
  @override
  Future<void> registrarCorridaAutomatica(Corrida c) async {}
  @override
  Future<void> excluirCorrida(Corrida c) async {}
  @override
  Future<void> restaurarCorrida(Corrida c) async {}
  @override
  Future<void> restaurarFechamento(FechamentoDia f) async {}
  @override
  Future<FechamentoDia?> fecharDia(String data, double kmFinal) async => null;
  @override
  Future<List<FechamentoDia>> listarFechamentos() async => [];
  @override
  Future<void> limparTodosDados() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const canal = MethodChannel('br.com.marcusaben.controle/storage');
  final memoria = <String, String>{};

  setUp(() {
    memoria.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(canal, (call) async {
          final args = (call.arguments as Map).cast<String, Object?>();
          if (call.method == 'get') return memoria[args['key']];
          if (call.method == 'set') {
            memoria[args['key'] as String] = args['value'] as String;
            return null;
          }
          return null;
        });
  });

  group('resolverConfigExemplo (v53)', () {
    test('quem já configurou ou usa nunca é marcado', () {
      expect(
        resolverConfigExemplo(
          flag: null,
          onboardingConcluido: false,
          temConfigSalva: true,
          temLancamentos: false,
        ),
        isFalse,
      );
      expect(
        resolverConfigExemplo(
          flag: null,
          onboardingConcluido: true,
          temConfigSalva: false,
          temLancamentos: true,
        ),
        isFalse,
      );
    });

    test('quem pulou antes da v53 herda o aviso', () {
      expect(
        resolverConfigExemplo(
          flag: null,
          onboardingConcluido: true,
          temConfigSalva: false,
          temLancamentos: false,
        ),
        isTrue,
      );
    });

    test('instalação nova decide no onboarding; marca resolvida fica', () {
      expect(
        resolverConfigExemplo(
          flag: null,
          onboardingConcluido: false,
          temConfigSalva: false,
          temLancamentos: false,
        ),
        isNull,
      );
      expect(
        resolverConfigExemplo(
          flag: true,
          onboardingConcluido: true,
          temConfigSalva: true,
          temLancamentos: true,
        ),
        isNull,
      );
    });
  });

  Future<void> abrirOnboarding(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: TelaOnboarding(repo: _RepoMemoria(), aoConcluir: () {}),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('onboarding avisa que os números são de exemplo', (tester) async {
    await abrirOnboarding(tester);
    // v80: balão longo virou uma linha; exemplo vem preenchido
    // e rotulado, sem padrão silencioso.
    expect(find.textContaining('são exemplo — não são'), findsOneWidget);
    expect(find.text('935'), findsOneWidget);
  });

  testWidgets('pular marca exemplo; aviso aparece com atalho', (tester) async {
    await abrirOnboarding(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Configurar depois'));
    await tester.pumpAndSettle();
    expect(await Preferencias().configExemplo(), isTrue);

    var atalho = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AvisoConfigExemplo(aoConfigurar: () => atalho = true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Configuração de exemplo'), findsOneWidget);
    await tester.tap(find.text('Ajustar meus valores'));
    expect(atalho, isTrue);
  });

  testWidgets('salvar valores próprios limpa a marca e some o aviso', (
    tester,
  ) async {
    await abrirOnboarding(tester);
    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Quanto você paga de aluguel por semana? R\$',
      ),
      '700',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Começar'));
    await tester.pumpAndSettle();
    expect(await Preferencias().configExemplo(), isFalse);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: AvisoConfigExemplo())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Configuração de exemplo'), findsNothing);
  });

  testWidgets('começar sem digitar mantém a marca de exemplo', (tester) async {
    await abrirOnboarding(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Começar'));
    await tester.pumpAndSettle();
    expect(await Preferencias().configExemplo(), isTrue);
  });
}
