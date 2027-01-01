import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

/// v68: feedback 26/12 16:39 (v67 real, campanha 99).
/// Avanco provado: aceite 16:19 nasceu com valor do card via
/// OCR (R$ 7,60, embarque 1,4 + viagem 3,0 km), candidatos
/// recusados 16:17 nao registraram. Defeitos: tela Ganho
/// Garantido classificada encerrada, endereco OCR com s/n
/// vazando no log mascarado, corrida fechada sem tela final
/// presa em rascunho (cronometro pedia 15 min de silencio).
/// Sequencias mascaradas, sem nome/endereco real.
void main() {
  const app99 = 'com.app99.driver';
  DateTime h(int hh, int mm, [int ss = 0]) =>
      DateTime(2026, 12, 26, hh, mm, ss);
  EventoLeitura ev(DateTime q, List<String> t) =>
      EventoLeitura(quando: q, pacote: app99, textos: t);

  group('valor do card no aceite (v67 provado, v68 mantem)', () {
    test('99 16:19 lista + OCR + aceita nasce com valor', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(16, 19, 8), ['Lista de corridas sem texto exposto']),
          ev(h(16, 19, 8), [
            'Valor lido da tela',
            'R\$ 7,60',
            'R\$7,60',
            'R\$1,72/km',
            'R\$1,34 por deslocamento incl.',
            '5 min (1,4 km)',
            '7 min (3 km)',
          ]),
          ev(h(16, 19, 13), ['Corrida aceita']),
        ],
      );
      final c = r.tocadas.single;
      expect(c.valor, 7.60);
      expect(c.valorDoCard, isTrue);
      expect(c.valorLidoDaTela, isTrue);
      expect(c.kmIda, 1.4);
      expect(c.kmDestino, 3.0);
      expect(r.valoresDoCard, 1);
      expect(r.valoresLidosDaTela, 1);
    });

    test('candidatos recusados 16:17 nao registram', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(16, 17, 6), [
            'Valor lido da tela',
            'R\$ 17,30',
            'R\$1,51/km',
            '4 min (966 m)',
            '22 min (10,5 km)',
          ]),
          ev(h(16, 17, 18), [
            'Valor lido da tela',
            'R\$ 22,00',
            'R\$1,53/km',
            '5 min (1,5 km)',
            '20 min (12,9 km)',
          ]),
        ],
      );
      expect(r.tocadas, isEmpty);
    });
  });

  group('campanha nao e encerrada (v68)', () {
    test('Ganho Garantido nao vira fase nem valor', () {
      final l = interpretarTela(app99, [
        'Ganho Garantido',
        'Detalhes da corrida',
        'Você finalizou 7 corrida(s)',
        'corrida(s) para a próxima fase',
        '8 corrida(s)',
        'R\$96',
        '11 corrida(s)',
        'R\$137',
        'Taxa de Finalização',
      ], quando: h(16, 12, 31));
      expect(l, isNull);
    });
  });

  group('mascara endereco s/n (v68)', () {
    test('logradouro com s/n nao sai no log', () {
      expect(
        mascararLinha('Estrada Exemplo Parada, s/n - Bairro Exemplo'),
        '[endereco oculto]',
      );
      expect(mascararLinha('Centro, Campinas - SP'), 'Centro, Campinas - SP');
    });
  });

  group('cronometro fecha sem tela final (v68)', () {
    Corrida rascunho() => Corrida(
      id: 'c1619',
      data: '2026-12-26',
      hora: '16:19',
      valor: 7.60,
      origem: '99',
      automatica: true,
      status: 'rascunho',
      kmIda: 1.4,
      kmDestino: 3.0,
      tempoMin: 7,
      tempoEstimadoMin: 7,
      tempoIdaMin: 5,
      valorDoCard: true,
      valorLidoDaTela: true,
      inicioMs: h(16, 19, 13).millisecondsSinceEpoch,
      atualizadaMs: h(16, 33, 6).millisecondsSinceEpoch,
    );

    test('16:39 fecha; sem valor final observado continua em conferir', () {
      final alteradas = expirarRascunhosPresos([rascunho()], h(16, 39, 26));
      final c = alteradas.single;
      expect(c.status, 'fechada');
      expect(c.valor, 7.60);
      // A duração é compatível, mas o cronômetro não prova o
      // valor final. A corrida fecha sem sair da fila de conferência.
      expect(c.reajusteAConfirmar, isTrue);
      expect(c.valorLidoDaTela, isTrue);
      expect(c.confirmado, isFalse);
      expect(c.fimMs, h(16, 33, 6).millisecondsSinceEpoch);
    });

    test('dentro do previsto nao fecha', () {
      final alteradas = expirarRascunhosPresos([rascunho()], h(16, 30));
      expect(alteradas, isEmpty);
    });
  });
}
