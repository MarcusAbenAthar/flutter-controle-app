import 'package:controle/models/lancamento.dart';
import 'package:controle/services/backup.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:controle/services/preferencias.dart';
import 'package:controle/services/repository.dart';
import 'helpers/controle_repository_insert_if_absent_fake.dart';
import 'package:flutter_test/flutter_test.dart';

class _RepoMemoria extends ControleRepository with ControleRepositoryInsertIfAbsentFake {
  final dias = <String, Lancamento>{};
  final corridas = <Corrida>[];
  final fechamentos = <String, FechamentoDia>{};
  ConfigMotorista config = const ConfigMotorista();

  @override
  Future<List<Lancamento>> listarLancamentos() async =>
      dias.values.toList();
  @override
  Future<void> salvarLancamento(Lancamento l) async => dias[l.data] = l;
  @override
  Future<void> excluirLancamento(String data) async => dias.remove(data);
  @override
  Future<ConfigMotorista> carregarConfig() async => config;
  @override
  Future<void> salvarConfig(ConfigMotorista c) async => config = c;
  @override
  Future<List<Corrida>> listarCorridas(String data) async =>
      corridas.where((c) => c.data == data).toList();
  @override
  Future<List<Corrida>> listarTodasCorridas() async => List.of(corridas);
  @override
  Future<void> adicionarCorrida(Corrida c) async => corridas.add(c);
  @override
  Future<void> registrarCorridaAutomatica(Corrida c) async {
    corridas.removeWhere((e) => e.id == c.id);
    corridas.add(c);
  }

  @override
  Future<void> excluirCorrida(Corrida c) async =>
      corridas.removeWhere((e) => e.chaveDedupe == c.chaveDedupe);
  @override
  Future<void> restaurarCorrida(Corrida c) async => corridas.add(c);
  @override
  Future<void> restaurarFechamento(FechamentoDia f) async =>
      fechamentos[f.data] = f;
  @override
  Future<FechamentoDia?> fecharDia(String data, double kmFinal) async =>
      null;
  @override
  Future<List<FechamentoDia>> listarFechamentos() async =>
      fechamentos.values.toList();
  @override
  Future<void> limparTodosDados() async {
    dias.clear();
    corridas.clear();
    fechamentos.clear();
  }
}

