import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/leitura_corrida.dart';

/// v55 (rua 25/12 19:29–20:00, dump sem máscara autorizado +
/// prints): duas Uber encadeadas sem card capturado fundiram
/// num registro só. O aceite da segunda foi só "Aguardando
/// usuário" no embarque (19:49), sem toast e sem oferta no
/// dump — screenshot+OCR nem disparou (nenhuma fase oferta).
/// No fim, "Atualizando ganhos…/Viagens concluídas" trazia o
/// total do dia desatualizado e a tela "Última viagem R$ X"
/// caía no bloqueio "Tendências de ganhos". Fixtures
/// mascaradas: só fases, valores, km/min e bairro/cidade.
void main() {
  const pacoteUber = 'com.ubercab.driver';
  EventoLeitura ev(DateTime q, List<String> textos) =>
      EventoLeitura(quando: q, pacote: pacoteUber, textos: textos);
  DateTime h(int hh, int mm, [int ss = 0]) =>
      DateTime(2026, 12, 25, hh, mm, ss);

  group('encadeada Uber sem card (v55)', () {
    test('aguardando → andamento → silêncio → aguardando de novo: '
        'duas corridas separadas', () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        // Corrida 1: embarque 19:29, andamento 18 min/8,6 km.
        ev(h(19, 29, 45), ['Aguardando usuário', '1 min', '0,1 km']),
        ev(h(19, 30, 5), ['Destino de [nome]', '18 min', '8,6 km']),
        ev(h(19, 35, 31), ['Destino de [nome]', '14 min', '6,5 km']),
        ev(h(19, 47, 49), ['Destino de [nome]', '0 min', '0 km']),
        // Navegação até o embarque da próxima é sem-fase (não
        // entra na fila): silêncio de ~90 s.
        // Corrida 2: embarque 19:49, andamento 8 min/3,8 km.
        ev(h(19, 49, 21), ['Aguardando usuário', '2 min', '0,8 km']),
        ev(h(19, 51, 43), ['Destino de [nome]', '8 min', '3,8 km']),
        // 19:55: "Solicitações pausadas" na MESMA corrida não
        // separa (não é embarque).
        ev(h(19, 55, 15), [
          'Entrega ⸱ UberX',
          'Solicitações pausadas',
          '5 min',
          '2,1 km',
        ]),
        ev(h(20, 0, 15), ['Destino de [nome]', '0 min', '0 km']),
        // Resumo do período: total do dia, não valor da corrida.
        ev(h(20, 0, 25), [
          'Atualizando ganhos…',
          'Viagens concluídas',
          'R\$ 22,52',
        ]),
        // Última viagem com carrossel de tendências junto.
        ev(h(20, 0, 34), [
          'Última viagem de Uber X',
          'R\$ 14,40',
          'Tendências de ganhos',
        ]),
      ]);
      expect(r.tocadas.length, 2);
      final primeira = r.tocadas[0];
      final segunda = r.tocadas[1];
      // Primeira fechou no último andamento visto, valor
      // pendente (card nunca capturado, nada inventado).
      expect(primeira.status, 'pendente-valor');
      expect(primeira.valor, 0);
      expect(primeira.kmDestino, 8.6);
      expect(
          DateTime.fromMillisecondsSinceEpoch(primeira.fimMs), h(19, 47, 49));
      // Segunda nasceu separada e fechou com o valor da última
      // viagem — não com o total do dia do resumo.
      expect(segunda.inicioMs, h(19, 49, 21).millisecondsSinceEpoch);
      expect(segunda.status, 'fechada');
      expect(segunda.valor, 14.40);
      expect(segunda.kmDestino, 3.8);
      expect(r.avisos.join('\n'),
          contains('embarque novo fechou a anterior (Uber)'));
    });

    test('aguardando repetido no embarque não separa a própria corrida',
        () {
      final r = processarEventosLeituraDetalhado(existentes: const [], eventos: [
        ev(h(19, 29, 45), ['Aguardando usuário', '1 min', '0,1 km']),
        ev(h(19, 29, 52), ['Aguardando usuário']),
        ev(h(19, 30, 2), ['Aguardando o usuário']),
        ev(h(19, 30, 5), ['Destino de [nome]', '18 min', '8,6 km']),
      ]);
      expect(r.tocadas.length, 1);
      expect(r.tocadas.single.status, 'rascunho');
    });
  });

  group('valor no encerramento (v55)', () {
    test('resumo do período não vira valor da corrida', () {
      final l = interpretarTela(pacoteUber, [
        'Atualizando ganhos…',
        'Viagens concluídas',
        'Viagens oferecidas',
        'R\$ 22,52',
      ]);
      expect(l!.fase, FaseCorrida.encerrada);
      expect(l.valor, 0);
    });

    test('última viagem vence o bloqueio de tendências', () {
      final l = interpretarTela(pacoteUber, [
        'Última viagem de Uber X',
        'R\$ 14,40',
        'Tendências de ganhos',
        '+R\$ 9,50',
      ]);
      expect(l!.fase, FaseCorrida.encerrada);
      expect(l.valor, 14.40);
    });

    test('tendências sozinha continua ignorada', () {
      final l = interpretarTela(pacoteUber, [
        'Tendências de ganhos',
        '+R\$ 9,50',
        '1-4 min',
      ]);
      expect(l, isNull);
    });
  });
}
