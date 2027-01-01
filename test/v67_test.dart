import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

/// v67: feedback 26/12 15:13 (v66).
/// 99 14:24: lista sem texto (placeholder sem valor) + OCR
/// R$ 25,30 da mesma aparicao; andamento-fraco casava o
/// placeholder no empate e a corrida nascia pendente-valor,
/// contador de valor lido zerado. Taxa R$0,69/min virou
/// corrida de R$ 0,69. Sequencias mascaradas.
void main() {
  const uber = 'com.ubercab.driver';
  const app99 = 'com.app99.driver';
  DateTime h(int hh, int mm, [int ss = 0]) =>
      DateTime(2026, 12, 26, hh, mm, ss);
  EventoLeitura ev(DateTime q, List<String> t, [String p = app99]) =>
      EventoLeitura(quando: q, pacote: p, textos: t);

  group('placeholder nao rouba casamento do OCR (v67)', () {
    test('99 14:24 lista + OCR + fraco não confirma sem alvo (reauditoria)', () {
      // Andamento-fraco alvo null nunca confirma card: valor
      // fica no retrato pendente, nenhum registro com valor.
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(14, 24, 5), ['Lista de corridas sem texto exposto']),
          ev(h(14, 24, 5), [
            'Valor lido da tela',
            'R\$ 25,30',
            'R\$25,30',
            'R\$1,29/km',
            '5 min (1,8 km)',
            '24 min (17,7 km)',
          ]),
          ev(h(14, 24, 21), ['A gravação inicia perto do embarque']),
        ],
      );
      expect(r.tocadas, isEmpty);
      expect(r.cardsPendentes.values.single.valor, 25.30);
      expect(r.valoresDoCard, 0);
      expect(r.valoresLidosDaTela, 0);
    });

    test('OCR depois do aceite sem identidade não casa (reauditoria)', () {
      // Sem categoria/destino/captura vinculada, retroativo
      // único sem vínculo é recusado; registro segue pendente.
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(14, 55, 24), ['Lista de corridas sem texto exposto']),
          ev(h(14, 55, 27), ['Corrida aceita']),
          ev(h(14, 55, 30), [
            'Valor lido da tela',
            'R\$18,40',
            'R\$1,80 por km',
            '3Min (1,0km)',
            '14Min (9,2km)',
          ]),
        ],
      );
      expect(r.tocadas.any((c) => c.valor == 18.40), isFalse);
      expect(r.valoresLidosDaTela, 0);
    });

    test('candidato recusado sem aceite nao registra', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(15, 6, 47), ['Lista de corridas sem texto exposto']),
          ev(h(15, 6, 50), [
            'Valor lido da tela',
            'R\$12,00',
            'R\$1,50 por km',
            '2Min (0,5km)',
            '10Min (7,5km)',
          ]),
        ],
      );
      expect(r.tocadas, isEmpty);
    });
  });

  group('taxa por minuto nao e valor (v67)', () {
    test('Ganhos de R\$/min em aceita: valor zero', () {
      final l = interpretarTela(uber, [
        'R\$ 82,23',
        'Ganhos de R\$0,69/min',
        'Aguardando usuário',
      ], quando: h(14, 12, 43));
      expect(l!.valor, 0);
    });

    test('reparo marca registro de taxa', () {
      final c = Corrida(
        id: 'taxa',
        data: '2026-12-26',
        hora: '14:07',
        valor: 0.69,
        origem: 'Uber',
        automatica: true,
        status: 'fechada',
        kmIda: 0.3,
        tempoMin: 2,
      );
      final reparadas = repararHistoricoContaminado([c]);
      expect(reparadas.single.reajusteAConfirmar, isTrue);
    });
  });
}
