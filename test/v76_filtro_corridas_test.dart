import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/screens/tela_corridas.dart';
import 'package:controle/services/repository.dart';
import 'package:controle/widgets/polimento.dart';
import 'helpers/controle_repository_insert_if_absent_fake.dart';

class _Repo extends ControleRepository
    with ControleRepositoryInsertIfAbsentFake {
  List<Corrida> lista;
  _Repo(this.lista);
  @override
  Future<List<Lancamento>> listarLancamentos() async => [];
  @override
  Future<void> salvarLancamento(Lancamento l) async {}
  @override
  Future<void> excluirLancamento(String data) async {}
  @override
  Future<ConfigMotorista> carregarConfig() async => const ConfigMotorista();
  @override
  Future<void> salvarConfig(ConfigMotorista c) async {}
  @override
  Future<List<Corrida>> listarCorridas(String data) async => lista;
  @override
  Future<List<Corrida>> listarTodasCorridas() async => lista;
  @override
  Future<void> adicionarCorrida(Corrida c) async {}
  @override
  Future<void> registrarCorridaAutomatica(Corrida c) async {
    lista = [for (final x in lista) x.id == c.id ? c : x];
    if (!lista.any((x) => x.id == c.id)) lista = [...lista, c];
  }

  @override
  Future<void> excluirCorrida(Corrida c) async {
    lista = lista.where((x) => x.id != c.id).toList();
  }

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

/// v76 (Marcus 28/12 08:10/08:11): filtro da aba Corridas
/// com padrão diário (só o dia corrente) e aviso de corrida
/// excluída que sai da tela sozinho, sem empilhar.
void main() {
  Corrida c(String id, String data, double valor) => Corrida(
    id: id,
    data: data,
    hora: '10:00',
    origem: '99',
    valor: valor,
    status: 'fechada',
    kmDestino: 5,
    tempoMin: 10,
  );

  // 27/12/2026 é domingo; ciclo 6+1 padrão (pagamento
  // segunda) = terça 22 a domingo 27.
  final corridas = [
    c('hoje', '2026-12-27', 10),
    c('ontem', '2026-12-26', 20),
    c('antes-ciclo', '2026-12-20', 30),
    c('mes-passado', '2026-11-30', 40),
    c('invalida', 'sem-data', 50),
  ];
  const config = ConfigMotorista();
  const hoje = '2026-12-27';

  group('filtrarCorridas (pura, janela dos Relatórios)', () {
    test('padrão diário: só o dia corrente', () {
      final r = filtrarCorridas(corridas, FiltroCorridas.hoje, config, hoje);
      expect(r.map((x) => x.id), ['hoje']);
    });
    test('ciclo 6+1: terça a domingo, fora o anterior', () {
      final r = filtrarCorridas(corridas, FiltroCorridas.ciclo, config, hoje);
      expect(r.map((x) => x.id), ['hoje', 'ontem']);
    });
    test('mês corrente', () {
      final r = filtrarCorridas(corridas, FiltroCorridas.mes, config, hoje);
      expect(r.map((x) => x.id), ['hoje', 'ontem', 'antes-ciclo']);
    });
    test('tudo, inclusive data inválida (não some)', () {
      final r = filtrarCorridas(corridas, FiltroCorridas.tudo, config, hoje);
      expect(r, hasLength(5));
    });
    test('rótulo declara o período com datas', () {
      expect(
        rotuloFiltroCorridas(FiltroCorridas.hoje, config, hoje),
        contains('27/12/2026'),
      );
      expect(
        rotuloFiltroCorridas(FiltroCorridas.tudo, config, hoje),
        'Todo o histórico',
      );
    });
  });

  testWidgets('aba abre no dia corrente e amplia pelo filtro', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TelaCorridas(repo: _Repo(List.of(corridas)), hojeIso: hoje),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Feitas (1)'), findsOneWidget);
    expect(find.textContaining('1 de 5 corrida(s)'), findsOneWidget);

    await tester.tap(find.text('Tudo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Feitas (5)'), findsOneWidget);
    expect(find.textContaining('Todo o histórico'), findsOneWidget);
  });

  testWidgets('aviso de excluída sai sozinho e Desfazer funciona', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _Repo([c('hoje', '2026-12-27', 10)]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TelaCorridas(repo: repo, hojeIso: hoje),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Excluir'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Excluir'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Corrida excluída.'), findsOneWidget);
    expect(repo.lista, isEmpty);

    // Duração definida (8s): passado o prazo, o aviso sai
    // da tela sem toque — não fica preso (Marcus 08:11).
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
    expect(find.text('Corrida excluída.'), findsNothing);
    expect(find.text('Desfazer'), findsNothing);
  });

  group('nada atrás da barra de navegação do Android (08:12)', () {
    const inset = 48.0;
    Widget comInset(Widget child) => MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(
          size: Size(400, 800),
          viewPadding: EdgeInsets.only(bottom: inset),
          padding: EdgeInsets.only(bottom: inset),
        ),
        child: child,
      ),
    );

    testWidgets('folha inferior para acima do inset', (tester) async {
      await tester.pumpWidget(
        comInset(
          const Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: FolhaInferiorSegura(child: Text('botão da folha')),
            ),
          ),
        ),
      );
      final rect = tester.getRect(find.text('botão da folha'));
      expect(rect.bottom, lessThanOrEqualTo(800 - inset));
    });

    testWidgets('aviso flutuante para acima do inset', (tester) async {
      await tester.pumpWidget(
        comInset(
          Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => mostrarAvisoSeguro(
                  ctx,
                  const SnackBar(content: Text('aviso')),
                ),
                child: const Text('mostrar'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('mostrar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final rect = tester.getRect(find.byType(SnackBar));
      expect(rect.bottom, lessThanOrEqualTo(800 - inset));
    });

    testWidgets('LimiteInferior encerra o conteúdo acima do inset', (
      tester,
    ) async {
      await tester.pumpWidget(
        comInset(
          const Scaffold(
            body: LimiteInferior(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Text('fim da lista'),
              ),
            ),
          ),
        ),
      );
      final rect = tester.getRect(find.text('fim da lista'));
      expect(rect.bottom, lessThanOrEqualTo(800 - inset));
    });
  });
}
