import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/leitura_corrida.dart';

/// v59 (rua 26/12 05:38–06:11, dump 100 telas): aceite 99
/// 05:38, lista voltou 05:48, toast da segunda não veio e o
/// andamento-fraco dela (05:52) foi absorvido pela primeira
/// presa. OCR leu categoria/tempo/km mas nenhum valor nos
/// três tipos de card. Depurador: 33 andamento-fraco + 57
/// sem-fase em 100 telas (amostragem/cota no nativo).
void main() {
  const uber = 'com.ubercab.driver';
  const app99 = 'com.app99.driver';
  EventoLeitura ev(String pacote, DateTime q, List<String> textos) =>
      EventoLeitura(quando: q, pacote: pacote, textos: textos);
  DateTime h(int mm, [int ss = 0]) => DateTime(2026, 12, 26, 5, mm, ss);

  group('fim 99 / segunda corrida (v59)', () {
    test('sequência real mascarada: lista + fraco tardio separa', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(app99, h(38, 10), ['Corrida aceita']),
          ev(app99, h(40), ['32 km/h', 'Gravando']),
          ev(app99, h(45), ['28 km/h', 'Gravando']),
          // Corrida 1 acabou: lista volta (container sem texto).
          ev(app99, h(48, 42), [
            'Lista de corridas sem texto exposto',
            'Valor lido da tela',
            'Opções de corridas',
          ]),
          // Sem toast da segunda: andamento-fraco 4 min depois.
          ev(app99, h(52, 42), ['41 km/h', 'Gravando']),
          ev(app99, h(58), ['35 km/h', 'Gravando']),
        ],
      );
      expect(r.tocadas.length, 2);
      final primeira = r.tocadas.first;
      final segunda = r.tocadas.last;
      expect(primeira.rascunho, isFalse);
      expect(primeira.valorPendente, isTrue);
      expect(segunda.rascunho, isTrue);
      expect(segunda.inicioMs, h(52, 42).millisecondsSinceEpoch);
    });

    test('fraco logo após a lista não separa (overlay da mesma)', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(app99, h(38, 10), ['Corrida aceita']),
          ev(app99, h(45), ['28 km/h', 'Gravando']),
          ev(app99, h(48, 42), [
            'Lista de corridas sem texto exposto',
            'Opções de corridas',
          ]),
          ev(app99, h(48, 55), ['30 km/h', 'Gravando']),
        ],
      );
      expect(r.tocadas.length, 1);
      expect(r.tocadas.single.rascunho, isTrue);
    });

    test('aceite forte confirma card mesmo com fraco atualizando', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(app99, h(38, 10), ['Corrida aceita']),
          ev(app99, h(48, 42), [
            'Lista de corridas sem texto exposto',
            'Opções de corridas',
          ]),
          ev(app99, h(49), ['30 km/h', 'Gravando']),
          ev(app99, h(50), ['Corrida aceita']),
        ],
      );
      expect(r.tocadas.length, 2);
      expect(r.tocadas.first.rascunho, isFalse);
      expect(r.tocadas.last.rascunho, isTrue);
    });
  });

  group('OCR degradado (v59)', () {
    List<String> cardOcr(List<String> linhas) => [
      'Valor lido da tela',
      'UberX',
      ...linhas,
      '8 min (5,5 km)',
      '15 min (8,8 km)',
      'Selecionar',
      'Radar de viagens',
    ];

    test('RS com ponto decimal', () {
      final l = interpretarTela(uber, cardOcr(['RS 18.50']));
      expect(l!.valor, 18.50);
      expect(l.tipoOferta, 'radar');
    });

    test('R§ e R5', () {
      expect(interpretarTela(uber, cardOcr(['R§ 21,40']))!.valor, 21.40);
      expect(interpretarTela(uber, cardOcr(['R5 21,40']))!.valor, 21.40);
    });

    test('valor partido em blocos R\$ | 18,50', () {
      final l = interpretarTela(uber, cardOcr(['R\$', '18,50']));
      expect(l!.valor, 18.50);
    });

    test('valor partido R\$ 18 | ,50', () {
      final l = interpretarTela(uber, cardOcr(['R\$ 18', ',50']));
      expect(l!.valor, 18.50);
    });

    test('linha canônica do nativo manda', () {
      final l = interpretarTela(uber, cardOcr(['R\$ 23,78']));
      expect(l!.valor, 23.78);
    });

    test('tendência +R\$ continua fora', () {
      final l = interpretarTela(uber, cardOcr(['+R\$ 2']));
      expect(l!.valor, 0);
    });
  });

  group('depurador redesenhado (v59)', () {
    test('cobertura por fase aparece nos contadores', () {
      final e = EstadoLeitor(
        diagCobertura:
            '87/300 telas, aceita 2, oferta 6, repetidas colapsadas 41',
      );
      final t = textoContadores(e, DateTime(2026, 12, 26, 6, 30));
      expect(t, contains('Depurador: 87/300 telas'));
      expect(t, contains('repetidas colapsadas 41'));
    });
  });
}