void main() {
  group('onboarding', () {
    test('instalação nova mostra; quem já usa nunca vê', () {
      expect(
          deveMostrarOnboarding(
              flagConcluido: false,
              temLancamentos: false,
              temConfigSalva: false),
          isTrue);
      expect(
          deveMostrarOnboarding(
              flagConcluido: false,
              temLancamentos: true,
              temConfigSalva: false),
          isFalse);
      expect(
          deveMostrarOnboarding(
              flagConcluido: false,
              temLancamentos: false,
              temConfigSalva: true),
          isFalse);
      expect(
          deveMostrarOnboarding(
              flagConcluido: true,
              temLancamentos: false,
              temConfigSalva: false),
          isFalse);
    });
  });

  group('backup', () {
    test('round-trip exportar -> importar em aparelho vazio', () async {
      final origem = _RepoMemoria();
      await origem.salvarLancamento(const Lancamento(
          data: '2026-12-21', bruto: 284.52, km: 172, combustivel: 88.32));
      await origem.restaurarCorrida(const Corrida(
          data: '2026-12-21', hora: '07:12', valor: 31.80, origem: 'Uber'));
      await origem.restaurarCorrida(const Corrida(
        data: '2026-12-21',
        hora: '08:03',
        valor: 42.00,
        origem: '99',
        id: 'auto-1-99',
        automatica: true,
        sessaoId: 's1-99',
        kmIda: 2.1,
        kmDestino: 14.5,
        paradas: 1,
        bairroDestino: 'Centro',
        cidadeDestino: 'Campinas',
        ufDestino: 'SP',
      ));
      await origem.restaurarFechamento(const FechamentoDia(
          data: '2026-12-21',
          kmFinal: 172,
          brutoAcumulado: 73.80,
          qtdCorridas: 2));
      await origem.salvarConfig(const ConfigMotorista(
          custoCarroSemana: 935, kmSemana: 1500, consumoKmL: 10));

      final json = backupParaJson(BackupDados(
        exportadoEm: DateTime(2026, 12, 21, 22),
        lancamentos: await origem.listarLancamentos(),
        corridas: await origem.listarTodasCorridas(),
        fechamentos: await origem.listarFechamentos(),
        config: await origem.carregarConfig(),
        metaDia: 600,
        temaModo: 'escuro',
      ));

      final destino = _RepoMemoria();
      final resultado =
          await importarBackup(destino, analisarBackup(json));
      expect(resultado.diasImportados, 1);
      expect(resultado.corridasImportadas, 2);
      expect(resultado.fechamentosImportados, 1);
      expect((await destino.listarLancamentos()).single.bruto, 284.52);
      final auto = (await destino.listarTodasCorridas())
          .firstWhere((c) => c.automatica);
      expect(auto.kmTotal, closeTo(16.6, 0.001));
      expect(auto.paradas, 1);
      expect(auto.bairroDestino, 'Centro');
      expect((await destino.carregarConfig()).custoCarroSemana, 935);

      // Importar de novo: mescla sem duplicar nem sobrescrever.
      final deNovo = await importarBackup(destino, analisarBackup(json));
      expect(deNovo.diasImportados, 0);
      expect(deNovo.diasPulados, 1);
      expect(deNovo.corridasImportadas, 0);
      expect((await destino.listarTodasCorridas()).length, 2);
    });

    test('arquivo inválido é recusado com mensagem simples', () {
      expect(() => analisarBackup('não é json'),
          throwsA(isA<BackupInvalidoException>()));
      expect(() => analisarBackup('{"aplicativo":"outro"}'),
          throwsA(isA<BackupInvalidoException>()));
      expect(
          () => analisarBackup(
              '{"aplicativo":"controle-diario","versaoBackup":99}'),
          throwsA(isA<BackupInvalidoException>()));
    });
  });

  group('parser de corrida aceita', () {
    test('Uber aceita: valor, km ida/destino, bairros', () {
      final l = interpretarTela('com.ubercab.driver', [
        'A caminho do passageiro',
        'Ganho estimado R\$ 24,50',
        '2,3 km até o passageiro',
        'Viagem de 11,8 km • 22 min',
        'Jardim Amanda, Hortolândia - SP',
        'Centro, Campinas - SP',
        'Iniciar corrida',
      ]);
      expect(l, isNotNull);
      expect(l!.app, 'Uber');
      expect(l.fase, FaseCorrida.aceita);
      expect(l.valor, 24.50);
      expect(l.kmIda, 2.3);
      expect(l.kmDestino, 11.8);
      expect(l.tempoMin, 22);
      expect(l.bairroEmbarque, 'Jardim Amanda');
      expect(l.cidadeDestino, 'Campinas');
      expect(l.ufDestino, 'SP');
    });

    test('99 em andamento com parada', () {
      final l = interpretarTela('com.taxis99.driver', [
        'A caminho do destino',
        'Valor R\$ 38,90',
        'Corrida de 16,4 km',
        '2 paradas',
        'Parada 1 de 2',
        'Taquaral, Campinas - SP',
        'Encerrar corrida',
      ]);
      expect(l, isNotNull);
      expect(l!.app, '99');
      expect(l.fase, FaseCorrida.andamento);
      expect(l.paradas, 2);
      expect(l.kmDestino, 16.4);
      expect(l.bairroDestino, 'Taquaral');
    });

    test('oferta vira card pendente, não registra sozinha (v40)', () {
      final l = interpretarTela('com.ubercab.driver', [
        'Nova solicitação',
        'R\$ 18,00',
        '3,1 km',
        'Aceitar',
        'Recusar',
      ]);
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.valor, closeTo(18.00, 0.001));
    });

    test('endereço completo e nome não entram', () {
      final l = interpretarTela('com.ubercab.driver', [
        'Corrida concluída',
        'Você ganhou R\$ 31,20',
        'Rua das Flores, 123 - Centro, Campinas - SP',
        'Maria Silva',
      ]);
      expect(l, isNotNull);
      // Trecho final bairro/cidade pode ser aproveitado, rua/número não.
      expect(l!.bairroDestino, isNot(contains('Flores')));
      expect(mascararLinha('Rua das Flores, 123'), '[endereco oculto]');
      expect(mascararLinha('Maria Silva'), '[nome oculto]');
    });
  });

  group('sessão da corrida', () {
    test('rascunho atualiza e fecha com valor final, sem duplicar', () {
      final inicio = DateTime(2026, 12, 21, 14, 0);
      final eventos = [
        EventoLeitura(quando: inicio, pacote: 'com.ubercab.driver', textos: [
          'A caminho do passageiro',
          'Ganho estimado R\$ 30,00',
          '1,5 km até o passageiro',
          'Viagem de 12,0 km • 25 min',
          'Centro, Campinas - SP',
          'Taquaral, Campinas - SP',
        ]),
        EventoLeitura(
            quando: inicio.add(const Duration(minutes: 10)),
            pacote: 'com.ubercab.driver',
            textos: [
              'A caminho do destino',
              'Valor R\$ 30,00',
              '1 parada',
              'Encerrar corrida',
            ]),
        // Parada extra mudou o valor final.
        EventoLeitura(
            quando: inicio.add(const Duration(minutes: 32)),
            pacote: 'com.ubercab.driver',
            textos: [
              'Corrida concluída',
              'Você ganhou R\$ 36,75',
              'Resumo da corrida',
            ]),
        // Tela final reaberta: não duplica.
        EventoLeitura(
            quando: inicio.add(const Duration(minutes: 35)),
            pacote: 'com.ubercab.driver',
            textos: [
              'Corrida concluída',
              'Você ganhou R\$ 36,75',
            ]),
      ];
      final tocadas =
          processarEventosLeitura(existentes: const [], eventos: eventos);
      expect(tocadas.length, 1);
      final c = tocadas.single;
      expect(c.valor, 36.75);
      expect(c.status, 'fechada');
      expect(c.paradas, 1);
      expect(c.kmIda, 1.5);
      expect(c.kmDestino, 12.0);
      expect(c.kmTotal, 13.5);
      expect(c.rsKmCorrida, closeTo(36.75 / 12, 0.001));
      expect(c.rsKmTotal, closeTo(36.75 / 13.5, 0.001));
      expect(c.bairroDestino, 'Taquaral');
    });
  });
}
