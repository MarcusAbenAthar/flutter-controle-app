import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

/// v69: screenshot 26/12 19:43 (v67 na rua) — "Leitor sem
/// sinal", acessibilidade habilitada mas serviço não
/// vinculado, nenhuma tela lida; 6 aguardando valor/fim + 8
/// reajuste a confirmar fora do bruto; dia do app R$ 41,72
/// contra R$ 336,44/179,7 km na rua. Causa: habilitado nas
/// configurações era tratado como conectado (persistente
/// dizia ligado, heartbeat recente de processo morto provava
/// vida, guia de religar só na primeira abertura) e nenhum
/// vigia avisava durante o turno.
void main() {
  final agora = DateTime(2026, 12, 26, 19, 43);

  group('heartbeat honesto (v69)', () {
    test('habilitado sem vínculo = sem sinal, mesmo com '
        'heartbeat recente', () {
      final e = EstadoLeitor(
        servicoAtivo: true,
        servicoConectado: false,
        servicoVinculado: false,
        monitoramentoLigado: true,
        heartbeat: agora.subtract(const Duration(minutes: 1)),
        ultimoEvento: agora.subtract(const Duration(minutes: 1)),
      );
      expect(e.conectadoDeVerdade(agora), isFalse);
      expect(e.habilitadoSemSinal(agora), isTrue);
      expect(e.monitorando, isFalse);
      expect(textoSinalVida(e, agora), contains('Religar leitor'));
      expect(textoSinalVida(e, agora), contains('vigia'));
    });

    test('vinculado de verdade = conectado, heartbeat velho '
        'não derruba', () {
      final e = EstadoLeitor(
        servicoAtivo: true,
        servicoConectado: true,
        servicoVinculado: true,
        monitoramentoLigado: true,
        heartbeat: agora.subtract(const Duration(hours: 2)),
      );
      expect(e.conectadoDeVerdade(agora), isTrue);
      expect(e.habilitadoSemSinal(agora), isFalse);
      expect(e.monitorando, isTrue);
    });

    test('mapa nativo v69 traz servicoVinculado', () {
      final e = estadoLeitorDeMapa({
        'servicoAtivo': true,
        'servicoConectado': false,
        'servicoVinculado': false,
        'monitoramentoLigado': true,
        'heartbeatMs':
            agora.subtract(const Duration(minutes: 30))
                .millisecondsSinceEpoch,
      });
      expect(e.servicoVinculado, isFalse);
      expect(e.habilitadoSemSinal(agora), isTrue);
    });

    test('mapa antigo sem vínculo: heartbeat recente ainda '
        'prova vida (compatibilidade)', () {
      final e = EstadoLeitor(
        servicoAtivo: true,
        servicoConectado: true,
        monitoramentoLigado: true,
        heartbeat: agora.subtract(const Duration(seconds: 40)),
      );
      expect(e.conectadoDeVerdade(agora), isTrue);
    });
  });

  Corrida corrida({
    required String id,
    double valor = 0,
    String status = 'fechada',
    bool reajuste = false,
    bool ocr = false,
    double kmDestino = 5,
  }) => Corrida(
    id: id,
    data: '2026-12-26',
    hora: '18:00',
    valor: valor,
    origem: '99',
    automatica: true,
    status: status,
    kmDestino: kmDestino,
    reajusteAConfirmar: reajuste,
    valorLidoDaTela: ocr,
  );

  group('pendentes fora do bruto (v69)', () {
    test('6 sem valor + 8 com valor = 14, sem duplicar quem '
        'é rascunho e reajuste', () {
      final corridas = <Corrida>[
        for (var i = 0; i < 6; i++)
          corrida(id: 'sem$i', status: 'pendente-valor'),
        for (var i = 0; i < 7; i++)
          corrida(id: 'com$i', valor: 10, reajuste: true),
        // rascunho + reajuste com valor: conta uma vez só.
        corrida(
          id: 'ambos',
          valor: 20,
          status: 'rascunho',
          reajuste: true,
        ),
        corrida(id: 'ok', valor: 41.72),
      ];
      final p = contarPendentes(corridas);
      expect(p.semValor, 6);
      expect(p.conferirComValor, 8);
      expect(p.total, 14);
      expect(p.totalConfirmavel, 90);
      final texto = textoPendentesHoje(corridas);
      expect(texto, contains('6 aguardando valor/fim'));
      expect(texto, contains('8 com valor a confirmar'));
      expect(texto, contains('aba Corridas'));
    });

    test('agendada/cancelada não são pendente do bruto', () {
      final p = contarPendentes([
        corrida(id: 'a', valor: 50, status: 'agendada'),
        corrida(id: 'c', valor: 0, status: 'cancelada'),
        corrida(id: 'v', valor: 50, status: 'agendada-vencida'),
      ]);
      expect(p.total, 0);
      expect(textoPendentesHoje(const []), '');
    });
  });

  group('confirmação em massa (v69)', () {
    test('só confirma quem tem valor; sem valor fica '
        'pendente, nada inventado', () {
      final corridas = [
        corrida(id: 'r1', valor: 12.50, reajuste: true),
        corrida(id: 'r2', valor: 7.60, ocr: true),
        corrida(id: 'r3', valor: 9, status: 'rascunho'),
        corrida(id: 's1', status: 'pendente-valor'),
        corrida(id: 'ag', valor: 100, status: 'agendada'),
        corrida(id: 'ok', valor: 30),
      ];
      final confirmadas = confirmarCorridasEmMassa(corridas);
      expect(confirmadas.map((c) => c.id), ['r1', 'r2', 'r3']);
      for (final c in confirmadas) {
        expect(c.status, 'fechada');
        expect(c.reajusteAConfirmar, isFalse);
        expect(c.valorLidoDaTela, isFalse);
        expect(c.valorConfirmado, c.valor);
        expect(c.kmConfirmado, greaterThan(0));
      }
      expect(
        confirmadas.fold(0.0, (a, c) => a + c.valorConfirmado),
        closeTo(29.10, 0.001),
      );
    });
  });
}
