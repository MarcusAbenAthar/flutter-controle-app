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
