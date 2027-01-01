import 'package:controle/main.dart' show temaControle;
import 'package:controle/models/lancamento.dart';
import 'package:controle/screens/telas.dart';
import 'package:controle/services/repository.dart';
import 'package:controle/services/rota.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/controle_repository_insert_if_absent_fake.dart';

/// 30/12: número da casa em campo separado no Orçamento e custo
/// do carro só Aluguel/Financiamento.
///
/// Causa do km 47,9 contra 57 do Waze (pedágio de Itupeva
/// exato, R$ 14,30): a rota era a mesma, o ponto é que não era
/// o número. A sugestão sem número guardava a coordenada do
/// trecho da rua, o número digitado só ia pro texto, a busca
/// ignorava o número na ordenação e editar só o número nem
/// invalidava a seleção. Estes testes travam o conserto.
class _RepoFake extends ControleRepository
    with ControleRepositoryInsertIfAbsentFake {
  _RepoFake(this.config);
  ConfigMotorista config;
  @override
  Future<List<Lancamento>> listarLancamentos() async => const [];
  @override
  Future<void> salvarLancamento(Lancamento l) async {}
  @override
  Future<void> excluirLancamento(String data) async {}
  @override
  Future<ConfigMotorista> carregarConfig() async => config;
  @override
  Future<void> salvarConfig(ConfigMotorista c) async => config = c;
  @override
  Future<List<Corrida>> listarCorridas(String data) async => const [];
  @override
  Future<List<Corrida>> listarTodasCorridas() async => const [];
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
  Future<List<FechamentoDia>> listarFechamentos() async => const [];
  @override
  Future<void> limparTodosDados() async {}
}

