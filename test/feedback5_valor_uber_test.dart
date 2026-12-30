import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

/// Feedback id 5 (30/12 11:35, Harley, moto g52, Uber, v88):
/// "o valor que aparece na Uber é maior que o valor apurado
/// pelo app". Causa reproduzida: parcela antes do total
/// rotulado vencia nos dois pontos de captura — no card, o
/// primeiro candidato; na seção final, o primeiro R$ da
/// seção. O total/ganho rotulado da corrida é o valor; a
/// ambiguidade continua marcada para conferir, sem inventar.
void main() {
  const uber = 'com.ubercab.driver';
  DateTime h(int hh, int mm) => DateTime(2026, 12, 30, hh, mm);
  EventoLeitura ev(DateTime q, List<String> t) =>
      EventoLeitura(quando: q, pacote: uber, textos: t);

  Corrida pendente({double valor = 18.20, double km = 0, int tempoEst = 0}) => Corrida(
    data: '2026-12-30',
    hora: '10:00',
    valor: valor,
    origem: 'Uber',
    categoria: 'UberX',
    id: 'auto-x',
    automatica: true,
    status: 'fechada',
    inicioMs: h(10, 0).millisecondsSinceEpoch,
    fimMs: h(10, 20).millisecondsSinceEpoch,
    atualizadaMs: h(10, 20).millisecondsSinceEpoch,
    valorDoCard: true,
    kmDestino: km,
    tempoEstimadoMin: tempoEst,
  );

  test('card: ganho estimado rotulado vence parcela anterior', () {
    final l = interpretarTela(uber, [
      'UberX',
      'R\$ 11,30',
      'Ganho estimado R\$ 18,20',
      '4 min (1,2 km)',
      '18 min (9,5 km)',
    ]);
    expect(l?.valor, 18.20);
    // Candidatos ficam: ambiguidade segue para conferir.
    expect(l?.valoresCandidatos, [11.30, 18.20]);
  });

  test('seção final: total rotulado vence parcela anterior', () {
    final l = interpretarTela(uber, [
      'Última viagem de Uber X',
      'Tarifa R\$ 11,30',
      'Total da viagem R\$ 18,20',
    ]);
    expect(l?.valor, 18.20);
  });

  test('seção final sem rótulo: primeiro valor (v64 intacto)', () {
    final l = interpretarTela(uber, [
      'Última viagem de Uber X',
      'R\$ 12,22',
    ]);
    expect(l?.valor, 12.22);
  });

  // Harley 30/12, lista Uber x Controle: Comfort 8:29 card
  // R$ 23,00, final R$ 33,03; diferença do dia R$ 10,08 =
  // 10,03 dessa corrida + 0,05 da taxa de cancelamento
  // (4,55 x 4,50). Final provado na seção última viagem
  // confirma mesmo divergindo grande do card; reajuste sem
  // prova segue fora do bruto.
  test('final provado maior que card confirma (Harley 23→33,03)', () {
    final r = processarEventosLeituraDetalhado(
      existentes: [pendente(valor: 23.00, km: 12.0, tempoEst: 15)],
      eventos: [
        ev(h(10, 25), [
          'Última viagem de Uber X',
          'R\$ 33,03',
          '20min40s',
          '18,49 km',
        ]),
      ],
    );
    expect(r.tocadas.single.valor, 33.03);
    expect(r.tocadas.single.reajusteAConfirmar, isFalse);
  });

  test('final menor sem prova completa não apaga o card', () {
    final r = processarEventosLeituraDetalhado(
      existentes: [pendente()],
      eventos: [
        ev(h(10, 25), ['Última viagem de Uber X', 'R\$ 15,00']),
      ],
    );
    expect(r.tocadas.single.valor, 18.20);
    expect(r.tocadas.single.reajusteAConfirmar, isTrue);
  });

  test('data da tela não vira bairro (print 30/12 11:53)', () {
    final l = interpretarTela(uber, [
      'UberX',
      'R\$ 28,42',
      '8 min (20,2 km)',
      'Local: Hoje, mais tarde',
      'Aceitar',
    ]);
    expect(l?.bairroDestino, isNot('Hoje'));
    expect(l?.bairroEmbarque, isNot('Hoje'));
  });
}
