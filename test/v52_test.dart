import 'package:controle/models/lancamento.dart';
import 'package:controle/screens/telas.dart';
import 'package:controle/services/orcamento.dart';
import 'package:controle/services/pedagios.dart';
import 'package:controle/services/repository.dart';
import 'helpers/controle_repository_insert_if_absent_fake.dart';
import 'package:controle/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// v52: origem do R$ 0,99/km e do adicional do print de 25/12.
/// 0,99 = custo configurado (935/1500 carro + 3,70/10 combustível),
/// agora rotulado com a base na composição. Adicional nunca foi
/// cópia automática do pedágio: era resto digitado guardado pela
/// tela; agora nasce zerado e limpa a cada novo orçamento.
class _RepoFake extends ControleRepository with ControleRepositoryInsertIfAbsentFake {
  @override
  Future<List<Lancamento>> listarLancamentos() async => const [];
  @override
  Future<void> salvarLancamento(Lancamento l) async {}
  @override
  Future<void> excluirLancamento(String data) async {}
  @override
  Future<ConfigMotorista> carregarConfig() async => const ConfigMotorista();
  @override
  Future<void> salvarConfig(ConfigMotorista c) async {}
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
  Future<void> restaurarFechamento(FechamentoDia f) async {}
  @override
  Future<void> restaurarCorrida(Corrida c) async {}
  @override
  Future<FechamentoDia?> fecharDia(String data, double kmFinal) async => null;
  @override
  Future<List<FechamentoDia>> listarFechamentos() async => const [];
  @override
  Future<void> limparTodosDados() async {}
}

