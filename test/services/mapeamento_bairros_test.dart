import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/screens/tela_corridas.dart';
import 'package:controle/screens/tela_mapa_bairros.dart';
import 'package:controle/services/mapeamento_bairros.dart';
import 'package:controle/services/remocao_retroativo.dart';
import 'package:controle/services/repository.dart';

class _FakeRepoMapeamento implements ControleRepository {
  List<Corrida> corridas;
  _FakeRepoMapeamento(this.corridas);

  @override
  Future<List<Corrida>> listarTodasCorridas() async => List.of(corridas);

  @override
  Future<void> registrarCorridaAutomatica(Corrida c) async {
    final idx = corridas.indexWhere(
      (e) =>
          (c.id.isNotEmpty && e.id == c.id) ||
          (c.sessaoId.isNotEmpty && e.sessaoId == c.sessaoId),
    );
    if (idx >= 0) {
      corridas[idx] = c;
    } else {
      corridas.add(c);
    }
  }

  @override
  Future<void> adicionarCorrida(Corrida c) async => corridas.add(c);

  @override
  Future<ConfigMotorista> carregarConfig() async => const ConfigMotorista();

  @override
  Future<void> excluirCorrida(Corrida c) async {}

  @override
  Future<void> excluirLancamento(String data) async {}

  @override
  Future<FechamentoDia?> fecharDia(String data, double kmFinal) async => null;

  @override
  Future<void> limparTodosDados() async {}

  @override
  Future<List<Corrida>> listarCorridas(String data) async =>
      corridas.where((c) => c.data == data).toList();

  @override
  Future<List<FechamentoDia>> listarFechamentos() async => const [];

  @override
  Future<List<Lancamento>> listarLancamentos() async => const [];

  @override
  Future<List<RegistroImportacao>> listarRegistrosImportacao() async =>
      const [];

  @override
  Future<List<ResumoMensalImportado>> listarResumosImportados() async =>
      const [];

  @override
  Future<SnapshotControle> obterSnapshot() async => SnapshotControle(
    lancamentos: const [],
    corridas: corridas,
    fechamentos: const [],
    resumosImportados: const [],
    registrosImportacao: const [],
    config: const ConfigMotorista(),
  );

  @override
  Future<ResultadoRemocaoRetroativo> removerRetroativoImportado() async =>
      const ResultadoRemocaoRetroativo();

  @override
  Future<void> restaurarCorrida(Corrida c) async {}

  @override
  Future<bool> restaurarCorridaSeAusente(Corrida c) async => false;

  @override
  Future<void> restaurarFechamento(FechamentoDia f) async {}

  @override
  Future<bool> restaurarFechamentoSeAusente(FechamentoDia f) async => false;

  @override
  Future<void> salvarConfig(ConfigMotorista c) async {}

  @override
  Future<void> salvarLancamento(Lancamento l) async {}

  @override
  Future<bool> salvarLancamentoSeAusente(Lancamento l) async => false;

  @override
  Future<bool> sincronizarRemocaoRetroativo() async => true;
}

