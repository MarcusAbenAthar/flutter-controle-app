import 'package:controle/models/lancamento.dart';
import 'package:controle/screens/tela_onboarding.dart';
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
          }
          return null;
        });
  });
  group('conversão do custo do carro (v80)', () {
    test('aluguel já é semanal, passa direto', () {
      expect(custoSemanalDe(TipoCustoCarro.aluguel, 935), 935);
    });

    test('financiamento mensal divide por 52/12 semanas', () {
      expect(semanasPorMes, closeTo(4.3333, 0.0001));
      // R$ 1.800/mês = R$ 415,38/semana.
      expect(
        custoSemanalDe(TipoCustoCarro.financiamento, 1800),
        closeTo(415.3846, 0.0001),
      );
      // 12 parcelas de 1.800 = 52 semanas do convertido.
      expect(
        custoSemanalDe(TipoCustoCarro.financiamento, 1800) * 52,
        closeTo(1800 * 12, 0.01),
      );
    });

    test('carro próprio sem manutenção zera o custo fixo', () {
      expect(custoSemanalDe(TipoCustoCarro.proprio, 0), 0);
      const cfg = ConfigMotorista(
        custoCarroSemana: 0,
        tipoCustoCarro: TipoCustoCarro.proprio,
        valorCustoInformado: 0,
      );
      expect(cfg.custoCarroKm, 0);
      // Só combustível entra no custo/km.
      expect(cfg.custoTotalKm, cfg.custoCombustivelKm);
    });

    test('manutenção opcional do próprio entra como semanal', () {
      expect(custoSemanalDe(TipoCustoCarro.proprio, 120), 120);
    });
  });

  group('migração de quem já configurou (v80)', () {
    test('config antiga sem tipo não muda o custo', () {
      final cfg = ConfigMotorista.fromJson(const {
        'custoCarroSemana': 800,
        'kmSemana': 1200,
        'consumoKmL': 9,
        'precoCombustivel': 4.10,
      });
      expect(cfg.custoCarroSemana, 800);
      expect(cfg.tipoCustoCarro, TipoCustoCarro.aluguel);
      expect(cfg.valorCustoInformado, 800);
      expect(cfg.custoCarroKm, closeTo(800 / 1200, 1e-9));
    });

    test('round-trip preserva tipo e valor informado', () {
      const cfg = ConfigMotorista(
        custoCarroSemana: 415.3846,
        tipoCustoCarro: TipoCustoCarro.financiamento,
        valorCustoInformado: 1800,
      );
      final volta = ConfigMotorista.fromJson(cfg.toJson());
      expect(volta.tipoCustoCarro, TipoCustoCarro.financiamento);
      expect(volta.valorCustoInformado, 1800);
      expect(volta.custoCarroSemana, cfg.custoCarroSemana);
    });

    test('tipo desconhecido cai em aluguel sem mudar custo', () {
      final cfg = ConfigMotorista.fromJson(const {
        'custoCarroSemana': 700,
        'tipoCustoCarro': 'leasing',
      });
      expect(cfg.tipoCustoCarro, TipoCustoCarro.aluguel);
      expect(cfg.custoCarroSemana, 700);
    });
  });

  group('onboarding simples (v80)', () {
    Future<_RepoMemoria> abrir(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _RepoMemoria();
      await tester.pumpWidget(
        MaterialApp(
          home: TelaOnboarding(repo: repo, aoConcluir: () {}),
        ),
      );
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('sem tema, balão de uma linha, exemplo rotulado', (
      tester,
    ) async {
      await abrir(tester);
      expect(find.textContaining('Tema'), findsNothing);
      // Separação visual configurar-uma-vez × lançar-todo-dia
      // (feedback do Paulo 28/12: leu como fechamento diário).
      expect(find.text('Configurar uma vez'), findsOneWidget);
      expect(find.text('Lançar todo dia'), findsOneWidget);
      expect(
        find.textContaining('aba Lançamentos'),
        findsWidgets,
      );
      expect(
        find.textContaining('Fica salvo até você trocar'),
        findsOneWidget,
      );
      expect(find.textContaining('Não precisa preencher agora'), findsOneWidget);
      expect(find.textContaining('Nada é fixo'), findsOneWidget);
      // Período no nome de cada campo: impossível misturar.
      expect(find.textContaining('aluguel por semana'), findsOneWidget);
      expect(find.textContaining('km você roda por semana'), findsOneWidget);
      expect(
        find.textContaining('Preço do litro do combustível'),
        findsOneWidget,
      );
      expect(find.textContaining('não é o gasto do dia'), findsOneWidget);
      expect(find.text('Definir meta diária (opcional)'), findsOneWidget);
      expect(find.textContaining('Meta por dia'), findsNothing);
      await tester.tap(find.text('Definir meta diária (opcional)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Meta por dia'), findsOneWidget);
      expect(find.textContaining('Quanto custa o seu km?'), findsOneWidget);
      expect(find.textContaining('quanto cada km custa'), findsOneWidget);
      expect(find.text('Como você paga o carro?'), findsOneWidget);
      expect(find.text('Aluguel'), findsOneWidget);
      expect(find.text('Financiamento'), findsOneWidget);
      // Carro próprio saiu das opções (30/12).
      expect(find.text('Carro próprio'), findsNothing);
      expect(find.text('Começar'), findsOneWidget);
      expect(find.text('Configurar depois'), findsOneWidget);
    });

    testWidgets('financiamento pergunta por mês e converte ao salvar', (
      tester,
    ) async {
      final repo = await abrir(tester);
      await tester.tap(find.text('Financiamento'));
      await tester.pumpAndSettle();
      expect(find.textContaining('financiamento por mês'), findsOneWidget);
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Começar'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Começar'));
      await tester.pumpAndSettle();
      expect(repo.config.tipoCustoCarro, TipoCustoCarro.financiamento);
      expect(repo.config.valorCustoInformado, 1800);
      expect(repo.config.custoCarroSemana, closeTo(415.3846, 0.001));
    });

    testWidgets('trocar tipo converte o valor digitado, sem perder',
        (tester) async {
      final repo = await abrir(tester);
      // Digitou aluguel de 800/semana e troca pra financiamento:
      // o campo vira o mensal equivalente (800 × 52/12), não o
      // exemplo de 1.800 nem os mesmos 800 em outro período.
      // Máscara de dinheiro: 80000 digitado vira 800,00.
      await tester.enterText(find.byType(TextField).first, '80000');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Financiamento'));
      await tester.pumpAndSettle();
      expect(find.textContaining('financiamento por mês'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        '3.466,67',
      );
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Começar'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Começar'));
      await tester.pumpAndSettle();
      expect(repo.config.tipoCustoCarro, TipoCustoCarro.financiamento);
      expect(repo.config.custoCarroSemana, closeTo(800, 0.01));
    });
  });
}