void main() {
  test('print 25/12 sem adicional: R\$ 65,36 e R\$ 1,84/km', () {
    final r = calcularOrcamento(
      km: 35.5,
      minutos: 35,
      pedagios: 12.60,
      adicional: 0,
      config: const ConfigMotorista(),
    );
    // 35,5 × (0,6233 + 0,37) = 35,26; 35 × 0,50 = 17,50; + 12,60.
    expect(brl(r.custoKmTotal), 'R\$ 35,26');
    expect(brl(r.custoTempo), 'R\$ 17,50');
    expect(brl(r.preco), 'R\$ 65,36');
    expect(brl(r.precoKm), 'R\$ 1,84');
    expect(
      r.custoKmTotal + r.custoTempo + r.pedagios + r.adicional,
      closeTo(r.preco, 0.0001),
    );
  });

  test('print 25/12 com adicional digitado reproduz R\$ 77,96', () {
    final r = calcularOrcamento(
      km: 35.5,
      minutos: 35,
      pedagios: 12.60,
      adicional: 12.60,
      config: const ConfigMotorista(),
    );
    expect(brl(r.preco), 'R\$ 77,96');
    expect(brl(r.precoKm), 'R\$ 2,20');
  });

  test('0,99/km é o custo configurado, não valor fixo', () {
    const cfg = ConfigMotorista();
    expect(brl(cfg.custoCarroKm), 'R\$ 0,62');
    expect(brl(cfg.custoCombustivelKm), 'R\$ 0,37');
    expect(brl(cfg.custoTotalKm), 'R\$ 0,99');
    final outra = cfg.copyWith(custoCarroSemana: 600, kmSemana: 1000);
    expect(brl(outra.custoTotalKm), 'R\$ 0,97');
  });

  test('texto do cliente separa pedágio de adicional', () {
    ResultadoOrcamento r(double ped, double adic) => calcularOrcamento(
          km: 35.5,
          minutos: 35,
          pedagios: ped,
          adicional: adic,
          config: const ConfigMotorista(),
        );
    final soPedagio =
        montarTextoCliente(inicio: 'A', destino: 'B', km: 35.5, r: r(12.6, 0));
    expect(soPedagio, contains('pedágios de R\$ 12,60'));
    expect(soPedagio, isNot(contains('adicional')));
    final ambos =
        montarTextoCliente(inicio: 'A', destino: 'B', km: 35.5, r: r(12.6, 5));
    expect(ambos, contains('pedágios de R\$ 12,60'));
    expect(ambos, contains('valor adicional de R\$ 5,00'));
    expect(ambos, isNot(contains('R\$ 17,60')));
    final nenhum =
        montarTextoCliente(inicio: 'A', destino: 'B', km: 35.5, r: r(0, 0));
    expect(nenhum, isNot(contains('Já inclui')));
  });

  testWidgets('adicional nasce zerado e limpa ao trocar o endereço',
      (tester) async {
    tester.view.physicalSize = const Size(393, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: temaControle(Brightness.dark),
        home: Scaffold(body: TelaOrcamento(repo: _RepoFake())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final campoAdicional = find.widgetWithText(
      TextField,
      'Valor adicional manual R\$',
    );
    expect(campoAdicional, findsOneWidget);
    expect(
      tester.widget<TextField>(campoAdicional).controller!.text,
      isEmpty,
    );
    expect(find.textContaining('nasce zerado'), findsWidgets);

    await tester.enterText(campoAdicional, '12,60');
    await tester.pump();
    expect(
      tester.widget<TextField>(campoAdicional).controller!.text,
      '12,60',
    );

    // Novo orçamento (endereço muda): adicional velho sai da tela.
    final campoDestino = find.widgetWithText(TextField, 'Endereço de destino');
    await tester.enterText(campoDestino, 'Cosmópolis');
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      tester.widget<TextField>(campoAdicional).controller!.text,
      isEmpty,
    );
  });

  testWidgets('composição mostra a base de cada parcela', (tester) async {
    tester.view.physicalSize = const Size(393, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: temaControle(Brightness.dark),
        home: Scaffold(body: TelaOrcamento(repo: _RepoFake())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(
      find.widgetWithText(TextField, 'KM da viagem'),
      '35,5',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Tempo de viagem (minutos)'),
      '35',
    );
    await tester.pump();
    expect(find.text('KM × quanto seu carro te custa por km'), findsOneWidget);
    expect(
      find.textContaining('carro R\$ 0,62 + combustível R\$ 0,37'),
      findsOneWidget,
    );
    expect(find.textContaining('35 min × R\$ 0,50/min'), findsOneWidget);
    expect(find.text('Pedágios da ida (rota escolhida)'), findsOneWidget);
    expect(find.text('Valor adicional manual'), findsOneWidget);
  });

  test('ida e volta do print: volta paga Paulínia A de novo', () {
    // Geometria direta e invertida: A bidirecional cobra nos dois
    // sentidos; B (sentido único, alça) não entra em nenhum dos
    // dois trajetos diretos.
    const direta = [
      PontoRota(-22.8200, -47.2000),
      PontoRota(-22.7500, -47.1600),
      PontoRota(-22.71305, -47.14338),
      PontoRota(-22.7000, -47.1480),
      PontoRota(-22.69015, -47.15501),
      PontoRota(-22.6494, -47.1971),
    ];
    final ida = combinarDeteccao(direta, const []);
    final volta = combinarDeteccao(direta.reversed.toList(), const []);
    expect(ida.pracas.map((p) => p.nome), ['Paulínia A']);
    expect(volta.pracas.map((p) => p.nome), ['Paulínia A']);
    expect(volta.totalConhecido, closeTo(12.60, 0.001));

    final r = calcularOrcamento(
      km: 35.5,
      minutos: 35,
      pedagios: ida.totalConhecido,
      pedagiosVolta: volta.totalConhecido,
      idaVolta: true,
      adicional: 0,
      config: const ConfigMotorista(),
    );
    // Mesmo final do print (R\$ 77,96), agora com a volta no lugar
    // certo, sem usar o adicional.
    expect(brl(r.preco), 'R\$ 77,96');
    expect(brl(r.precoKm), 'R\$ 2,20');
    final texto =
        montarTextoCliente(inicio: 'A', destino: 'B', km: 35.5, r: r);
    expect(texto, contains('pedágios de ida e volta de R\$ 25,20'));
    expect(texto, contains('ida R\$ 12,60 + volta R\$ 12,60'));
    expect(texto, isNot(contains('adicional')));

    // Desligar ida e volta tira a volta do preço.
    final soIda = calcularOrcamento(
      km: 35.5,
      minutos: 35,
      pedagios: ida.totalConhecido,
      pedagiosVolta: volta.totalConhecido,
      idaVolta: false,
      adicional: 0,
      config: const ConfigMotorista(),
    );
    expect(brl(soIda.preco), 'R\$ 65,36');
    expect(soIda.pedagiosVolta, 0);
  });

  testWidgets('pedágio ida e volta vem ligado, com campo da volta',
      (tester) async {
    tester.view.physicalSize = const Size(393, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: temaControle(Brightness.dark),
        home: Scaffold(body: TelaOrcamento(repo: _RepoFake())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final chave = find.widgetWithText(SwitchListTile, 'Pedágio ida e volta');
    expect(chave, findsOneWidget);
    expect(tester.widget<SwitchListTile>(chave).value, isTrue);
    expect(
      find.widgetWithText(TextField, 'Pedágios volta R\$'),
      findsOneWidget,
    );
    expect(find.text('Pedágios da volta'), findsOneWidget);
  });
}
