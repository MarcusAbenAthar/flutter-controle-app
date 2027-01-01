import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/leitura_corrida.dart';

/// v56 (rua 25/12 20:24, "mais rápido e focado"): card azul
/// Uber e card individual 99 só têm "Aceitar" — exigir
/// Aceitar+Recusar fazia a oferta nunca ser classificada, o
/// OCR nunca disparar e o valor ser descartado (dump 20:02:
/// nenhuma fase oferta em 100 telas). Radar de Viagens
/// ("Selecionar") é candidato, selecionar não é aceitar.
void main() {
  const uber = 'com.ubercab.driver';
  const app99 = 'com.app99.driver';
  EventoLeitura ev(String pacote, DateTime q, List<String> textos) =>
      EventoLeitura(quando: q, pacote: pacote, textos: textos);
  DateTime h(int mm, [int ss = 0]) => DateTime(2026, 12, 25, 21, mm, ss);

  group('card só-Aceitar vira oferta (v56)', () {
    test('Uber azul com valor na árvore: oferta desconhecida com valor', () {
      final l = interpretarTela(uber, [
        'UberX',
        'R\$ 18,50',
        '4 min (1,2 km)',
        '12 min (6,0 km)',
        'Centro, Campinas - SP',
        'Aceitar',
      ]);
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.tipoOferta, 'desconhecida');
      expect(l.valor, 18.50);
    });

    test('Uber só-Aceitar sem valor, com min/km e categoria: oferta '
        '(OCR dispara no nativo)', () {
      final l = interpretarTela(uber, [
        'Comfort',
        '3 min (0,9 km)',
        '10 min (5,1 km)',
        'Aceitar',
      ]);
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.tipoOferta, 'desconhecida');
      expect(l.valor, 0);
    });

    test('99 individual só-Aceitar com R\$/km: oferta, R\$/km não é valor', () {
      final l = interpretarTela(app99, [
        '99Pop',
        'R\$ 2,31/km',
        '5 min (7,0 km)',
        'Aceitar',
      ]);
      expect(l, isNotNull);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.valor, 0);
    });

    test('Aceitar sozinho sem sinal de card não é oferta', () {
      expect(interpretarTela(uber, ['Aceitar']), isNull);
    });

    test('oferta recusada/expirada sem aceite não registra', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(uber, h(0), ['UberX', 'R\$ 18,50', '12 min (6,0 km)', 'Aceitar']),
          // Card some, volta a espera: nada nasceu.
          ev(uber, h(1), [
            'Preferências de solicitações',
            'Definir meu destino',
            'Status da solicitação',
          ]),
        ],
      );
      expect(r.tocadas, isEmpty);
    });

    test('duas ofertas em sequência curta: pendente é a última e '
        'o aceite confirma ela', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(uber, h(0, 0), [
            'UberX',
            'R\$ 12,00',
            '8 min (4,0 km)',
            'Exclusivo',
            'Aceitar',
          ]),
          ev(uber, h(0, 4), [
            'UberX',
            'R\$ 21,00',
            '14 min (7,5 km)',
            'Exclusivo',
            'Aceitar',
          ]),
          ev(uber, h(0, 9), ['Aguardando usuário', '2 min', '0,8 km']),
        ],
      );
      expect(r.tocadas.length, 1);
      expect(r.tocadas.single.valor, 21.00);
      expect(r.tocadas.single.valorDoCard, isTrue);
    });
  });

  group('Radar de Viagens (v56)', () {
    test('Radar selecionado sem aceite não registra', () {
      final l = interpretarTela(uber, [
        'Radar de viagens',
        'UberX',
        'R\$ 16,40',
        '9 min (5,2 km)',
        'Selecionar',
      ]);
      expect(l!.fase, FaseCorrida.oferta);
      expect(l.tipoOferta, 'radar');
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(uber, h(5), [
            'Radar de viagens',
            'UberX',
            'R\$ 16,40',
            '9 min (5,2 km)',
            'Selecionar',
          ]),
        ],
      );
      expect(r.tocadas, isEmpty);
      expect(
        r.cardsPendentes.values
            .where((c) => c.app == 'Uber')
            .firstOrNull
            ?.tipoOferta,
        'radar',
      );
      expect(r.avisos.join('\n'), contains('card radar capturado'));
    });

    test('Radar → aceite registra com valor do Radar marcado conferir', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(uber, h(5), [
            'Radar de viagens',
            'UberX',
            'R\$ 16,40',
            '9 min (5,2 km)',
            'Selecionar',
          ]),
          ev(uber, h(6), ['Aguardando usuário', '3 min', '1,0 km']),
          ev(uber, h(8), ['Destino de [nome]', '9 min', '5,2 km']),
        ],
      );
      expect(r.tocadas.length, 1);
      final c = r.tocadas.single;
      expect(c.valor, 16.40);
      expect(c.valorDoCard, isTrue);
      expect(c.reajusteAConfirmar, isTrue);
    });

    test('lista 99 continua lista, não radar', () {
      final l = interpretarTela(app99, [
        'Opções de corridas',
        'Toque para selecionar uma',
        'R\$ 14,00',
        'Escolher',
      ]);
      expect(l!.tipoOferta, 'lista');
    });
  });

  group('contadores de oferta (v56)', () {
    test('textoContadores distingue exclusiva/radar/lista e destino', () {
      final e = EstadoLeitor(
        contOfertaVista: 5,
        contOfertaExclusiva: 3,
        contOfertaRadar: 1,
        contOfertaLista: 1,
        contOfertaArvore: 2,
        contOfertaOcr: 3,
        contOfertaOcrValor: 2,
        contOfertaSemCaptura: 1,
        ofertaMotivo: 'ocr-com-valor (Uber)',
        ofertaMotivoEm: DateTime(2026, 12, 25, 21, 3, 4),
      );
      final t = textoContadores(e, DateTime(2026, 12, 25, 21, 30));
      expect(t, contains('Cards de oferta vistos: 5'));
      expect(t, contains('exclusiva 3, radar 1, lista 99 1'));
      expect(t, contains('OCR com valor 2'));
      expect(t, contains('ocr-com-valor (Uber)'));
    });

    test('estadoLeitorDeMapa lê os contadores novos', () {
      final e = estadoLeitorDeMapa({
        'contFaseOferta': 7,
        'contOfertaVista': 5,
        'contOfertaRadar': 2,
        'ofertaMotivo': 'intervalo-minimo-entre-capturas (99)',
      });
      expect(e.contFaseOferta, 7);
      expect(e.contOfertaVista, 5);
      expect(e.contOfertaRadar, 2);
      expect(e.ofertaMotivo, contains('intervalo-minimo'));
    });
  });
}
