import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/leitura_corrida.dart';

/// Feedback Harley 30/12 09:09: fantasmas confirmando e
/// no-show (passageiro não apareceu) só com multa/taxa, valor
/// errado. Regras: valor do card confirma só no aceite;
/// cancelamento descarta; taxa é ganho real sem inventar
/// corrida; sem nome/endereço gravados.
void main() {
  const pacote99 = 'com.app99.driver';
  const pacoteUber = 'com.ubercab.driver';
  final t0 = DateTime(2026, 12, 30, 8, 40);

  EventoLeitura ev(DateTime quando, String pacote, List<String> textos) =>
      EventoLeitura(quando: quando, pacote: pacote, textos: textos);

  List<String> card99() => [
    'Nova solicitação',
    '99Pop',
    'R\$ 18,40',
    '2,5 km',
    '8 min',
    '7,3 km',
    '18 min',
    'Jardim Amanda, Hortolândia - SP',
    'Taquaral, Campinas - SP',
    'Aceitar',
    'Recusar',
  ];

  group('fantasma não confirma', () {
    test('card recusado + ganhos/última viagem sem aceite: '
        'nenhum registro nasce', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(t0, pacote99, card99()),
          // Sem aceite: motorista recusou/deixou expirar e
          // abriu ganhos. Última viagem é de outra corrida.
          ev(t0.add(const Duration(minutes: 3)), pacote99, [
            'Ganhos do dia',
            'R\$ 210,00',
            'Última corrida',
            'R\$ 12,22',
          ]),
        ],
      );
      expect(r.tocadas, isEmpty);
    });

    test('aceite de verdade continua confirmando o card', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(t0, pacote99, card99()),
          ev(t0.add(const Duration(seconds: 20)), pacote99, ['Corrida aceita']),
        ],
      );
      expect(r.tocadas.single.valor, closeTo(18.40, 0.001));
      expect(r.tocadas.single.status, 'rascunho');
    });
  });

  group('no-show: só a taxa é ganho', () {
    test('corrida comum aceita, passageiro não apareceu: '
        'fecha só com a taxa, fora o valor integral do card', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(t0, pacoteUber, [
            'Viagem encontrada',
            'UberX',
            'R\$ 24,90',
            '2,0 km',
            '6 min',
            '9,0 km',
            '20 min',
            'Centro, Campinas - SP',
            'Taquaral, Campinas - SP',
            'Aceitar',
            'Recusar',
          ]),
          ev(t0.add(const Duration(seconds: 15)), pacoteUber, [
            'Viagem aceita',
          ]),
          ev(t0.add(const Duration(minutes: 9)), pacoteUber, [
            'Aguardando o passageiro',
          ]),
          ev(t0.add(const Duration(minutes: 14)), pacoteUber, [
            'Corrida cancelada',
            'Passageiro não apareceu',
            'Taxa de cancelamento R\$ 5,50',
          ]),
        ],
      );
      final c = r.tocadas.single;
      expect(c.valor, closeTo(5.50, 0.001));
      expect(c.valorConfirmado, closeTo(5.50, 0.001));
      expect(c.categoria, contains('cancelamento'));
      // Viagem não aconteceu: km de destino não vira km rodado.
      expect(c.kmDestino, 0);
    });

    test('no-show sem taxa vista: cancelada fora do bruto, '
        'card descartado não casa o próximo aceite', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(t0, pacote99, card99()),
          ev(t0.add(const Duration(seconds: 20)), pacote99, ['Corrida aceita']),
          ev(t0.add(const Duration(minutes: 12)), pacote99, [
            'Corrida cancelada',
            'Passageiro não compareceu',
          ]),
          ev(t0.add(const Duration(minutes: 15)), pacote99, [
            'Corrida aceita',
            '99Pop',
            '1,0 km',
            '4 min',
          ]),
        ],
      );
      final cancelada = r.tocadas.firstWhere((c) => c.status == 'cancelada');
      expect(cancelada.valorConfirmado, 0);
      final nova = r.tocadas.firstWhere((c) => c.status == 'rascunho');
      expect(nova.valor, 0);
      expect(nova.valorDoCard, isFalse);
    });

    test('lista de motivos de cancelamento não mata o registro', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(t0, pacote99, card99()),
          ev(t0.add(const Duration(seconds: 20)), pacote99, ['Corrida aceita']),
          // Tela de escolha do motivo: ainda não cancelou.
          ev(t0.add(const Duration(minutes: 6)), pacote99, [
            'Por que você está cancelando?',
            'Passageiro não apareceu',
            'Problema com o veículo',
            'Outro motivo',
          ]),
        ],
      );
      final c = r.tocadas.single;
      expect(c.status, 'rascunho');
      expect(c.valor, closeTo(18.40, 0.001));
    });
  });
}
