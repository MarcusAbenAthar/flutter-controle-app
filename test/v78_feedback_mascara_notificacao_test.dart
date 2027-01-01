import 'dart:io';

import 'package:controle/services/feedback_central.dart';
import 'package:controle/services/orcamento.dart' show parseNum;
import 'package:controle/widgets/formatadores.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

String digitar(TextInputFormatter f, String digitos) {
  var valor = const TextEditingValue(text: '');
  for (final d in digitos.split('')) {
    valor = f.formatEditUpdate(
      valor,
      TextEditingValue(text: valor.text + d),
    );
  }
  return valor.text;
}

void main() {
  group('v78 máscara automática dinheiro/km', () {
    test('dinheiro monta centavos e milhar só com números', () {
      expect(digitar(formatadorDinheiro, '1'), '0,01');
      expect(digitar(formatadorDinheiro, '123456'), '1.234,56');
      expect(digitar(formatadorDinheiro, '93500'), '935,00');
      expect(parseNum('1.234,56'), 1234.56);
    });

    test('km monta uma casa só com números', () {
      expect(digitar(formatadorKm, '616'), '61,6');
      expect(digitar(formatadorKm, '5'), '0,5');
      expect(parseNum('61,6'), 61.6);
    });

    test('inteiro monta milhar e vazio continua vazio', () {
      expect(digitar(formatadorInteiro, '1200'), '1.200');
      expect(mascararDigitos('', 2), '');
      expect(mascararDigitos('abc', 1), '');
    });

    test('ponto e vírgula digitados são ignorados, dígito manda', () {
      expect(mascararDigitos('1.234,56', 2), '1.234,56');
      expect(mascararDigitos('61,6', 1), '61,6');
    });
  });

  group('v78 feedback central', () {
    test('linha carimbada sem foto/passageiro/endereço', () {
      final linha = montarLinhaFeedback(
        contaNome: 'Harley Aben-Athar',
        contaEmail: 'Harley@Exemplo.com',
        contaUid: 'uid-1',
        versaoApp: '1.72.0',
        versaoCodigo: 78,
        aparelhoModelo: 'Xiaomi Redmi 12',
        android: '15',
        relato: 'A corrida não anotou',
        pacote: 'diagnóstico mascarado',
      );
      expect(linha['conta_nome'], 'Harley Aben-Athar');
      expect(linha['conta_email'], 'harley@exemplo.com');
      expect(linha['versao_codigo'], 78);
      expect(linha.keys, isNot(contains('foto')));
      expect(linha.keys, isNot(contains('passageiro')));
      expect(linha.keys, isNot(contains('endereco')));
    });

    test('grupo agrupa relato repetido e separa versão', () {
      expect(
        grupoChaveFeedback('A corrida não anotou!', 78),
        grupoChaveFeedback('a  corrida   não anotou', 78),
      );
      expect(
        grupoChaveFeedback('não anotou', 78),
        isNot(grupoChaveFeedback('não anotou', 79)),
      );
      expect(grupoChaveFeedback('', 78), startsWith('v78-'));
    });
  });

  group('v78 notificação abre página inicial', () {
    test('toque não empurra Conta; volta pra primeira aba', () {
      final main = File('lib/main.dart').readAsStringSync();
      final trecho = main.substring(main.indexOf('abriuPeloLeitor()'));
      expect(trecho, contains('_irParaAba(0)'));
      expect(trecho.substring(0, 400), isNot(contains('TelaConta')));
    });

    test('todas as notificações têm contentIntent pra inicial', () {
      final leitor = File(
        'android/app/src/main/kotlin/br/com/marcusaben/controle/'
        'NotificacoesLeitor.java',
      ).readAsStringSync();
      // Sem sinal: corpo abre inicial; acessibilidade só no botão.
      expect(leitor, contains('.setContentIntent(toque(ctx, ID_SEM_SINAL))'));
      expect(leitor, isNot(contains('.setContentIntent(toqueReligar)')));
      final lembrete = File(
        'android/app/src/main/kotlin/br/com/marcusaben/controle/'
        'LembreteReceiver.java',
      ).readAsStringSync();
      expect(lembrete, contains('EXTRA_ABRIR_LEITOR'));
      final atualizacao = File(
        'android/app/src/main/kotlin/br/com/marcusaben/controle/'
        'AtualizacaoAutomatica.java',
      ).readAsStringSync();
      // Atualização pronta: corpo abre inicial, Instalar é botão.
      expect(atualizacao, contains('"Instalar", acaoInstalar'));
    });
  });
}
