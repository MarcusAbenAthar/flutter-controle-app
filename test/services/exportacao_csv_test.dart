import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/screens/tela_corridas.dart';
import 'package:controle/services/exportacao_csv.dart';
import 'package:controle/services/remocao_retroativo.dart';
import 'package:controle/services/repository.dart';

class _FakeRepoCsv implements ControleRepository {
  final List<Corrida> corridas;
  _FakeRepoCsv(this.corridas);

  @override
  Future<List<Corrida>> listarTodasCorridas() async => corridas;
  @override
  Future<void> adicionarCorrida(Corrida c) async {}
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
  Future<List<Corrida>> listarCorridas(String data) async => const [];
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
  Future<void> registrarCorridaAutomatica(Corrida c) async {}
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
  group('gerarCsvCorridas', () {
    test(
      'inclui valor_confirmado, flags de provisório, ordena e escapa RFC4180/formula',
      () {
        const c1 = Corrida(
          data: '2026-12-27',
          hora: '19:30',
          origem: 'Uber',
          categoria: 'Comfort',
          status: 'fechada',
          valor: 32.5,
          kmIda: 1.2,
          kmDestino: 8.8,
          tempoMin: 22,
          bairroEmbarque: 'Cambuí, Norte',
          cidadeEmbarque: 'Campinas',
          ufEmbarque: 'SP',
          bairroDestino: '=SOMA(A1:A2)',
          cidadeDestino: 'Campinas',
          ufDestino: 'SP',
          paradas: 1,
          automatica: true,
        );
        const c2 = Corrida(
          data: '2026-12-26',
          hora: '08:00',
          origem: '99',
          status: 'fechada',
          valor: 15.0,
          kmDestino: 4.0,
          tempoMin: 10,
          bairroEmbarque: 'Centro',
          bairroDestino: 'Taquaral',
          reajusteAConfirmar: true,
          valorLidoDaTela: true,
        );

        // v75: padrão ';' (Excel pt-BR), linhas CRLF, colunas
        // id/confirmado/km_confirmado/tempo usado.
        final csv = gerarCsvCorridas([c1, c2], separador: ',');
        final linhas = csv.trim().split('\r\n');
        expect(linhas.length, 3);
        expect(
          linhas.first,
          'id,data,hora,origem,categoria,status,confirmado,valor,'
          'valor_confirmado,km_ida,km_destino,km_total,km_confirmado,'
          'tempo_min,tempo_usado_min,tempo_origem,bairro_embarque,'
          'cidade_embarque,uf_embarque,bairro_destino,cidade_destino,'
          'uf_destino,paradas,automatica,reajuste_a_confirmar,'
          'valor_lido_da_tela',
        );
        // Provisória: valor=15.00, mas valor_confirmado=0.00 e flags sim
        expect(linhas[1], startsWith(',2026-12-26,08:00,99,'));
        expect(linhas[1], contains(',nao,15.00,0.00,'));
        expect(linhas[1], endsWith(',0,nao,sim,sim'));
        // Confirmada: valor_confirmado=32.50 e flags nao
        expect(linhas[2], contains('"Cambuí, Norte"'));
        expect(linhas[2], contains("'=SOMA(A1:A2)"));
        expect(linhas[2], contains(',sim,32.50,32.50,'));
        expect(linhas[2], endsWith(',1,sim,nao,nao'));
      },
    );

    test('filtra somente confirmadas e suporta separador ponto e vírgula', () {
      const confirmada = Corrida(
        data: '2026-12-27',
        hora: '10:00',
        origem: 'Uber',
        status: 'fechada',
        valor: 20.0,
        kmDestino: 5.0,
      );
      const provisoria = Corrida(
        data: '2026-12-27',
        hora: '11:00',
        origem: '99',
        status: 'fechada',
        valor: 18.0,
        reajusteAConfirmar: true,
      );

      final csv = gerarCsvCorridas(
        [confirmada, provisoria],
        somenteConfirmadas: true,
        separador: ';',
      );
      final linhas = csv.trim().split('\r\n');
      expect(linhas.length, 2);
      expect(linhas.first, contains('id;data;hora;origem'));
      expect(linhas[1], contains('2026-12-27;10:00;Uber'));
      expect(linhas[1], contains(';sim;20,00;20,00;'));
      expect(linhas[1], endsWith(';0;nao;nao;nao'));
    });
  });

  group('UI exportação CSV', () {
    testWidgets(
      'TelaCorridas exibe filtro de confirmadas, separador e copia CSV',
      (tester) async {
        String? copiado;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<dynamic, dynamic>;
                copiado = args['text'] as String?;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final repo = _FakeRepoCsv(const [
          Corrida(
            id: '1',
            data: '2026-12-27',
            hora: '12:00',
            origem: 'Uber',
            status: 'fechada',
            valor: 25.0,
            kmDestino: 6.0,
            tempoMin: 15,
            bairroEmbarque: 'Cambuí',
            bairroDestino: 'Centro',
          ),
          Corrida(
            id: '2',
            data: '2026-12-27',
            hora: '13:00',
            origem: '99',
            status: 'fechada',
            valor: 14.0,
            reajusteAConfirmar: true,
          ),
        ]);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: TelaCorridas(repo: repo, hojeIso: '2026-12-27')),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Exportar CSV'));
        await tester.pumpAndSettle();

        expect(find.text('Exportar corridas (CSV)'), findsOneWidget);
        expect(find.text('Somente corridas confirmadas'), findsOneWidget);

        // Padrão seguro: provisórias ficam fora sem ação adicional.
        expect(find.textContaining('1 corrida(s) selecionada(s)'), findsOneWidget);
        await tester.tap(find.text('Ponto e vírgula (;)'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Copiar CSV'));
        await tester.pumpAndSettle();

        expect(copiado, isNotNull);
        expect(copiado, contains('2026-12-27;12:00;Uber'));
        expect(copiado, isNot(contains('2026-12-27;13:00;99')));
        // v75: BOM para acento no Excel.
        expect(copiado!.startsWith('\uFEFF'), isTrue);
      },
    );
  });
}
