import 'package:controle/services/leitura_corrida.dart';
import 'package:flutter_test/flutter_test.dart';

/// v26: servico desliga sozinho depois de um tempo (rua 23/12
/// 16h43: 196 dumps, depois "sem sinal desde 16:32"). XML volta
/// a filtrar pacotes, throttle no servico, queda registrada e
/// orientacao de bateria do HyperOS na Conta.
void main() {
  group('queda do servico e bateria (v26)', () {
    final agora = DateTime(2026, 12, 23, 16, 43);

    test('mapa nativo traz morte e bateria', () {
      final e = estadoLeitorDeMapa({
        'servicoAtivo': true,
        'morteMotivo': 'onDestroy',
        'morteMs': DateTime(2026, 12, 23, 16, 32, 9)
            .millisecondsSinceEpoch,
        'bateriaSemRestricoes': false,
      });
      expect(e.morteMotivo, 'onDestroy');
      expect(e.morteQuando, DateTime(2026, 12, 23, 16, 32, 9));
      expect(e.bateriaSemRestricoes, isFalse);
    });

    test('contadores mostram a ultima queda com hora', () {
      final e = EstadoLeitor(
        servicoAtivo: true,
        contEventos: 17976,
        contUber: 1495,
        cont99: 76,
        contOutros: 17699,
        contDumps: 196,
        morteMotivo: 'onUnbind',
        morteQuando: DateTime(2026, 12, 23, 16, 32, 9),
      );
      final texto = textoContadores(e, agora);
      expect(texto, contains('Última queda do serviço: onUnbind'));
      expect(texto, contains('16:32:09'));
    });

    test('sem sinal orienta bateria/inicio automatico HyperOS', () {
      final e = EstadoLeitor(
        servicoAtivo: true,
        servicoConectado: false,
        monitoramentoLigado: true,
        heartbeat: DateTime(2026, 12, 23, 16, 32, 9),
      );
      final texto = textoSinalVida(e, agora);
      expect(texto, contains('sem sinal desde'));
      expect(texto, contains('libere a bateria'));
      expect(texto, contains('início automático'));
      expect(texto, contains('trave o Controle nos recentes'));
    });

    test('descarte executor-ocupado tem rotulo simples', () {
      expect(rotuloDescarte('executor-ocupado'),
          contains('ocupado'));
    });

    test('mapa antigo sem campos novos usa padroes seguros', () {
      final e = estadoLeitorDeMapa({'servicoAtivo': true});
      expect(e.morteMotivo, '');
      expect(e.morteQuando, isNull);
      expect(e.bateriaSemRestricoes, isFalse);
    });
  });
}
