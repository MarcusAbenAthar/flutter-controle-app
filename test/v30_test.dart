import 'dart:convert';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/backup.dart';
import 'package:controle/services/comandos.dart';
import 'package:controle/services/copiloto.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:controle/services/relatorios.dart';
import 'package:controle/services/remocao_retroativo.dart';
import 'package:controle/services/repository.dart';
import 'package:controle/services/voz_parser.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// v30: feedback real do Marcus em vídeo (24/12) — retroativo
/// sem km distorcendo métricas, projeção de 1 dia, R$/km sem
/// rótulo, monitoramento desligado por ele em casa — e a
/// decisão seguinte: apagar o retroativo do app.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('métricas operacionais x histórico importado', () {
    // Cenário do vídeo, reduzido: ano importado sem km/despesas
    // + poucos dias reais com km.
    final dias = [
      const Lancamento(
          data: '2026-08-10', bruto: 30000, bonus: 2000,
          origemImportada: 'Uber'),
      const Lancamento(
          data: '2026-12-19', bruto: 400, bonus: 50, km: 200,
          combustivel: 80, alimentacao: 20),
      const Lancamento(
          data: '2026-12-23', bruto: 480, km: 272.8,
          combustivel: 37.74),
    ];

    test('importado fora de lucro, margem, custo/km e R\$/km', () {
      final kpis =
          calcularKpis(agruparPorPeriodo(dias, PeriodoRelatorio.anual));
      // Operacional: só 19 e 23/12.
      expect(kpis.faturamento, closeTo(930, 0.001));
      expect(kpis.liquido, closeTo(930 - 137.74, 0.001));
      expect(kpis.km, closeTo(472.8, 0.001));
      expect(kpis.margem, closeTo((930 - 137.74) / 930 * 100, 0.01));
      expect(kpis.margem, lessThan(90)); // nunca os 99,1% do vídeo
      expect(kpis.custoKm, closeTo(137.74 / 472.8, 0.001));
      expect(kpis.eficiencia, closeTo(880 / 472.8, 0.001));
      expect(kpis.diasCompletos, 2);
      // Histórico separado e rotulável.
      expect(kpis.faturamentoImportado, closeTo(32000, 0.001));
      expect(kpis.diasImportados, 1);
      expect(kpis.diasSemKm, 1);
    });

    test('comparativo semanal só dia completo', () {
      final c = calcularComparativoSemanal([
        const Lancamento(
            data: '2026-12-22', bruto: 5000, origemImportada: 'Uber'),
        const Lancamento(
            data: '2026-12-23', bruto: 480, km: 272.8,
            combustivel: 37.74),
        const Lancamento(
            data: '2026-12-16', bruto: 400, km: 200, combustivel: 80),
      ], '2026-12-24');
      expect(c.atual.liquido, closeTo(480 - 37.74, 0.001));
      expect(c.atual.custoKm, closeTo(37.74 / 272.8, 0.001));
      expect(c.atual.diasCompletos, 1);
      expect(c.anterior.diasCompletos, 1);
    });

    test('voz: líquido/R\$/km do período sem importado dentro', () {
      const config = ConfigMotorista();
      final liq = resumirPeriodo(
          dias, config, PeriodoConsulta.mesAtual, '2026-12-24',
          metrica: MetricaConsulta.liquido);
      expect(liq, contains('dias completos'));
      final comImportadoNoMes = [
        ...dias,
        const Lancamento(
            data: '2026-12-10', bruto: 32000,
            origemImportada: 'Uber'),
      ];
      final ano = resumirPeriodo(comImportadoNoMes, config,
          PeriodoConsulta.mesAtual, '2026-12-24',
          metrica: MetricaConsulta.liquido);
      expect(ano, contains('fora do líquido'));
      expect(ano, contains('32.000'));
      final rsKm = resumirPeriodo(comImportadoNoMes, config,
          PeriodoConsulta.mesAtual, '2026-12-24',
          metrica: MetricaConsulta.rsKm);
      expect(rsKm, contains('só apps'));
      expect(rsKm, contains('com particular'));
    });
  });

  group('copiloto: base fraca e R\$/km rotulados', () {
    const config = ConfigMotorista(custoCarroSemana: 935);

    test('1 dia trabalhado não projeta sobra (cenário do vídeo)', () {
      // 23/12: bruto 530,93, combustível 37,74, faltam 441,81
      // contra carro+combustível; projeção antiga dizia sobra
      // de R$ 1.037,76 com ritmo de 1 dia.
      final aviso = calcularCopiloto([
        const Lancamento(
            data: '2026-12-23', bruto: 480.93, bonus: 50, km: 272.8,
            combustivel: 37.74),
      ], config, '2026-12-24').ritmoPagamento;
      expect(aviso.texto, contains('Base fraca para projetar'));
      expect(aviso.texto, contains('1 dia trabalhado'));
      expect(aviso.texto, contains('faltam R\$ 441,81'));
      expect(aviso.texto, isNot(contains('sobra')));
      expect(aviso.detalhe, contains('bruto do ciclo'));
      expect(aviso.detalhe, contains('não é saldo em conta'));
    });

    test('3+ dias trabalhados projeta normalmente', () {
      final aviso = calcularCopiloto([
        const Lancamento(
            data: '2026-12-22', bruto: 400, combustivel: 40, km: 200),
        const Lancamento(
            data: '2026-12-23', bruto: 400, combustivel: 40, km: 200),
        const Lancamento(
            data: '2026-12-24', bruto: 400, combustivel: 40, km: 200),
      ], config, '2026-12-24').ritmoPagamento;
      expect(aviso.texto, contains('sobra'));
      expect(aviso.texto, isNot(contains('Base fraca')));
    });

    test('R\$/km apps e com particular, os dois rotulados', () {
      // 480,93 apps + 50 particular em 272,8 km: 1,76 x 1,95.
      final dias = [
        const Lancamento(data: '2026-12-16', bruto: 400, km: 200),
        const Lancamento(
            data: '2026-12-23', bruto: 480.93, bonus: 50, km: 272.8),
      ];
      final r = calcularRsKmCiclo(dias, config, '2026-12-24')!;
      expect(r.atual, closeTo(1.76, 0.01));
      expect(r.atualComParticular, closeTo(1.95, 0.01));
      final aviso = calcularCopiloto(dias, config, '2026-12-24').rsKmCiclo;
      expect(aviso.texto, contains('só apps'));
      expect(aviso.texto, contains('com particular'));
      expect(aviso.detalhe, contains('só dias com km lançado'));
    });
  });

  group('monitoramento: desligado por você x sem sinal', () {
    test('desligado com registro de quem/quando', () {
      final agora = DateTime(2026, 12, 24, 4, 38);
      final estado = estadoLeitorDeMapa({
        'servicoAtivo': true,
        'monitoramentoLigado': false,
        'heartbeatMs': agora.millisecondsSinceEpoch,
        'monitoramentoAlteradoMs':
            DateTime(2026, 12, 24, 4, 30).millisecondsSinceEpoch,
        'monitoramentoOrigem': 'app',
      });
      final texto = textoSinalVida(estado, agora);
      expect(texto, contains('Monitoramento desligado'));
      expect(texto, contains('Desligado por você'));
      expect(texto, contains('04:30'));
      expect(texto, contains('aqui no app'));
      expect(texto, isNot(contains('sem sinal desde')));
    });

    test('ligado mas sem sinal é outro texto', () {
      final agora = DateTime(2026, 12, 24, 4, 38);
      final estado = estadoLeitorDeMapa({
        'servicoAtivo': true,
        'monitoramentoLigado': true,
        'heartbeatMs':
            DateTime(2026, 12, 23, 20, 0).millisecondsSinceEpoch,
      });
      final texto = textoSinalVida(estado, agora);
      expect(texto, contains('sem sinal desde'));
      expect(texto, isNot(contains('Desligado por você')));
    });

    test('padrão sem registro nasce ligado (atualização preserva)',
        () {
      final estado = estadoLeitorDeMapa({'servicoAtivo': true});
      expect(estado.monitoramentoLigado, isTrue);
    });
  });

  group('remoção do retroativo (decisão 24/12)', () {
    // Storage nativo simulado em memória.
    final store = <String, String>{};
    setUp(() {
      store.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('br.com.marcusaben.controle/storage'),
        (call) async {
          final args = call.arguments as Map;
          if (call.method == 'get') return store[args['key']];
          if (call.method == 'set') {
            store[args['key'] as String] = args['value'] as String;
            return null;
          }
          if (call.method == 'setMany') {
            (args['values'] as Map).forEach((k, v) {
              store[k as String] = v as String;
            });
            return null;
          }
          return null;
        },
      );
    });

    Future<void> semear(LocalRepository repo) async {
      // Manual de dezembro com km: intocado.
      await repo.salvarLancamento(const Lancamento(
          data: '2026-12-23', bruto: 480.93, bonus: 50, km: 272.8,
          combustivel: 37.74));
      await repo.restaurarCorrida(const Corrida(
          data: '2026-12-23', hora: '10:00', valor: 40,
          origem: 'Uber', automatica: true, id: 'auto-1'));
      // Dia importado puro.
      await repo.salvarLancamento(const Lancamento(
          data: '2026-08-10', bruto: 300, bonus: 20,
          origemImportada: 'Uber'));
      await repo.restaurarCorrida(const Corrida(
          data: '2026-08-10', hora: '09:00', valor: 300,
          origem: 'Uber', id: 'imp-uber-1', importada: true));
      // Dia substituído: km/despesas manuais preservados na
      // importação, bônus sobrescrito pelo do PDF.
      await repo.salvarLancamento(const Lancamento(
          data: '2026-12-19', bruto: 200, bonus: 15, km: 180,
          combustivel: 60, alimentacao: 25,
          origemImportada: 'Uber'));
      await repo.restaurarCorrida(const Corrida(
          data: '2026-12-19', hora: '08:00', valor: 200,
          origem: 'Uber', id: 'imp-uber-2', importada: true));
      // Semeia direto no storage: na v31 não há mais caminho
      // de gravar resumo/registro importado pelo app.
      store['resumos_importados_v1'] = jsonEncode([
        const ResumoMensalImportado(
                origem: '99', anoMes: '2026-11', bruto: 1755.75,
                liquido: 1369.38, corridas: 69)
            .toJson()
      ]);
      store['registros_importacao_v1'] = jsonEncode([
        const RegistroImportacao(
                chave: 'uber:2026-08-03', origem: 'Uber',
                inicio: '2026-08-03', fim: '2026-08-10',
                total: 320, quantidade: 10, importadoEmMs: 1)
            .toJson()
      ]);
    }

    test('apaga só o importado; manual e substituído preservados',
        () async {
      final repo = LocalRepository();
      await semear(repo);
      final r = await repo.removerRetroativoImportado();
      expect(r.corridasRemovidas, 2);
      expect(r.diasRemovidos, 1);
      expect(r.diasRestaurados, 1);
      expect(r.resumosRemovidos, 1);
      expect(r.registrosRemovidos, 1);
      expect(r.diasBonusNaoRestauravel, 2);
      expect(r.aviso, contains('Histórico retroativo removido'));
      expect(r.aviso, contains('não deu pra restaurar'));

      final dias = await repo.listarLancamentos();
      expect(dias.map((d) => d.data),
          containsAll(['2026-12-23', '2026-12-19']));
      expect(dias.any((d) => d.data == '2026-08-10'), isFalse);
      final manual = dias.firstWhere((d) => d.data == '2026-12-23');
      expect(manual.bruto, 480.93);
      expect(manual.bonus, 50);
      expect(manual.km, 272.8);
      final restaurado = dias.firstWhere((d) => d.data == '2026-12-19');
      expect(restaurado.km, 180); // km manual preservado
      expect(restaurado.combustivel, 60);
      expect(restaurado.alimentacao, 25);
      expect(restaurado.bruto, 0); // parte importada fora
      expect(restaurado.bonus, 0);
      expect(restaurado.origemImportada, '');

      final corridas = await repo.listarTodasCorridas();
      expect(corridas.length, 1);
      expect(corridas.single.id, 'auto-1'); // leitor fica
      expect(await repo.listarResumosImportados(), isEmpty);
      expect(await repo.listarRegistrosImportacao(), isEmpty);
    });

    test('segunda abertura não repete: nada mais a remover',
        () async {
      final repo = LocalRepository();
      await semear(repo);
      await repo.removerRetroativoImportado();
      final r2 = await repo.removerRetroativoImportado();
      expect(r2.removeuAlgo, isFalse);
      final plano = planejarRemocaoRetroativo(
          await repo.listarLancamentos(),
          await repo.listarTodasCorridas());
      expect(plano.corridasRemovidas, 0);
      expect(plano.datasRemovidas, isEmpty);
    });

    test('backup antigo não ressuscita o retroativo', () async {
      final repo = LocalRepository();
      await semear(repo);
      final backupAntes = await montarBackup(repo);
      await repo.removerRetroativoImportado();
      // Marca da remoção, como a primeira abertura grava.
      store['retroativo_removido_v30'] = 'feito';
      final r = await importarBackup(repo, backupAntes);
      expect(r.diasImportados, 0);
      expect(await repo.listarResumosImportados(), isEmpty);
      expect(await repo.listarRegistrosImportacao(), isEmpty);
      final corridas = await repo.listarTodasCorridas();
      expect(corridas.any((c) => c.importada), isFalse);
      final dias = await repo.listarLancamentos();
      expect(dias.any((d) => d.importado), isFalse);
      // Backup novo, depois da remoção, nasce limpo.
      final backupDepois = await montarBackup(repo);
      final json = jsonDecode(backupParaJson(backupDepois))
          as Map<String, dynamic>;
      expect(json.containsKey('resumosImportados'), isFalse);
      expect(json.containsKey('registrosImportacao'), isFalse);
    });
    test('v31: backup antigo não ressuscita nem sem marca local',
        () async {
      // Aparelho novo/reinstalado: sem marca de remoção, backup
      // da época da v29 não pode trazer o retroativo de volta —
      // o importador foi removido na v31.
      final repo = LocalRepository();
      await semear(repo);
      final backupAntes = await montarBackup(repo);
      store.clear();
      final repoNovo = LocalRepository();
      final r = await importarBackup(repoNovo, backupAntes);
      expect(r.diasImportados, 1); // só o dia manual 23/12
      expect(await repoNovo.listarResumosImportados(), isEmpty);
      expect(await repoNovo.listarRegistrosImportacao(), isEmpty);
      final dias = await repoNovo.listarLancamentos();
      expect(dias.any((d) => d.importado), isFalse);
      final corridas = await repoNovo.listarTodasCorridas();
      expect(corridas.any((c) => c.importada), isFalse);
    });
  });
}