void main() {
  group('calcularMapaBairros', () {
    final inicioPico = DateTime(2026, 12, 27, 19, 0).millisecondsSinceEpoch;
    final fimPico = DateTime(2026, 12, 27, 19, 30).millisecondsSinceEpoch;

    final amostra = <Corrida>[
      Corrida(
        id: 'c1',
        data: '2026-12-27',
        hora: '19:00',
        valor: 30.0,
        origem: 'Uber',
        automatica: true,
        status: 'fechada',
        kmIda: 1.0,
        kmDestino: 9.0,
        tempoMin: 25,
        inicioMs: inicioPico,
        fimMs: fimPico,
        bairroEmbarque: 'Cambuí',
        cidadeEmbarque: 'Campinas',
        bairroDestino: 'Centro',
        cidadeDestino: 'Campinas',
      ),
      const Corrida(
        id: 'c2',
        data: '2026-12-27',
        hora: '08:15',
        valor: 24.0,
        origem: '99',
        automatica: true,
        status: 'fechada',
        kmIda: 2.0,
        kmDestino: 10.0,
        tempoMin: 30,
        bairroEmbarque: 'Taquaral',
        cidadeEmbarque: 'Campinas',
        bairroDestino: 'Cambuí',
        cidadeDestino: 'Campinas',
      ),
      const Corrida(
        id: 'c3',
        data: '2026-12-26',
        hora: '19:40',
        valor: 18.0,
        origem: 'Uber',
        automatica: true,
        status: 'fechada',
        kmDestino: 6.0,
        tempoMin: 15,
        bairroEmbarque: 'Cambuí',
        cidadeEmbarque: 'Campinas',
        bairroDestino: 'Barão Geraldo',
        cidadeDestino: 'Campinas',
      ),
      // Deve ser ignorada (agendada)
      const Corrida(
        id: 'c4',
        data: '2026-12-28',
        hora: '07:00',
        valor: 80.0,
        origem: 'Uber',
        automatica: true,
        status: 'agendada',
        kmDestino: 20.0,
        bairroEmbarque: 'Cambuí',
      ),
      // Deve ser ignorada (reajuste a confirmar -> valorConfirmado == 0)
      const Corrida(
        id: 'c5',
        data: '2026-12-27',
        hora: '14:00',
        valor: 50.0,
        origem: '99',
        automatica: true,
        status: 'fechada',
        kmDestino: 10.0,
        reajusteAConfirmar: true,
        bairroEmbarque: 'Centro',
      ),
    ];

    test(
      'agrega chamadas, R\$/km, R\$/hora, R\$/chamada e apps sem duplicar totais',
      () {
        final res = calcularMapaBairros(amostra);

        expect(res.totalCorridasConsideradas, 3);
        expect(res.corridasComEmbarque, 3);
        expect(res.corridasComDestino, 3);

        // Totais: 30 + 24 + 18 = 72; km: 10 + 12 + 6 = 28; min: 30 + 30 + 15 = 75 (1.25h)
        expect(res.totais.ganhoTotal, closeTo(72.0, 0.001));
        expect(res.totais.kmTotal, closeTo(28.0, 0.001));
        expect(res.totais.tempoTotalMin, 75);
        expect(res.totais.ganhoPorChamada, closeTo(24.0, 0.001));
        expect(res.totais.ganhoPorKm, closeTo(72.0 / 28.0, 0.001));
        expect(res.totais.ganhoPorHora, closeTo(72.0 / 1.25, 0.001));

        // Ranking padrão (maiorFluxo, embarque): Cambuí (2) > Taquaral (1)
        expect(res.bairros.map((b) => b.bairro).toList(), [
          'Cambuí',
          'Taquaral',
        ]);
        final cambui = res.bairros.first;
        expect(cambui.chamadasEmbarque, 2);
        expect(cambui.chamadasDestino, 1);
        expect(cambui.embarque.ganhoTotal, closeTo(48.0, 0.001));
        expect(cambui.embarque.kmTotal, closeTo(16.0, 0.001));
        expect(cambui.embarque.ganhoPorKm, closeTo(3.0, 0.001));
        // 30min (real c1) + 15min (tempoMin c3) = 45min = 0.75h -> 48 / 0.75 = 64/h
        expect(cambui.embarque.ganhoPorHora, closeTo(64.0, 0.001));
        expect(cambui.chamadasPorApp['Uber'], 2);
        expect(cambui.chamadasPorApp['99'], 1);
        expect(cambui.horaPico, 19);
        expect(cambui.faixaMaisMovimentada, FaixaHoraria.noitePico);
      },
    );

    test(
      'não duplica contagem no papel todos quando embarque e destino são no mesmo bairro',
      () {
        const mesmaOrigemDestino = [
          Corrida(
            id: 'm1',
            data: '2026-12-27',
            hora: '10:00',
            valor: 25.0,
            origem: 'Uber',
            automatica: true,
            status: 'fechada',
            kmDestino: 5.0,
            tempoMin: 15,
            bairroEmbarque: 'Cambuí',
            cidadeEmbarque: 'Campinas',
            bairroDestino: 'Cambuí',
            cidadeDestino: 'Campinas',
          ),
        ];

        final res = calcularMapaBairros(
          mesmaOrigemDestino,
          papel: PapelBairro.todos,
        );
        final cambui = res.bairros.single;
        expect(cambui.chamadasEmbarque, 1);
        expect(cambui.chamadasDestino, 1);
        expect(cambui.totalChamadas, 1);
        expect(cambui.metricaPara(PapelBairro.todos).chamadas, 1);
        expect(
          cambui.metricaPara(PapelBairro.todos).ganhoTotal,
          closeTo(25.0, 0.001),
        );
        expect(
          cambui.metricaPara(PapelBairro.todos).kmTotal,
          closeTo(5.0, 0.001),
        );
        expect(cambui.metricaPara(PapelBairro.todos).tempoTotalMin, 15);
      },
    );

    test('separa bairros homônimos por cidade e filtra por cidade', () {
      const homonimos = [
        Corrida(
          id: 'h1',
          data: '2026-12-27',
          hora: '11:00',
          valor: 30.0,
          origem: 'Uber',
          automatica: true,
          status: 'fechada',
          kmDestino: 10.0,
          tempoMin: 20,
          bairroEmbarque: 'Centro',
          cidadeEmbarque: 'Campinas',
          bairroDestino: 'Taquaral',
          cidadeDestino: 'Campinas',
        ),
        Corrida(
          id: 'h2',
          data: '2026-12-27',
          hora: '12:00',
          valor: 20.0,
          origem: '99',
          automatica: true,
          status: 'fechada',
          kmDestino: 5.0,
          tempoMin: 15,
          bairroEmbarque: 'Centro',
          cidadeEmbarque: 'Hortolândia',
          bairroDestino: 'Rosolen',
          cidadeDestino: 'Hortolândia',
        ),
      ];

      final todos = calcularMapaBairros(homonimos);
      expect(todos.cidadesDisponiveis, ['Campinas', 'Hortolândia']);
      expect(todos.bairros.length, 2);
      expect(todos.bairros.map((b) => '${b.bairro}|${b.cidade}').toSet(), {
        'Centro|Campinas',
        'Centro|Hortolândia',
      });

      final soHortolandia = calcularMapaBairros(
        homonimos,
        cidadeFiltro: 'Hortolândia',
      );
      expect(soHortolandia.totalCorridasConsideradas, 1);
      expect(soHortolandia.bairros.single.cidade, 'Hortolândia');
    });

    test('parada homônima entra com bairro+cidade sem fundir', () {
      const corridas = [
        Corrida(
          id: 'p1',
          data: '2026-12-30',
          hora: '08:00',
          valor: 30.0,
          origem: '99',
          automatica: true,
          status: 'fechada',
          kmDestino: 10.0,
          tempoMin: 20,
          paradas: 1,
          bairroEmbarque: 'Centro',
          cidadeEmbarque: 'Campinas',
          ufEmbarque: 'SP',
          bairrosParadas: ['Centro, Sumaré - SP'],
          bairroDestino: 'Centro',
          cidadeDestino: 'Hortolândia',
          ufDestino: 'SP',
        ),
      ];
      final res = calcularMapaBairros(corridas, papel: PapelBairro.todos);
      expect(res.bairros.map((b) => '${b.bairro}|${b.cidade}|${b.uf}').toSet(), {
        'Centro|Campinas|SP',
        'Centro|Sumaré|SP',
        'Centro|Hortolândia|SP',
      });
    });

    test(
      'trava amostra pequena: bairro com <3 chamadas não lidera ranking de R\$/km ou R\$/h',
      () {
        const corridas = [
          // Outlier com 1 corrida: R$ 10/km, R$ 120/h
          Corrida(
            id: 'out1',
            data: '2026-12-27',
            hora: '15:00',
            valor: 50.0,
            origem: 'Uber',
            automatica: true,
            status: 'fechada',
            kmDestino: 5.0,
            tempoMin: 25,
            bairroEmbarque: 'Bairro Sorte',
            cidadeEmbarque: 'Campinas',
          ),
          // Bairro consistente com 3 corridas: R$ 3/km, R$ 60/h
          Corrida(
            id: 'con1',
            data: '2026-12-27',
            hora: '16:00',
            valor: 30.0,
            origem: 'Uber',
            automatica: true,
            status: 'fechada',
            kmDestino: 10.0,
            tempoMin: 30,
            bairroEmbarque: 'Cambuí',
            cidadeEmbarque: 'Campinas',
          ),
          Corrida(
            id: 'con2',
            data: '2026-12-27',
            hora: '17:00',
            valor: 30.0,
            origem: 'Uber',
            automatica: true,
            status: 'fechada',
            kmDestino: 10.0,
            tempoMin: 30,
            bairroEmbarque: 'Cambuí',
            cidadeEmbarque: 'Campinas',
          ),
          Corrida(
            id: 'con3',
            data: '2026-12-27',
            hora: '18:00',
            valor: 30.0,
            origem: '99',
            automatica: true,
            status: 'fechada',
            kmDestino: 10.0,
            tempoMin: 30,
            bairroEmbarque: 'Cambuí',
            cidadeEmbarque: 'Campinas',
          ),
        ];

        final porRsKm = calcularMapaBairros(
          corridas,
          ordenacao: OrdenacaoBairros.melhorRsKm,
        );
        expect(porRsKm.bairros.first.bairro, 'Cambuí');
        expect(
          porRsKm.bairros.first.temAmostraMinima(PapelBairro.embarque),
          isTrue,
        );
        expect(porRsKm.bairros.last.bairro, 'Bairro Sorte');
        expect(
          porRsKm.bairros.last.temAmostraMinima(PapelBairro.embarque),
          isFalse,
        );

        final porRsHora = calcularMapaBairros(
          corridas,
          ordenacao: OrdenacaoBairros.melhorRsHora,
        );
        expect(porRsHora.bairros.first.bairro, 'Cambuí');
      },
    );

    test(
      'distingue tempo medido de estimado e não infla médias com corridas sem km/tempo',
      () {
        const corridas = [
          // Com km e tempoMin registrado: R$ 30, 10 km, 30 min.
          // v75: tempoMin pode vir da estimativa do card, então
          // NÃO conta como medido (auditoria médio 11).
          Corrida(
            id: 'm1',
            data: '2026-12-27',
            hora: '09:00',
            valor: 30.0,
            origem: 'Uber',
            automatica: true,
            status: 'fechada',
            kmDestino: 10.0,
            tempoMin: 30,
            bairroEmbarque: 'Centro',
            cidadeEmbarque: 'Campinas',
          ),
          // Sem km e só com tempo estimado: R$ 20, 0 km, 20 min estimado -> R$ 60/h
          Corrida(
            id: 'e1',
            data: '2026-12-27',
            hora: '10:00',
            valor: 20.0,
            origem: '99',
            automatica: true,
            status: 'fechada',
            tempoEstimadoMin: 20,
            bairroEmbarque: 'Centro',
            cidadeEmbarque: 'Campinas',
          ),
        ];

        final res = calcularMapaBairros(corridas);
        final centro = res.bairros.single.embarque;
        expect(centro.ganhoTotal, closeTo(50.0, 0.001));
        // R$/km usa apenas a corrida com km > 0 (30 / 10 = 3.0, e NÃO 50 / 10)
        expect(centro.ganhoPorKm, closeTo(3.0, 0.001));
        // R$/h usa ambas (50 / (50/60) = 60.0), mas sinaliza presença de estimado
        expect(centro.ganhoPorHora, closeTo(60.0, 0.001));
        expect(centro.chamadasTempoMedido, 0);
        expect(centro.chamadasTempoEstimado, 2);
        expect(centro.chamadasComKm, 1);
        expect(centro.chamadasComTempo, 2);
        expect(centro.temTempoEstimado, isTrue);
        expect(centro.somenteTempoEstimado, isTrue);
      },
    );

    test('filtra por app de origem e período', () {
      final apenas99 = calcularMapaBairros(amostra, appFiltro: '99');
      expect(apenas99.totalCorridasConsideradas, 1);
      expect(apenas99.bairros.single.bairro, 'Taquaral');
      expect(apenas99.porApp.single.app, '99');

      final dia27 = calcularMapaBairros(
        amostra,
        dataInicioIso: '2026-12-27',
        dataFimIso: '2026-12-27',
      );
      expect(dia27.totalCorridasConsideradas, 2);
    });

    test('ordena por melhor R\$/km e alterna para Destino', () {
      final porDestino = calcularMapaBairros(
        amostra,
        papel: PapelBairro.destino,
        ordenacao: OrdenacaoBairros.melhorRsKm,
      );
      expect(porDestino.bairros.map((b) => b.bairro).toList(), [
        'Centro',
        'Barão Geraldo',
        'Cambuí',
      ]);
    });

    test('calcula faixas horárias e rotas origem -> destino', () {
      final res = calcularMapaBairros(amostra);
      expect(res.horarios.length, 2);
      expect(res.horarios.first.faixa, FaixaHoraria.manhaCedo);
      expect(res.horarios.last.faixa, FaixaHoraria.noitePico);
      expect(res.horarios.last.bairroPrincipal, 'Cambuí (Campinas)');

      expect(res.rotas.length, 3);
      expect(res.rotas.first.bairroEmbarque, 'Cambuí');
    });

    test(
      'horaDaCorrida prioriza inicioMs quando disponível e faz fallback para hora',
      () {
        final ts22h = DateTime(2026, 12, 27, 22, 15).millisecondsSinceEpoch;
        final comInicioMs = Corrida(
          data: '2026-12-27',
          hora: '01:00',
          valor: 20,
          inicioMs: ts22h,
        );
        const legadoSemInicio = Corrida(
          data: '2026-12-27',
          hora: '14:30',
          valor: 20,
        );
        expect(horaDaCorrida(comInicioMs), 22);
        expect(horaDaCorrida(legadoSemInicio), 14);
      },
    );
  });

  group('UI mapeamento e edição de bairros', () {
    testWidgets(
      'TelaMapaBairros exibe amostra pequena, tempo estimado e filtro de cidade',
      (tester) async {
        final repo = _FakeRepoMapeamento(const [
          Corrida(
            id: 'r1',
            data: '2026-12-27',
            hora: '18:30',
            valor: 28.0,
            origem: 'Uber',
            automatica: true,
            status: 'fechada',
            kmDestino: 7.0,
            tempoEstimadoMin: 20,
            bairroEmbarque: 'Cambuí',
            cidadeEmbarque: 'Campinas',
            bairroDestino: 'Centro',
            cidadeDestino: 'Campinas',
          ),
        ]);

        await tester.pumpWidget(MaterialApp(home: TelaMapaBairros(repo: repo)));
        await tester.pumpAndSettle();

        expect(find.text('Mapa de bairros e horários'), findsOneWidget);
        expect(find.text('Cidade'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.textContaining('Cambuí • Campinas'),
          200,
        );
        expect(find.textContaining('Cambuí • Campinas'), findsOneWidget);
        expect(
          find.textContaining('Amostra pequena para a ordenação'),
          findsOneWidget,
        );
        expect(find.textContaining('tempo estimado/registrado'), findsWidgets);

        await tester.tap(find.text('Horários'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Noite/Pico'), findsOneWidget);

        await tester.tap(find.text('Rotas'));
        await tester.pumpAndSettle();
        expect(
          find.text('Cambuí (Campinas) → Centro (Campinas)'),
          findsOneWidget,
        );
      },
    );

    testWidgets('TelaCorridas permite editar bairroEmbarque e bairroDestino', (
      tester,
    ) async {
      final repo = _FakeRepoMapeamento([
        const Corrida(
          id: 'e1',
          data: '2026-12-27',
          hora: '10:00',
          valor: 20.0,
          origem: '99',
          automatica: true,
          status: 'fechada',
          kmDestino: 5.0,
          tempoMin: 12,
        ),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TelaCorridas(repo: repo, hojeIso: '2026-12-27')),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('99 • R\$ 20,00'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Bairro embarque'),
        'Taquaral',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Bairro destino'),
        'Centro',
      );

      await tester.tap(find.text('Salvar e confirmar'));
      await tester.pumpAndSettle();

      expect(repo.corridas.single.bairroEmbarque, 'Taquaral');
      expect(repo.corridas.single.bairroDestino, 'Centro');
    });
  });
}
