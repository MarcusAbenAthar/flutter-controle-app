import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/screens/tela_corridas.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:controle/services/repository.dart';

/// v75 frente B (Marcus 28/12): cancelamento automático pela
/// regra do cronômetro, exclusão manual com Desfazer na aba
/// Corridas e identidade da corrida manual.
void main() {
  const pacote99 = 'com.app99.driver';
  DateTime h(int mm) => DateTime(2026, 12, 28, 10, mm);
  int ms(int mm) => h(mm).millisecondsSinceEpoch;

  Corrida rascunho({
    int tempoIdaMin = 12,
    int tempoEstimadoMin = 20,
    int atualizadaMin = 3,
    double valor = 18,
    String categoria = '99Pop',
  }) => Corrida(
    data: '2026-12-28',
    hora: '10:00',
    valor: valor,
    origem: '99',
    categoria: categoria,
    id: 'auto-1-99',
    automatica: true,
    status: 'rascunho',
    sessaoId: 's1-99',
    kmIda: 3,
    kmDestino: 8,
    inicioMs: ms(0),
    atualizadaMs: ms(atualizadaMin),
    valorDoCard: true,
    tempoEstimadoMin: tempoEstimadoMin,
    tempoIdaMin: tempoIdaMin,
  );

  group('decisão do cronômetro (pura)', () {
    test('exemplo do Marcus: embarque a 5 min, aceite novo aos 2 '
        'sem embarcar = cancelada', () {
      final d = decidirFechamentoPorAceiteNovo(
        anterior: rascunho(tempoIdaMin: 5, atualizadaMin: 1),
        aceiteNovoMs: ms(2),
        aceiteForte: true,
      );
      expect(d, DecisaoAceiteNovo.canceladaAntesEmbarque);
    });

    test('sinal de andamento na janela do embarque não condena', () {
      final d = decidirFechamentoPorAceiteNovo(
        anterior: rascunho(tempoIdaMin: 12, atualizadaMin: 11),
        aceiteNovoMs: ms(11),
        aceiteForte: true,
      );
      expect(d, DecisaoAceiteNovo.sinalAndamento);
    });

    test('aceite não forte nunca cancela', () {
      final d = decidirFechamentoPorAceiteNovo(
        anterior: rascunho(tempoIdaMin: 12, atualizadaMin: 1),
        aceiteNovoMs: ms(2),
        aceiteForte: false,
      );
      expect(d, DecisaoAceiteNovo.aceiteNaoForte);
    });

    test('taxa de cancelamento paga se mantém marcada', () {
      final anterior = rascunho(categoria: '99Pop • cancelamento');
      final d = decidirFechamentoPorAceiteNovo(
        anterior: anterior,
        aceiteNovoMs: ms(2),
        aceiteForte: true,
      );
      expect(d, DecisaoAceiteNovo.taxaCancelamento);
      final fechada = fecharAnteriorPorAceiteNovo(
        anterior,
        aceiteNovoMs: ms(2),
        aceiteForte: true,
      );
      expect(fechada.status, 'fechada');
      expect(fechada.valorConfirmado, anterior.valor);
      expect(fechada.categoria, contains('cancelamento'));
    });
  });

  group('aceite novo forte fecha a anterior (integração)', () {
    ResultadoProcessamento aceitarOutra(Corrida anterior, int aceiteMin) =>
        processarEventosLeituraDetalhado(
          existentes: [anterior],
          eventos: [
            EventoLeitura(
              quando: h(aceiteMin),
              pacote: pacote99,
              textos: const ['Corrida aceita'],
            ),
          ],
        );

    test('antes do embarque plausível: anterior cancelada, fora '
        'do bruto, valor mantido pra reverter', () {
      final r = aceitarOutra(rascunho(), 6);
      final anterior = r.tocadas.firstWhere((c) => c.id == 'auto-1-99');
      expect(anterior.status, 'cancelada');
      expect(anterior.valor, 18);
      expect(anterior.valorConfirmado, 0);
      expect(anterior.reajusteAConfirmar, isFalse);
      expect(r.avisos.join('\n'), contains('anterior cancelada'));
      // A nova nasceu separada.
      expect(r.tocadas.where((c) => c.status == 'rascunho'), hasLength(1));
    });

    test('encadeada na janela final fecha provisória como hoje', () {
      final r = aceitarOutra(
        rascunho(tempoIdaMin: 5, tempoEstimadoMin: 20, atualizadaMin: 16),
        17,
      );
      final anterior = r.tocadas.firstWhere((c) => c.id == 'auto-1-99');
      expect(anterior.status, 'fechada');
      expect(anterior.reajusteAConfirmar, isTrue);
      expect(anterior.valorConfirmado, 0);
    });

    test('zona cinzenta mantém provisório atual', () {
      final r = aceitarOutra(
        rascunho(tempoIdaMin: 5, tempoEstimadoMin: 30, atualizadaMin: 3),
        8,
      );
      final anterior = r.tocadas.firstWhere((c) => c.id == 'auto-1-99');
      expect(anterior.status, 'fechada');
      expect(anterior.reajusteAConfirmar, isTrue);
    });

    test('sem tempo de ida, relógio sozinho não condena', () {
      final r = aceitarOutra(rascunho(tempoIdaMin: 0), 6);
      final anterior = r.tocadas.firstWhere((c) => c.id == 'auto-1-99');
      expect(anterior.status, 'fechada');
      expect(anterior.reajusteAConfirmar, isTrue);
    });
  });

  group('impacto da exclusão', () {
    Corrida base({
      String status = 'fechada',
      String origem = '99',
      bool reajuste = false,
    }) => Corrida(
      data: '2026-12-28',
      hora: '10:00',
      valor: 20,
      origem: origem,
      status: status,
      reajusteAConfirmar: reajuste,
    );

    test('confirmada sai do bruto do dia', () {
      expect(
        textoImpactoExclusao(base(), '28/12'),
        'Sai R\$ 20,00 do bruto de 28/12.',
      );
    });

    test('provisória/agendada/cancelada fora do bruto', () {
      for (final c in [
        base(reajuste: true),
        base(status: 'agendada'),
        base(status: 'cancelada'),
      ]) {
        expect(
          textoImpactoExclusao(c, '28/12'),
          'Está fora do bruto, apagar não muda o dia.',
        );
      }
    });

    test('particular sai do particular, não do bruto', () {
      expect(
        textoImpactoExclusao(base(origem: 'Particular'), '28/12'),
        contains('do particular de 28/12'),
      );
    });
  });

  group('repository: identidade manual, exclusão e fechamento', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('br.com.marcusaben.controle/storage');
    final storage = <String, String>{};

    setUp(() {
      storage.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            final args = Map<Object?, Object?>.from(call.arguments as Map);
            switch (call.method) {
              case 'get':
                return storage[args['key'] as String];
              case 'set':
                storage[args['key'] as String] = args['value'] as String;
                return null;
              case 'setMany':
                storage.addAll(Map<String, String>.from(args['values'] as Map));
                return null;
              default:
                throw MissingPluginException();
            }
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    void semear({
      required List<Corrida> corridas,
      required double bruto,
      FechamentoDia? fechamento,
    }) {
      storage['corridas_v1'] = jsonEncode(
        corridas.map((c) => c.toJson()).toList(),
      );
      storage['lancamentos_v1'] = jsonEncode([
        Lancamento(data: '2026-12-28', bruto: bruto, km: 10).toJson(),
      ]);
      if (fechamento != null) {
        storage['fechamentos_v1'] = jsonEncode([fechamento.toJson()]);
      }
    }

    const manualLegada = Corrida(
      data: '2026-12-28',
      hora: '09:30',
      valor: 20,
      origem: 'Uber',
    );

    test('editar manual legada sem id não duplica nem soma de novo', () async {
      semear(corridas: [manualLegada], bruto: 20);
      final repo = LocalRepository();
      await repo.registrarCorridaAutomatica(manualLegada.copiarCom(valor: 25));
      final corridas = await repo.listarTodasCorridas();
      expect(corridas, hasLength(1));
      expect(corridas.single.valor, 25);
      // Identidade estável = chaveDedupe original.
      expect(corridas.single.id, manualLegada.chaveDedupe);
      final lancamentos = await repo.listarLancamentos();
      expect(lancamentos.single.bruto, 25);
    });

    test('manual nova nasce com identidade', () async {
      semear(corridas: const [], bruto: 0);
      final repo = LocalRepository();
      await repo.adicionarCorrida(manualLegada);
      final corridas = await repo.listarTodasCorridas();
      expect(corridas.single.id, manualLegada.chaveDedupe);
      expect((await repo.listarLancamentos()).single.bruto, 20);
    });

    test('excluir confirmada tira do bruto e recalcula o '
        'fechamento; desfazer restaura os dois', () async {
      semear(
        corridas: [manualLegada],
        bruto: 20,
        fechamento: const FechamentoDia(
          data: '2026-12-28',
          kmFinal: 12345,
          brutoAcumulado: 20,
          qtdCorridas: 1,
        ),
      );
      final repo = LocalRepository();
      await repo.excluirCorrida(manualLegada);
      expect(await repo.listarTodasCorridas(), isEmpty);
      expect((await repo.listarLancamentos()).single.bruto, 0);
      var fechamento = (await repo.listarFechamentos()).single;
      expect(fechamento.brutoAcumulado, 0);
      expect(fechamento.qtdCorridas, 0);
      expect(fechamento.kmFinal, 12345);

      // Desfazer = registrar a cópia de volta.
      await repo.registrarCorridaAutomatica(
        corridaComId(manualLegada, manualLegada.chaveDedupe),
      );
      expect(await repo.listarTodasCorridas(), hasLength(1));
      expect((await repo.listarLancamentos()).single.bruto, 20);
      fechamento = (await repo.listarFechamentos()).single;
      expect(fechamento.brutoAcumulado, 20);
      expect(fechamento.qtdCorridas, 1);
    });

    test('excluir provisória não muda o bruto', () async {
      final provisoria = rascunho().copiarCom(
        status: 'fechada',
        reajusteAConfirmar: true,
      );
      semear(corridas: [provisoria], bruto: 50);
      final repo = LocalRepository();
      await repo.excluirCorrida(provisoria);
      expect(await repo.listarTodasCorridas(), isEmpty);
      expect((await repo.listarLancamentos()).single.bruto, 50);
    });
  });

  group('aba Corridas: excluir com confirmação e Desfazer', () {
    const channel = MethodChannel('br.com.marcusaben.controle/storage');
    final storage = <String, String>{};

    setUp(() {
      storage.clear();
      final hoje = DateTime.now();
      final dataHoje =
          '${hoje.year.toString().padLeft(4, '0')}-${hoje.month.toString().padLeft(2, '0')}-${hoje.day.toString().padLeft(2, '0')}';
      final corrida = Corrida(
        data: dataHoje,
        hora: '09:30',
        valor: 20,
        origem: 'Uber',
        id: 'manual:$dataHoje|09:30|20.00|Uber',
      );
      storage['corridas_v1'] = jsonEncode([corrida.toJson()]);
      storage['lancamentos_v1'] = jsonEncode([
        Lancamento(data: dataHoje, bruto: 20, km: 10).toJson(),
      ]);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            final args = Map<Object?, Object?>.from(call.arguments as Map);
            switch (call.method) {
              case 'get':
                return storage[args['key'] as String];
              case 'set':
                storage[args['key'] as String] = args['value'] as String;
                return null;
              case 'setMany':
                storage.addAll(Map<String, String>.from(args['values'] as Map));
                return null;
              default:
                throw MissingPluginException();
            }
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    testWidgets('confirmada: diálogo diz o impacto, exclui e '
        'Desfazer restaura bruto e registro', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = LocalRepository();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TelaCorridas(repo: repo)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ListTile));
      await tester.pumpAndSettle();
      expect(find.text('Excluir'), findsOneWidget);
      await tester.tap(find.text('Excluir'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Sai R\$ 20,00 do bruto de '),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Excluir'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Corrida excluída.'), findsOneWidget);
      expect(await repo.listarTodasCorridas(), isEmpty);
      expect((await repo.listarLancamentos()).single.bruto, 0);

      await tester.tap(find.text('Desfazer'));
      await tester.pumpAndSettle();
      expect(await repo.listarTodasCorridas(), hasLength(1));
      expect((await repo.listarLancamentos()).single.bruto, 20);
    });
  });
}
