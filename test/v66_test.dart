import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

/// v66: feedback 26/12 13:58 (v65).
/// Total do dia no topo das telas Uber de embarque/
/// andamento (R$ 53,28) virava card exclusiva e foi aplicado
/// a tres registros; ultima viagem R$ 28,95 atras do total
/// R$ 82,23; 99 12:54 OCR leu o card mas a espera fechou
/// sem casar. Sequencias mascaradas, sem nome/endereco.
void main() {
  const uber = 'com.ubercab.driver';
  const app99 = 'com.app99.driver';
  DateTime h(int hh, int mm, [int ss = 0]) =>
      DateTime(2026, 12, 26, hh, mm, ss);
  EventoLeitura ev(DateTime q, List<String> t, [String p = uber]) =>
      EventoLeitura(quando: q, pacote: p, textos: t);

  group('total do dia nao e card (v66)', () {
    test('Encontro com + total + min/km: aceita sem valor', () {
      final l = interpretarTela(uber, [
        'R\$ 53,28',
        '1 min',
        '0,2 km',
        'Encontro com [nome]',
      ], quando: h(13, 28, 40));
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.aceita);
      expect(l.valor, 0);
    });

    test('Destino de + total + min/km: andamento sem valor', () {
      final l = interpretarTela(uber, [
        'R\$ 53,28',
        '23 min',
        '21,9 km',
        'Destino de [nome]',
      ], quando: h(13, 29, 7));
      expect(l!.fase, FaseCorrida.andamento);
      expect(l.valor, 0);
    });

    test('Aguardando o usuario (com o): aceita sem valor', () {
      final l = interpretarTela(uber, [
        'R\$ 53,28',
        'Nova Campinas, Campinas - SP',
        '0 min',
        '0 km',
        'Encontro com [nome]',
        'Aguardando o usuário',
      ], quando: h(13, 29));
      expect(l!.fase, FaseCorrida.aceita);
      expect(l.valor, 0);
    });

    test('valor+min+km soltos sem discriminador: nao e oferta', () {
      final l = interpretarTela(uber, [
        'R\$ 53,28',
        '17 min',
        '18,4 km',
      ], quando: h(13, 36, 28));
      expect(l?.fase, isNot(FaseCorrida.oferta));
    });

    test('card real com Aceitar continua candidato e casa', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(13, 20), [
            'Entrega ⸱ UberX',
            'Exclusivo',
            'R\$ 28,95',
            'R\$1,32/km aprox.',
            '1 min (0.2 km)',
            '23 minutos (21.9 km)',
            'Aceitar',
          ]),
          ev(h(13, 20, 30), [
            'R\$ 53,28',
            '1 min',
            '0,2 km',
            'Encontro com [nome]',
          ]),
        ],
      );
      final c = r.tocadas.single;
      expect(c.valor, 28.95);
      expect(c.valorDoCard, isTrue);
      expect(r.valoresDoCard, 1);
    });

    test('sequencia do feedback nao aplica o total', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(13, 28, 40), [
            'R\$ 53,28',
            '1 min',
            '0,2 km',
            'Encontro com [nome]',
          ]),
          ev(h(13, 29, 7), [
            'R\$ 53,28',
            '23 min',
            '21,9 km',
            'Destino de [nome]',
          ]),
          ev(h(13, 56, 16), [
            'R\$ 82,23',
            'Última viagem de Uber X',
            'R\$ 28,95',
            'Tendências de ganhos',
          ]),
        ],
      );
      expect(r.tocadas, isNotEmpty);
      for (final c in r.tocadas) {
        expect(c.valor, isNot(53.28));
        expect(c.valor, isNot(82.23));
      }
      expect(r.tocadas.any((c) => c.valor == 28.95), isTrue);
    });
  });

  group('ultima viagem atras do total (v66)', () {
    test('valor e o depois do rotulo, nao o total', () {
      final l = interpretarTela(uber, [
        'R\$ 82,23',
        'Última viagem de Uber X',
        'R\$ 28,95',
        '1-7 min',
        'Tendências de ganhos',
      ], quando: h(13, 56, 16));
      expect(l!.fase, FaseCorrida.encerrada);
      expect(l.valor, 28.95);
    });
  });

  group('espera fecha com candidato OCR (v66)', () {
    test('99: card OCR 12:54 casa no fechamento por espera', () {
      final espera = [
        'Preferências de solicitações',
        'Definir meu destino',
        'Status da solicitação',
      ];
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          // Aceite sem toast de card: registro nasce pendente;
          // OCR do card conclui atrasado (fora da janela
          // retroativa) e quem fecha e a espera.
          ev(h(12, 54), ['Corrida aceita'], app99),
          ev(h(12, 56), [
            'Valor lido da tela',
            'R\$11,40',
            'R\$1,78 por km',
            '2Min (0,5km)',
            '12Min (5,9km)',
          ], app99),
          ev(h(13, 25), espera, app99),
        ],
      );
      final c = r.tocadas.last;
      expect(c.valor, 11.40);
    });

    test('candidato velho nao casa em espera de outra corrida', () {
      final espera = [
        'Preferências de solicitações',
        'Definir meu destino',
        'Status da solicitação',
      ];
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(12, 0), [
            'Valor lido da tela',
            'R\$11,40',
            'R\$1,78 por km',
            '2Min (0,5km)',
            '12Min (5,9km)',
          ], app99),
          ev(h(12, 54, 30), ['Corrida aceita'], app99),
          ev(h(13, 25), espera, app99),
        ],
      );
      for (final c in r.tocadas) {
        expect(c.valor, isNot(11.40));
      }
    });
  });

  group('reparo gemeo do total (v66)', () {
    test('gemeo implausivel marca mesmo com valorDoCard', () {
      Corrida c(String id, String hora, double kmD, int tempo,
              {bool card = false, bool reajuste = false}) =>
          Corrida(
            id: id,
            data: '2026-12-26',
            hora: hora,
            valor: 53.28,
            origem: 'Uber',
            automatica: true,
            status: 'fechada',
            kmIda: 0.1,
            kmDestino: kmD,
            tempoMin: tempo,
            valorDoCard: card,
            reajusteAConfirmar: reajuste,
          );
      final reparadas = repararHistoricoContaminado([
        c('a', '11:18', 3.2, 7, card: true),
        c('b', '13:26', 1.2, 7, card: true, reajuste: true),
      ]);
      expect(reparadas.map((e) => e.id), contains('a'));
      expect(reparadas.single.reajusteAConfirmar, isTrue);
    });
  });
}
