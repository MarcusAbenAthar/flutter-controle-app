import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

/// v60 (rua 26/12 06:44–07:11, dumps 06:11 e 07:12): Uber
/// Comfort final R$ 13,39 anotada R$ 6,39 conferir, 1,3 km;
/// contadores com "card exclusiva lido da tela (99): R$ 6,39"
/// 2x, "card lista lido da tela (99): R$ 96,00" (banner
/// garantidos) e "card exclusiva (Uber): R$ 6,39". Dump: a
/// "oferta" Uber das 06:47 era a tela de preferências/filtros
/// ("Aceitar dinheiro" + Comfort), sem card nenhum; a tela
/// encerrada das 07:09 tinha "Última viagem de Comfort /
/// R$ 13,39" na árvore. Dia mostrava 1 corrida com 3 da 99
/// já feitas (rascunho sem valor sumia do resumo).
void main() {
  const uber = 'com.ubercab.driver';
  const app99 = 'com.app99.driver';
  EventoLeitura ev(String pacote, DateTime q, List<String> textos) =>
      EventoLeitura(quando: q, pacote: pacote, textos: textos);
  DateTime h(int hh, int mm, [int ss = 0]) =>
      DateTime(2026, 12, 26, hh, mm, ss);

  group('falsa oferta de preferências (v60)', () {
    test('Aceitar dinheiro + Comfort não é card', () {
      final l = interpretarTela(uber, [
        'Preferências',
        'Filtrar viagens com base nas preferências',
        'Uber Comfort',
        'Filtros de viagem e complementos',
        'Aceitar dinheiro',
        '1-4 min',
      ]);
      expect(l, isNull);
    });

    test('Aceitar seco continua card', () {
      final l = interpretarTela(uber, [
        'Uber Comfort',
        'R\$ 13,39',
        '5 min (1,3 km)',
        '15 min (7,2 km)',
        'Aceitar',
      ]);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.valor, 13.39);
      expect(l.kmIda, 1.3);
      expect(l.kmDestino, 7.2);
      // Tempo da viagem do card (trechos de km separados).
      expect(l.tempoMin, 15);
    });

    test('andamento e fecho não renotificam; nascimento sim', () {
      Corrida c(String status, double valor) => Corrida(
            data: '2026-12-26',
            hora: '06:54',
            valor: valor,
            origem: 'Uber',
            automatica: true,
            status: status,
            inicioMs: DateTime(2026, 12, 26, 6, 54).millisecondsSinceEpoch,
            cycleId: 'ciclo-v60',
            captureId: 'captura-v60',
          );
      final agora = DateTime(2026, 12, 26, 6, 54, 30);
      // Nascimento no aceite.
      expect(
          deveAvisarAnotada(
              antes: null, depois: c('rascunho', 13.39), agora: agora),
          isTrue);
      // Andamento atualizando km/tempo: silêncio.
      expect(
          deveAvisarAnotada(
              antes: c('rascunho', 13.39),
              depois: c('rascunho', 13.39),
              agora: agora),
          isFalse);
      // v75: fechamento silencioso — uma notificação por corrida.
      expect(
          deveAvisarAnotada(
              antes: c('rascunho', 13.39),
              depois: c('fechada', 13.39),
              agora: agora),
          isFalse);
    });
  });

  group('banner garantidos (v60)', () {
    test('R\$ 96 garantidos não é valor de card', () {
      final l = interpretarTela(app99, [
        'Valor lido da tela',
        'R\$ 96,00 garantidos',
        'Opções de corridas',
        'Toque para selecionar uma',
      ]);
      expect(l!.valor, 0);
    });

    test('banner em linha separada não rouba o card real', () {
      final l = interpretarTela(app99, [
        'Valor lido da tela',
        'Campanha garantidos',
        'R\$ 96,00',
        'R\$ 14,50',
        '6 min (3,1 km)',
        'Opções de corridas',
      ]);
      expect(l!.valor, 14.50);
      expect(l.valoresCandidatos, isNot(contains(96.0)));
    });
  });

  group('valor final vence o card (v60)', () {
    test('sequência real: card OCR 6,39, final 13,39 fecha', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(uber, h(6, 47), [
            'Valor lido da tela',
            'R\$ 6,39',
            'Uber Comfort',
            '5 min (1,3 km)',
            'Aceitar',
          ]),
          ev(uber, h(6, 54), ['Aguardando usuário']),
          ev(uber, h(6, 56), ['Destino de [nome]', 'Comfort']),
          ev(uber, h(7, 9), [
            'Última viagem de Comfort',
            'R\$ 13,39',
            '1 ponto',
            'HOJE',
            'Tendências de ganhos',
            'Hoje, mais tarde',
          ]),
        ],
      );
      expect(r.tocadas.length, 1);
      final c = r.tocadas.single;
      expect(c.valor, 13.39);
      expect(c.valorLidoDaTela, isFalse);
      expect(c.reajusteAConfirmar, isFalse);
      expect(c.valorConfirmado, 13.39);
      expect(c.rascunho, isFalse);
      expect(
        r.divergencias.any((d) => d.contains('13,39')),
        isTrue,
        reason: 'divergência card x final vai pro log',
      );
    });

    test('nó único "R\$ 13,39 Hoje às 6:53" não cai no filtro', () {
      final l = interpretarTela(uber, [
        'ÚLTIMA VIAGEM',
        'R\$ 13,39 Hoje às 6:53',
        'Comfort 1 ponto',
      ]);
      expect(l!.fase, FaseCorrida.encerrada);
      expect(l.valor, 13.39);
    });

    test('ganhos de hoje continua fora', () {
      final l = interpretarTela(uber, [
        'Última viagem',
        'Ganhos de hoje R\$ 210,00',
      ]);
      expect(l!.valor, 0);
    });
  });

  group('provisório fora do bruto e km de trecho (v60)', () {
    test('valor OCR sem final não consolida', () {
      final c = Corrida(
        data: '2026-12-26',
        hora: '06:54',
        valor: 6.39,
        origem: 'Uber',
        automatica: true,
        status: 'fechada',
        kmIda: 1.3,
        valorLidoDaTela: true,
      );
      expect(c.valorConfirmado, 0);
      expect(c.kmConfirmado, 0);
      expect(textoCorridaAnotada(c), contains('trecho 1,3 km'));
    });

    test('confirmado com km da corrida consolida os dois', () {
      final c = Corrida(
        data: '2026-12-26',
        hora: '06:54',
        valor: 13.39,
        origem: 'Uber',
        automatica: true,
        kmIda: 1.3,
        kmDestino: 7.2,
      );
      expect(c.valorConfirmado, 13.39);
      expect(c.kmConfirmado, closeTo(8.5, 0.001));
    });
  });

  group('repetido entre apps (v60)', () {
    test('mesmo valor OCR em 99 e Uber nasce provisório', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(app99, h(6, 44), [
            'Valor lido da tela',
            'R\$ 6,39',
            'Opções de corridas',
          ]),
          ev(app99, h(6, 45), ['Corrida aceita']),
          ev(uber, h(6, 47), [
            'Valor lido da tela',
            'R\$ 6,39',
            'Uber Comfort',
            'Aceitar',
          ]),
          ev(uber, h(6, 54), ['Aguardando usuário']),
        ],
      );
      final uberCorrida = r.tocadas.lastWhere((c) => c.origem == 'Uber');
      expect(uberCorrida.valor, 6.39);
      expect(uberCorrida.reajusteAConfirmar, isTrue);
      expect(uberCorrida.valorConfirmado, 0);
      expect(
        r.avisos.any((a) => a.contains('repetido entre apps')),
        isTrue,
      );
    });
  });

  group('cronômetro do card (v60)', () {
    test('tempo total ida + viagem nasce no card', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(uber, h(6, 47), [
            'Uber Comfort',
            'R\$ 13,39',
            '5 min (1,3 km)',
            '15 min (7,2 km)',
            'Aceitar',
          ]),
          ev(uber, h(6, 48), ['Aguardando usuário']),
        ],
      );
      final c = r.tocadas.single;
      expect(c.tempoIdaMin, 5);
      expect(c.tempoEstimadoMin, 15);
      expect(c.tempoTotalEstimadoMin, 20);
    });

    test('deslogou no fim: fecha pelo cronômetro marcado', () {
      final inicio = h(6, 48);
      final aberta = Corrida(
        data: '2026-12-26',
        hora: '06:48',
        valor: 13.39,
        origem: 'Uber',
        automatica: true,
        status: 'rascunho',
        inicioMs: inicio.millisecondsSinceEpoch,
        atualizadaMs: h(6, 55).millisecondsSinceEpoch,
        tempoIdaMin: 5,
        tempoEstimadoMin: 15,
        valorDoCard: true,
      );
      // Dentro do previsto: não fecha.
      expect(expirarRascunhosPresos([aberta], h(7, 5)), isEmpty);
      // Fim previsto 07:08 + silêncio: fecha marcada.
      final fechadas = expirarRascunhosPresos([aberta], h(7, 25));
      expect(fechadas, hasLength(1));
      expect(fechadas.single.rascunho, isFalse);
      expect(fechadas.single.valor, 13.39);
    });
  });

  group('consolidação do dia (v60)', () {
    test('pendentes 99 contam no dia, fora do total', () {
      Corrida corrida(String hora, String origem, double valor,
              {String status = 'fechada', bool lido = false}) =>
          Corrida(
            data: '2026-12-26',
            hora: hora,
            valor: valor,
            origem: origem,
            automatica: true,
            status: status,
            valorLidoDaTela: lido,
          );
      final todas = [
        corrida('05:38', '99', 0, status: 'pendente-valor'),
        corrida('05:52', '99', 0, status: 'rascunho'),
        corrida('06:20', '99', 0, status: 'pendente-valor'),
        corrida('06:54', 'Uber', 6.39, lido: true),
      ];
      final resumo = resumoLeitor(todas, h(7, 11));
      expect(resumo, contains('Hoje: 4 corridas'));
      expect(resumo, contains('R\$ 0,00'));
      expect(resumo, contains('4 aguardando valor'));
      final curto = resumoLeitorCurto(todas, h(7, 11));
      expect(curto, contains('Hoje: 4 corridas'));
      expect(curto, contains('aguardando'));
    });
  });
}
