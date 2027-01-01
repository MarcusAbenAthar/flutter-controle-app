import 'package:controle/services/leitura_corrida.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('rastreio por ciclo', () {
    test('linha sem PII e resumo nomeia ciclo nao confirmado', () {
      final t = TransicaoCiclo(
        id: idCiclo('99', DateTime(2026, 12, 30, 12), 'assinatura'),
        quando: DateTime(2026, 12, 30, 12),
        etapa: EtapaCiclo.oferta,
        resultado: ResultadoCiclo.expirado,
        motivo: 'retrato-expirado',
      );
      expect(t.linha(), contains('[CICLO]'));
      expect(t.linha(), isNot(contains('assinatura')));
      final resumo = resumoCiclos(t.linha());
      expect(resumo, contains('parou em oferta/expirado'));
      expect(resumo, contains('NÃO confirmada'));
    });

    test('pacote explica faltante pela secao de ciclos', () {
      final pacote = montarPacoteFeedback(
        versaoApp: '1.84.0',
        versaoCodigo: 90,
        estado: const EstadoLeitor(),
        corridasRecentes: const [],
        logMascarado:
            '[CICLO] ts=12:00:00 id=99-abcd etapa=aceite '
            'resultado=pendente motivo=aceite-sem-retrato',
        agora: DateTime(2026, 12, 30, 15),
      );
      expect(pacote, contains('== Ciclos de leitura (rastreio) =='));
      expect(pacote, contains('aceite-sem-retrato'));
    });

    test('exatamente dois km/tempos sem contexto ficam pendentes', () {
      final leitura = interpretarTela('com.app99.driver', [
        'Nova corrida', '99Pop', 'R\$ 20,00',
        '2,0 km', '8,0 km', '5 min', '15 min', 'Aceitar',
      ], quando: DateTime(2026, 12, 30, 12));
      expect(leitura, isNotNull);
      expect(leitura!.extracaoAmbigua, isTrue);
      expect(leitura.kmIda + leitura.kmDestino, 0);
      expect(leitura.tempoMin + leitura.tempoIdaMin, 0);
    });

    test('pares km+tempo do card tem contexto estrutural', () {
      final leitura = interpretarTela('com.ubercab.driver', [
        'Exclusivo', 'Comfort', 'R\$ 30,00',
        '4 min (1.5 km)', '16 min (13.5 km)', 'Aceitar',
      ], quando: DateTime(2026, 12, 30, 12));
      expect(leitura!.extracaoAmbigua, isFalse);
      expect(leitura.kmIda, 1.5);
      expect(leitura.kmDestino, 13.5);
      expect(leitura.tempoIdaMin, 4);
      expect(leitura.tempoMin, 16);
    });

    test('ponta a ponta: mesmo cycleId em todas as etapas', () {
      EventoLeitura ev(DateTime q, List<String> textos) => EventoLeitura(
          quando: q, pacote: 'com.ubercab.driver', textos: textos);
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(DateTime(2026, 12, 30, 10), [
            'Exclusivo', 'Comfort', 'R\$ 30,00',
            '4 min (1.5 km)', '16 min (13.5 km)', 'Aceitar',
          ]),
          ev(DateTime(2026, 12, 30, 10, 0, 20), ['Corrida aceita']),
          ev(DateTime(2026, 12, 30, 10, 25),
              ['Você ganhou', 'R\$ 30,00', '16 min (13.5 km)']),
        ],
      );
      final linhas = r.avisos.where((a) => a.contains('[CICLO]')).toList();
      final ids = linhas
          .map((a) => RegExp(r'id=(\S+)').firstMatch(a)!.group(1))
          .toSet();
      expect(ids, hasLength(1), reason: linhas.join('\n'));
      for (final etapa in [
        'capturado', 'interpretado', 'oferta', 'aceite',
        'persistida', 'confirmada',
      ]) {
        expect(linhas.any((a) => a.contains('etapa=$etapa')), isTrue,
            reason: etapa);
      }
      expect(r.tocadas.single.cycleId, ids.single);
    });

    test('oferta X e aceite Y sem casamento: ids diferentes', () {
      EventoLeitura ev(DateTime q, List<String> textos) => EventoLeitura(
          quando: q, pacote: 'com.ubercab.driver', textos: textos);
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(DateTime(2026, 12, 30, 10), [
            'Exclusivo', 'Comfort', 'R\$ 30,00',
            '4 min (1.5 km)', '16 min (13.5 km)', 'Aceitar',
          ]),
          // Aceite 20 min depois: fora da janela de casamento.
          ev(DateTime(2026, 12, 30, 10, 20), ['Corrida aceita']),
        ],
      );
      final linhas = r.avisos.where((a) => a.contains('[CICLO]')).toList();
      final oferta = linhas.firstWhere((a) => a.contains('etapa=oferta'));
      final aceite = linhas.firstWhere(
          (a) => a.contains('motivo=aceite-sem-retrato'));
      String idDe(String a) =>
          RegExp(r'id=(\S+)').firstMatch(a)!.group(1)!;
      expect(idDe(oferta), isNot(idDe(aceite)));
    });

    test('extracao ambigua: >2 km sem contexto nao ganha dono', () {
      final leitura = interpretarTela('com.app99.driver', [
        'Nova corrida',
        '99Pop',
        'R\$ 20,00',
        '2,0 km',
        '8,0 km',
        '30,0 km',
        'Aceitar',
      ], quando: DateTime(2026, 12, 30, 12));
      expect(leitura, isNotNull);
      expect(leitura!.extracaoAmbigua, isTrue);
      expect(leitura.kmIda + leitura.kmDestino, 0);
    });
  });
}
