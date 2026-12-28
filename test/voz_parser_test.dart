import 'package:controle/services/comandos.dart';
import 'package:controle/services/voz_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('interpretarComando — lançar corrida', () {
    test('"mais 43 e 18" → 43.18', () {
      final c = interpretarComando('mais 43 e 18');
      expect(c.tipo, TipoComandoVoz.lancarCorrida);
      expect(c.valor, closeTo(43.18, 0.001));
    });

    test('"cinquenta e dois reais e quinze centavos" → 52.15', () {
      final c =
          interpretarComando('cinquenta e dois reais e quinze centavos');
      expect(c.tipo, TipoComandoVoz.lancarCorrida);
      expect(c.valor, closeTo(52.15, 0.001));
    });

    test('"lança 52,15 no Uber" → 52.15 Uber', () {
      final c = interpretarComando('lança 52,15 no Uber');
      expect(c.tipo, TipoComandoVoz.lancarCorrida);
      expect(c.valor, closeTo(52.15, 0.001));
      expect(c.origem, 'Uber');
    });

    test('"acabei de fazer mais 10,10 na 99" → 10.10 na 99', () {
      final c = interpretarComando('acabei de fazer mais 10,10 na 99');
      expect(c.tipo, TipoComandoVoz.lancarCorrida);
      expect(c.valor, closeTo(10.10, 0.001));
      expect(c.origem, '99');
    });

    test('"quarenta e três reais e dezoito centavos" → 43.18', () {
      final c =
          interpretarComando('quarenta e três reais e dezoito centavos');
      expect(c.valor, closeTo(43.18, 0.001));
    });

    test('"mais cinquenta e dois" → 52 (sem centavos inventados)', () {
      final c = interpretarComando('mais cinquenta e dois');
      expect(c.valor, closeTo(52, 0.001));
    });

    test('"mais 50" → 50', () {
      expect(interpretarComando('mais 50').valor, closeTo(50, 0.001));
    });
  });

  group('interpretarComando — outros comandos', () {
    test('"fechar o dia, km final 377"', () {
      final c = interpretarComando('fechar o dia, km final 377');
      expect(c.tipo, TipoComandoVoz.fecharDia);
      expect(c.kmFinal, closeTo(377, 0.001));
    });

    test('"quanto eu fiz hoje?"', () {
      expect(interpretarComando('quanto eu fiz hoje?').tipo,
          TipoComandoVoz.resumoHoje);
    });

    test('confirma / cancela', () {
      expect(interpretarComando('confirma').tipo, TipoComandoVoz.confirmar);
      expect(interpretarComando('pode lançar').tipo,
          TipoComandoVoz.confirmar);
      expect(interpretarComando('cancela').tipo, TipoComandoVoz.cancelar);
      expect(interpretarComando('não').tipo, TipoComandoVoz.cancelar);
    });

    test('desconhecido não lança nada', () {
      expect(interpretarComando('bom dia').tipo,
          TipoComandoVoz.desconhecido);
      expect(interpretarComando('').tipo, TipoComandoVoz.desconhecido);
    });
  });

  group('escolherCaminhoVoz — IF do Marcus', () {
    test('Android 15 (SDK 35) → botão interno', () {
      expect(
        escolherCaminhoVoz(sdkInt: 35, appFunctionsDisponivel: true),
        CaminhoVoz.botaoInterno,
      );
      expect(
        escolherCaminhoVoz(sdkInt: 35, appFunctionsDisponivel: false),
        CaminhoVoz.botaoInterno,
      );
    });

    test('Android 16 (SDK 36) com AppFunctions → Gemini', () {
      expect(
        escolherCaminhoVoz(sdkInt: 36, appFunctionsDisponivel: true),
        CaminhoVoz.gemini,
      );
    });

    test('Android 16 sem AppFunctions disponível → botão interno', () {
      expect(
        escolherCaminhoVoz(sdkInt: 36, appFunctionsDisponivel: false),
        CaminhoVoz.botaoInterno,
      );
    });
  });
}
