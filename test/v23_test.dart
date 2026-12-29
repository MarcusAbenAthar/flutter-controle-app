import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/leitura_corrida.dart';

/// v23: interruptor principal "Monitoramento de corridas".
/// Desligado = zero leitura (portão nativo em
/// CorridaAccessibilityService, antes de qualquer coleta);
/// permissão de acessibilidade intacta. Estado inicial robusto
/// (padrões ligados sincronizados ao abrir) e sinal de vida
/// (último evento Uber/99) para distinguir "ativo sem tela
/// nova" de "serviço morto".
void main() {
  group('estado do leitor / padrões', () {
    test('mapa vazio/ausente usa padrões seguros sem religar na mão', () {
      for (final m in <Map<String, dynamic>?>[null, {}]) {
        final e = estadoLeitorDeMapa(m);
        // Monitoramento mantém o padrão ligado para mapas legados.
        expect(e.monitoramentoLigado, isTrue);
        // Depurador nasce desligado por privacidade; só liga por escolha.
        expect(e.depuradorLigado, isFalse);
        expect(e.servicoAtivo, isFalse);
        expect(e.ultimoEvento, isNull);
        expect(e.monitorando, isFalse);
      }
    });

    test('monitorando exige acessibilidade E monitoramento', () {
      expect(
          estadoLeitorDeMapa(
                  {'servicoAtivo': true, 'monitoramentoLigado': true})
              .monitorando,
          isTrue);
      expect(
          estadoLeitorDeMapa(
                  {'servicoAtivo': true, 'monitoramentoLigado': false})
              .monitorando,
          isFalse);
      expect(
          estadoLeitorDeMapa(
                  {'servicoAtivo': false, 'monitoramentoLigado': true})
              .monitorando,
          isFalse);
    });

    test('sinal de vida: último evento com hora e app', () {
      final quando = DateTime(2026, 12, 23, 8, 47, 12);
      final e = estadoLeitorDeMapa({
        'servicoAtivo': true,
        'monitoramentoLigado': true,
        'ultimoEventoMs': quando.millisecondsSinceEpoch,
        'ultimoEventoPacote': 'com.ubercab.driver',
      });
      expect(e.ultimoEvento, quando);
      expect(e.ultimoEventoApp, 'Uber');
      final texto = textoSinalVida(e, DateTime(2026, 12, 23, 9, 0));
      expect(texto, contains('Monitoramento ligado'));
      expect(texto, contains('hoje às 08:47:12'));
      expect(texto, contains('(Uber)'));
    });

    test('sem evento ainda: diz isso, sem inventar', () {
      final e = estadoLeitorDeMapa(
          {'servicoAtivo': true, 'monitoramentoLigado': true});
      final texto = textoSinalVida(e, DateTime(2026, 12, 23, 9, 0));
      expect(texto, contains('nenhum evento Uber/99 ainda'));
    });

    test('desligado no app x desligado no Android são distintos',
        () {
      final desligadoApp = textoSinalVida(
          estadoLeitorDeMapa(
              {'servicoAtivo': true, 'monitoramentoLigado': false}),
          DateTime(2026, 12, 23, 9, 0));
      expect(desligadoApp, contains('Monitoramento desligado'));
      expect(desligadoApp, contains('Sem registro de quando'));
      expect(desligadoApp, contains('nenhuma tela'));
      expect(desligadoApp, contains('permissão do Android continua'));

      final desligadoAndroid = textoSinalVida(
          estadoLeitorDeMapa(
              {'servicoAtivo': false, 'monitoramentoLigado': true}),
          DateTime(2026, 12, 23, 9, 0));
      expect(desligadoAndroid,
          contains('configurações de acessibilidade do Android'));
    });

    test('evento de outro dia mostra a data', () {
      final quando = DateTime(2026, 12, 22, 21, 5, 3);
      final e = estadoLeitorDeMapa({
        'servicoAtivo': true,
        'monitoramentoLigado': true,
        'ultimoEventoMs': quando.millisecondsSinceEpoch,
        'ultimoEventoPacote': 'com.taxis99.driver',
      });
      final texto = textoSinalVida(e, DateTime(2026, 12, 23, 9, 0));
      expect(texto, contains('22/12 às 21:05:03'));
      expect(texto, contains('(99)'));
    });
  });

  group('notificação própria nunca vira corrida', () {
    test('persistente de monitoramento desligado é ignorada', () {
      expect(
          interpretarTela('com.ubercab.driver', [
            'Monitoramento desligado — toque para religar',
            'Nenhuma tela está sendo lida. Religue em Conta > '
                'Leitura automática de corrida.',
            'Entrega ⸱ Comfort',
            '19 min • 8,0 km',
          ]),
          isNull);
    });
  });
}