Map<String, dynamic> _feature(
  Map<String, dynamic> props, {
  double lat = -22.91,
  double lon = -47.06,
}) => {
  'properties': {'countrycode': 'BR', 'state': 'São Paulo', ...props},
  'geometry': {
    'coordinates': [lon, lat],
  },
};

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

  group('número no endereço', () {
    test('encaixa depois da rua, sem duplicar', () {
      expect(
        enderecoComNumero('Rua Exemplo, Centro, Campinas - SP', '900'),
        'Rua Exemplo, 900, Centro, Campinas - SP',
      );
      expect(
        enderecoComNumero('Rua Exemplo, 900, Campinas - SP', '900'),
        'Rua Exemplo, 900, Campinas - SP',
      );
      expect(enderecoComNumero('Rua Exemplo', ''), 'Rua Exemplo');
      expect(enderecoComNumero('', '900'), '');
    });

    test('número digitado substitui o da sugestão no texto', () {
      const s = SugestaoEndereco(
        titulo: 'Rua Exemplo, 100',
        subtitulo: 'Campinas - SP',
        numero: '100',
        cidadeUf: 'Campinas - SP',
      );
      expect(
        enderecoComNumero(
          'Rua Exemplo, 100, Campinas - SP',
          '900',
          sugestao: s,
        ),
        'Rua Exemplo, 900, Campinas - SP',
      );
    });

    test('sugestão sem o número digitado é ponto aproximado', () {
      const semNumero = SugestaoEndereco(
        titulo: 'Rua Exemplo',
        subtitulo: 'Campinas - SP',
        cidadeUf: 'Campinas - SP',
      );
      const comNumero = SugestaoEndereco(
        titulo: 'Rua Exemplo, 900',
        subtitulo: 'Campinas - SP',
        numero: '900',
        cidadeUf: 'Campinas - SP',
      );
      expect(pontoAproximado(semNumero, '900'), isTrue);
      expect(pontoAproximado(comNumero, '900'), isFalse);
      expect(pontoAproximado(comNumero, '901'), isTrue);
      expect(pontoAproximado(semNumero, ''), isFalse);
      expect(pontoAproximado(null, '900'), isFalse);
    });

    test('número no nome da rua não vira número da casa', () {
      expect(extrairNumeroDigitado('Rua Duarte da Costa 191'), '191');
      expect(extrairNumeroDigitado('Rua Exemplo, 900, Campinas'), '900');
      expect(extrairNumeroDigitado('Rua 15 de Novembro, Campinas'), isNull);
    });

    test('número exato passa na frente do ponto genérico da rua', () {
      // Ponto da rua perto da referência, endereço com o número
      // longe dela: quem manda é o número digitado.
      final sugestoes = parseSugestoesPhoton(
        {
          'features': [
            _feature(
              {
                'name': 'Rua Exemplo',
                'street': 'Rua Exemplo',
                'city': 'Campinas',
                'osm_key': 'highway',
              },
              lat: -22.910,
              lon: -47.060,
            ),
            _feature(
              {
                'name': 'Rua Exemplo',
                'street': 'Rua Exemplo',
                'housenumber': '900',
                'city': 'Campinas',
                'osm_key': 'highway',
              },
              lat: -22.850,
              lon: -47.120,
            ),
          ],
        },
        'Rua Exemplo, 900, Campinas',
        referenciaLat: -22.910,
        referenciaLon: -47.060,
        referenciaReal: true,
      );
      expect(sugestoes.first.numero, '900');
    });
  });

  group('custo do carro sem carro próprio', () {
    test('trocar tipo converte e preserva o custo semanal', () {
      // Financiamento mensal: 1.800/mês = 415,38/semana.
      expect(
        converterValorCusto(
          TipoCustoCarro.financiamento,
          TipoCustoCarro.aluguel,
          1800,
        ),
        closeTo(415.3846, 0.0001),
      );
      // Aluguel semanal: 935/semana = 4.051,67/mês.
      expect(
        converterValorCusto(
          TipoCustoCarro.aluguel,
          TipoCustoCarro.financiamento,
          935,
        ),
        closeTo(4051.6667, 0.0001),
      );
      for (final valor in [0.0, 120.0, 935.0]) {
        final mensal = converterValorCusto(
          TipoCustoCarro.aluguel,
          TipoCustoCarro.financiamento,
          valor,
        );
        expect(
          custoSemanalDe(TipoCustoCarro.financiamento, mensal),
          closeTo(valor, 1e-9),
        );
      }
    });

    test('proprio salvo preserva o valor semanal, sem padrão', () {
      final cfg = ConfigMotorista.fromJson(const {
        'custoCarroSemana': 120,
        'tipoCustoCarro': 'proprio',
        'valorCustoInformado': 120,
        'kmSemana': 1500,
      });
      expect(cfg.custoCarroSemana, 120);
      expect(cfg.valorCustoInformado, 120);
      expect(cfg.custoCarroKm, closeTo(120 / 1500, 1e-9));
    });
  });

  group('tela de orçamento', () {
    Future<_RepoFake> abrir(WidgetTester tester, ConfigMotorista config) async {
      tester.view.physicalSize = const Size(393, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _RepoFake(config);
      await tester.pumpWidget(
        MaterialApp(
          theme: temaControle(Brightness.dark),
          home: Scaffold(body: TelaOrcamento(repo: repo)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      return repo;
    }

    testWidgets('campo Número ao lado do início e do destino', (tester) async {
      await abrir(tester, const ConfigMotorista());
      expect(find.widgetWithText(TextField, 'Número'), findsNWidgets(2));
      expect(find.textContaining('o número ao lado'), findsOneWidget);
    });

    testWidgets('número entra no texto do cliente e mudar limpa a rota', (
      tester,
    ) async {
      await abrir(tester, const ConfigMotorista());
      await tester.enterText(
        find.widgetWithText(TextField, 'Endereço de destino'),
        'Rua Exemplo, Campinas',
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      final numeroDestino = find.widgetWithText(TextField, 'Número').last;
      await tester.enterText(numeroDestino, '900');
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.textContaining('Rua Exemplo, 900, Campinas'), findsWidgets);

      // KM de rota anterior não sobrevive à mudança do número.
      final campoKm = find.widgetWithText(TextField, 'KM da viagem');
      await tester.enterText(campoKm, '570');
      await tester.pump();
      expect(tester.widget<TextField>(campoKm).controller!.text, '57,0');
      await tester.enterText(numeroDestino, '901');
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(campoKm).controller!.text, isEmpty);
      expect(find.textContaining('Rua Exemplo, 901, Campinas'), findsWidgets);
    });

    testWidgets('migração do proprio mantém semanal e avisa', (tester) async {
      final repo = await abrir(
        tester,
        const ConfigMotorista(
          custoCarroSemana: 120,
          tipoCustoCarro: TipoCustoCarro.proprio,
          valorCustoInformado: 120,
        ),
      );
      await tester.scrollUntilVisible(find.text('Aluguel'), 300,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(find.text('Carro próprio'), findsNothing);
      expect(find.textContaining('A opção Carro próprio saiu'), findsOneWidget);
      final campoCusto = find.widgetWithText(
        TextField,
        'Aluguel por semana R\$',
      );
      expect(campoCusto, findsOneWidget);
      expect(tester.widget<TextField>(campoCusto).controller!.text, '120,00');

      // Troca pra financiamento: rótulo mensal inteiro e valor
      // convertido (120/semana = 520/mês), custo não muda.
      await tester.tap(find.text('Financiamento'));
      await tester.pumpAndSettle();
      final campoMensal = find.widgetWithText(
        TextField,
        'Financiamento por mês R\$',
      );
      expect(campoMensal, findsOneWidget);
      expect(tester.widget<TextField>(campoMensal).controller!.text, '520,00');

      await tester.scrollUntilVisible(find.text('Salvar configurações'), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Salvar configurações'));
      await tester.pumpAndSettle();
      expect(repo.config.tipoCustoCarro, TipoCustoCarro.financiamento);
      expect(repo.config.valorCustoInformado, 520);
      expect(repo.config.custoCarroSemana, closeTo(120, 1e-9));
    });
  });
}
