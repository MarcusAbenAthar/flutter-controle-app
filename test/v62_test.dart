import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/leitura_corrida.dart';

/// v62 (mapa de cards Instagram 26/12 + dump 09:14):
/// agendamento real 08:31, OCR pela metade inferior/faixa do
/// valor, 99 exclusiva sem botão Aceitar, botão classifica
/// tipo, formatos por app.
void main() {
  const uber = 'com.ubercab.driver';
  const app99 = 'com.app99.driver';
  DateTime h(int hh, int mm, [int ss = 0]) =>
      DateTime(2026, 12, 26, hh, mm, ss);
  EventoLeitura evU(DateTime q, List<String> t) =>
      EventoLeitura(quando: q, pacote: uber, textos: t);
  EventoLeitura ev99(DateTime q, List<String> t) =>
      EventoLeitura(quando: q, pacote: app99, textos: t);

  group('agendada real 08:31 (v62)', () {
    final notificacao = [
      'Nova solicitação de agendamento',
      'R\$ 148,36',
      '27/12 06:40',
      'Comfort',
      'Ver viagem',
    ];

    test('notificação é candidato agendada, Ver viagem não é aceite', () {
      final l = interpretarTela(uber, notificacao, quando: h(8, 31));
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.tipoOferta, 'agendada');
      expect(l.agendada, isTrue);
      expect(l.agendadaAceita, isFalse);
      expect(l.valor, 148.36);
      final horario = DateTime.fromMillisecondsSinceEpoch(l.horarioAgendadoMs);
      expect(horario.day, 27);
      expect(horario.hour, 6);
      expect(horario.minute, 40);
    });

    test('só a notificação não grava corrida nem agendamento', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [evU(h(8, 31), notificacao)],
      );
      expect(r.tocadas, isEmpty);
    });

    test('aceite posterior grava agendamento, nunca corrida imediata', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          evU(h(8, 31), notificacao),
          evU(h(8, 33), [
            'Agendamento confirmado',
            'R\$ 148,36',
            '27/12 06:40',
            'Comfort',
          ]),
        ],
      );
      expect(r.tocadas.length, 1);
      final c = r.tocadas.single;
      expect(c.agendada, isTrue);
      expect(c.valorConfirmado, 0);
      expect(c.kmConfirmado, 0);
    });
  });

  group('99 exclusiva sem botão (v62, mapa de cards)', () {
    final card99 = [
      'R\$54,89',
      'R\$2,20 por km',
      '5Min (2,5km)',
      '32Min (6,3km)',
      '99Pop',
    ];

    test('valor + por km + tempo/km sem prova é desconhecida', () {
      final l = interpretarTela(app99, card99);
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.tipoOferta, 'desconhecida');
      // Valor sem espaço; R\$2,20 por km não é o valor.
      expect(l.valor, 54.89);
      expect(l.kmIda, closeTo(2.5, 0.001));
      expect(l.kmDestino, closeTo(6.3, 0.001));
      expect(l.tempoIdaMin, 5);
      expect(l.tempoMin, 32);
    });

    test('card sozinho não vira corrida; Corrida aceita confirma', () {
      final soCard = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [ev99(h(8, 44), card99)],
      );
      expect(soCard.tocadas, isEmpty);
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev99(h(8, 44), card99),
          ev99(h(8, 45), ['Corrida aceita']),
        ],
      );
      expect(r.tocadas.length, 1);
      expect(r.tocadas.single.valor, 54.89);
      expect(r.tocadas.single.kmTotal, closeTo(8.8, 0.001));
    });

    test('por km sozinho sem valor gigante não é card', () {
      final l = interpretarTela(app99, [
        'R\$2,20 por km',
        '5Min (2,5km)',
      ]);
      expect(l?.fase, isNot(FaseCorrida.oferta));
    });
  });

  group('formatos por app e botão classifica (v62)', () {
    test('Uber: valor + /km aprox. na mesma linha, km com ponto', () {
      final l = interpretarTela(uber, [
        'Comfort',
        'Exclusivo',
        'R\$ 38,50 R\$4,28/km aprox.',
        '6 min (2.5 km)',
        '14 minutos (6.5 km)',
        'Aceitar',
      ]);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.tipoOferta, 'exclusiva');
      expect(l.valor, 38.50);
      expect(l.kmIda, closeTo(2.5, 0.001));
      expect(l.kmDestino, closeTo(6.5, 0.001));
    });

    test('Selecionar é Radar mesmo com selo Exclusivo', () {
      final l = interpretarTela(uber, [
        'Radar de viagens',
        'Exclusivo',
        'UberX',
        'R\$ 30,00',
        '9 minutos (4.8 km)',
        'Viagem de 58 minutos (33.3 km)',
        'Selecionar',
      ]);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.tipoOferta, 'radar');
      expect(l.valor, 30.00);
    });

    test('Escolher é lista; vários valores, primeiro provisório', () {
      final l = interpretarTela(app99, [
        'Valor lido da tela',
        'R\$ 18,50',
        'R\$ 25,00',
        'R\$ 12,00',
        'Escolher',
      ]);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.tipoOferta, 'lista');
      expect(l.valoresCandidatos, [18.50, 25.00, 12.00]);
      expect(l.valor, 18.50);
    });
  });
}