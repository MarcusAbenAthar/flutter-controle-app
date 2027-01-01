import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

/// v65: feedback 26/12 11:30 + dump 11:31.
/// Dump provou: nenhuma tela de oferta Uber entre espera
/// 11:17:35 e embarque 11:18:03 (oferta 99 no meio) — card
/// transitorio caia no throttle cego / janela do outro app
/// nao era varrida (correcao nativa: sinal forte fura
/// throttle, varredura dos dois alvos, rechecagem 450 ms).
/// Aqui: sequencia com card presente casa no aceite, pernas
/// de km rotuladas e reparo do historico contaminado.
void main() {
  const uber = 'com.ubercab.driver';
  const app99 = 'com.app99.driver';
  DateTime h(int hh, int mm, [int ss = 0]) =>
      DateTime(2026, 12, 26, hh, mm, ss);
  EventoLeitura ev(DateTime q, List<String> t, [String p = uber]) =>
      EventoLeitura(quando: q, pacote: p, textos: t);

  group('card Uber presente casa no aceite (v65)', () {
    test('exclusiva Comfort: valor do card no registro', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(11, 17, 50), [
            'Entrega ⸱ Comfort',
            'Exclusivo',
            'R\$ 14,20',
            'R\$2,36/km aprox.',
            '1 min (0.5 km)',
            '7 minutos (5.3 km)',
            'Aceitar',
          ]),
          ev(h(11, 18, 3), ['Encontro com [nome]', '1 min', '0,5 km']),
        ],
      );
      final c = r.tocadas.single;
      expect(c.valor, 14.20);
      expect(c.valorDoCard, isTrue);
      expect(r.valoresDoCard, 1);
      expect(c.kmIda, closeTo(0.5, 0.001));
      expect(c.kmDestino, closeTo(5.3, 0.001));
    });

    test('radar Selecionar nao registra; aceite depois casa', () {
      final soRadar = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(11, 17, 50), [
            'Radar de viagens',
            'Comfort',
            'R\$ 14,20',
            '7 minutos (5.3 km)',
            'Selecionar',
          ]),
        ],
      );
      expect(soRadar.tocadas, isEmpty);
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        cardsPendentes: soRadar.cardsPendentes,
        eventos: [
          ev(h(11, 18, 3), ['Aguardando usuário', 'Comfort']),
        ],
      );
      expect(r.tocadas.single.valor, 14.20);
      expect(r.valoresDoCard, 1);
    });
  });

  group('pernas de km rotuladas (v65)', () {
    test('embarque + viagem = total coerente', () {
      expect(
        rotuloKmPernas(1.7, 4.3),
        'embarque 1,7 + viagem 4,3 = 6,0 km',
      );
      expect(rotuloKmPernas(2.0, 5.0), contains('= 7,0 km'));
      expect(rotuloKmPernas(0, 4.3), 'viagem 4,3 km');
      expect(rotuloKmPernas(1.7, 0), 'embarque 1,7 km');
    });

    test('OCR 99: aviso do card mostra as pernas', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(11, 20), [
            'Valor lido da tela',
            'R\$8,90',
            'R\$1,48 por km',
            '4Min (1,7km)',
            '11Min (4,3km)',
          ], app99),
        ],
      );
      expect(
        r.avisos.any(
          (a) => a.contains('embarque 1,7 + viagem 4,3 = 6,0 km'),
        ),
        isTrue,
      );
    });

    test('feedback mostra pernas, nao total solto', () {
      final pacote = montarPacoteFeedback(
        versaoApp: '1.59.0',
        estado: const EstadoLeitor(),
        corridasRecentes: const [
          Corrida(
            data: '2026-12-26',
            hora: '11:20',
            valor: 8.90,
            origem: '99',
            automatica: true,
            kmIda: 1.7,
            kmDestino: 4.3,
          ),
        ],
        logMascarado: '',
        agora: h(11, 30),
      );
      expect(pacote, contains('embarque 1,7 + viagem 4,3 = 6,0 km'));
    });
  });

  group('reparo do historico contaminado (v65)', () {
    Corrida corrida({
      required String id,
      required String hora,
      required double valor,
      double kmIda = 0,
      double kmDestino = 0,
      int tempoMin = 0,
      bool valorDoCard = false,
      bool automatica = true,
      String categoria = 'Comfort',
    }) => Corrida(
      data: '2026-12-26',
      hora: hora,
      valor: valor,
      origem: 'Uber',
      categoria: categoria,
      id: id,
      automatica: automatica,
      status: 'fechada',
      kmIda: kmIda,
      kmDestino: kmDestino,
      tempoMin: tempoMin,
      valorDoCard: valorDoCard,
    );

    test('103,5 km/9 min e gemeo 25,61 viram conferir', () {
      final reparadas = repararHistoricoContaminado([
        corrida(
          id: 'a',
          hora: '09:44',
          valor: 25.61,
          kmDestino: 103.5,
          tempoMin: 9,
        ),
        corrida(
          id: 'b',
          hora: '08:07',
          valor: 25.61,
          tempoMin: 9,
          categoria: 'UberX',
        ),
        corrida(
          id: 'c',
          hora: '10:37',
          valor: 10.54,
          kmDestino: 3.7,
          tempoMin: 6,
        ),
      ]);
      expect(reparadas.map((c) => c.id), containsAll(['a', 'b']));
      expect(reparadas.length, 2);
      for (final c in reparadas) {
        expect(c.reajusteAConfirmar, isTrue);
        expect(c.valorConfirmado, 0);
        expect(c.kmConfirmado, 0);
        // Sem apagar: valor/km continuam editaveis.
        expect(c.valor, 25.61);
      }
    });

    test('manual e valor do card legitimo nao sao tocados', () {
      final reparadas = repararHistoricoContaminado([
        corrida(
          id: 'm',
          hora: '09:44',
          valor: 25.61,
          kmDestino: 103.5,
          tempoMin: 9,
          automatica: false,
        ),
        corrida(
          id: 'ok',
          hora: '08:58',
          valor: 11.53,
          kmDestino: 2.1,
          tempoMin: 6,
          valorDoCard: true,
        ),
      ]);
      expect(reparadas, isEmpty);
    });

    test('encerrada-forte 10,54 continua valendo', () {
      final pendente = Corrida(
        data: '2026-12-26',
        hora: '10:37',
        valor: 0,
        origem: 'Uber',
        id: 'auto-1037',
        automatica: true,
        status: 'pendente-valor',
        inicioMs: h(10, 37).millisecondsSinceEpoch,
        fimMs: h(10, 45).millisecondsSinceEpoch,
        atualizadaMs: h(10, 45).millisecondsSinceEpoch,
      );
      final r = processarEventosLeituraDetalhado(
        existentes: [pendente],
        eventos: [
          ev(h(10, 48), ['ÚLTIMA VIAGEM', 'Hoje às 10:37', 'R\$ 10,54']),
        ],
      );
      expect(r.tocadas.single.valor, 10.54);
      // Motor V3 (feedback 17/18): viagem 0 km vai para Conferir.
      expect(r.tocadas.single.reajusteAConfirmar, isTrue);
      expect(r.tocadas.single.valorConfirmado, 0);
    });
  });

  test('30/12: 20,3 km em 8 min vira conferir mesmo com estimativa maior', () {
    final reparadas = repararHistoricoContaminado([
      const Corrida(
        data: '2026-12-30',
        hora: '11:03',
        valor: 28.42,
        origem: 'Uber',
        categoria: 'UberX',
        id: 'auto-1103',
        automatica: true,
        kmDestino: 20.3,
        tempoMin: 8,
        tempoEstimadoMin: 35,
      ),
    ]);
    expect(reparadas.single.reajusteAConfirmar, isTrue);
  });

  test('auditoria: bairro temporal gravado na v89 é limpo no reparo', () {
    final reparadas = repararHistoricoContaminado([
      const Corrida(
        data: '2026-12-30',
        hora: '11:03',
        valor: 28.42,
        origem: 'Uber',
        categoria: 'UberX',
        id: 'auto-hoje',
        automatica: true,
        kmDestino: 20.3,
        tempoMin: 25,
        bairroDestino: 'Hoje',
        cidadeDestino: 'mais tarde',
        ufDestino: 'SP',
      ),
    ]);
    expect(reparadas.single.bairroDestino, isEmpty);
    expect(reparadas.single.cidadeDestino, isEmpty);
    expect(reparadas.single.valor, 28.42);
  });
}
