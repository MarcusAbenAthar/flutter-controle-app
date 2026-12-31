import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/screens/tela_conta.dart'
    show textoColetaTelasPrivacidade;
import 'package:controle/services/feedback_central.dart';
import 'package:controle/services/leitura_corrida.dart';

/// Marcus 31/12 (motor novo): diagnóstico+log um só, sem
/// tela verbosa; coleta de telas obrigatória sempre ativa
/// local, nada sai sem toque; enviar feedback monta UM
/// pacote automático e 10 s depois os logs locais são
/// zerados. Falha de envio não zera.
void main() {
  group('Conta: sem botões removidos, sem toggle do depurador', () {
    final conta = File('lib/screens/tela_conta.dart').readAsStringSync();

    test('sem gerar/compartilhar/salvar/apagar log nem diagnóstico', () {
      for (final removido in [
        'Compartilhar log de diagnóstico',
        'Compartilhar log do depurador',
        'Salvar log em Downloads',
        'Apagar log agora',
        'Zerar contadores de diagnóstico',
        'Depurador de tela (temporário)',
        "id: 'leitura-diagnostico'",
        "id: 'leitura-depurador'",
        '_compartilharFeedback',
        '_salvarLogDownloads',
      ]) {
        expect(conta, isNot(contains(removido)), reason: removido);
      }
    });

    test('estado do monitoramento + botão enviar feedback ficam', () {
      expect(conta, contains('textoMonitoramentoMotorista'));
      expect(conta, contains("'Enviar feedback'"));
      expect(conta, contains('textoColetaFeedback()'));
    });

    test('nenhum caminho da tela desliga a coleta', () {
      expect(conta, contains('definirDiagnosticoDetalhado(true)'));
      expect(conta, isNot(contains('definirDiagnosticoDetalhado(false)')));
      expect(conta, isNot(contains('definirDiagnosticoDetalhado(v)')));
    });

    test('privacidade honesta: local, só no toque, telas junto', () {
      final t = textoColetaTelasPrivacidade();
      expect(t, contains('sempre ativa'));
      expect(t, contains('só neste aparelho'));
      expect(t, contains('Nada disso sai daqui sozinho'));
      expect(t, contains('Enviar feedback'));
      expect(t, contains('sem máscara'));
      expect(t, contains('Dez segundos'));
      expect(t, contains('zerados'));
      final curto = textoColetaFeedback();
      expect(curto, contains('só neste aparelho'));
      expect(curto, contains('Nada sai daqui sem você tocar'));
      expect(curto, contains('telas coletadas'));
      expect(curto, contains('Se o envio falhar, nada é zerado'));
    });
  });

  group('envio zera após 10 s; falha não zera (fake async)', () {
    test('sucesso: avisa na hora, zera só aos 10 s', () {
      fakeAsync((fake) {
        var zerou = 0;
        var avisou = 0;
        var terminou = false;
        enviarFeedbackEZerarLogs(
          enviar: () async {},
          zerarLogs: () async => zerou++,
          aoEnviar: () => avisou++,
        ).then((_) => terminou = true);
        fake.flushMicrotasks();
        expect(avisou, 1);
        expect(zerou, 0, reason: 'não zera antes dos 10 s');
        fake.elapse(const Duration(seconds: 9));
        expect(zerou, 0);
        fake.elapse(const Duration(seconds: 1));
        expect(zerou, 1);
        expect(terminou, isTrue);
        expect(esperaZerarLogsAposFeedback, const Duration(seconds: 10));
      });
    });

    test('falha de envio: nunca zera, nem depois de 10 s', () {
      fakeAsync((fake) {
        var zerou = 0;
        Object? erro;
        enviarFeedbackEZerarLogs(
          enviar: () async =>
              throw const FeedbackCentralException('sem rede'),
          zerarLogs: () async => zerou++,
        ).catchError((Object e) {
          erro = e;
        });
        fake.flushMicrotasks();
        expect(erro, isA<FeedbackCentralException>());
        fake.elapse(const Duration(minutes: 1));
        expect(zerou, 0);
      });
    });
  });

  group('pacote único com contadores por captureId', () {
    Corrida corrida(String captureId) => Corrida(
      data: '2026-12-31',
      hora: '10:00',
      valor: 20,
      origem: 'Uber',
      categoria: 'Comfort',
      id: 'auto-$captureId',
      automatica: true,
      status: 'fechada',
      bairroDestino: 'Cambuí',
      cidadeDestino: 'Campinas',
      captureId: captureId,
    );

    test('conta transições do log + corridas, sem nome/endereço', () {
      final pacote = montarPacoteFeedback(
        versaoApp: 'Versão 1.86.0 (92)',
        versaoCodigo: 92,
        estado: const EstadoLeitor(),
        corridasRecentes: [
          corrida('cap-uber-aaa'),
          corrida('cap-uber-aaa'),
          corrida(''),
          corrida('Nome Do Passageiro'),
        ],
        logMascarado:
            '[CICLO] ts=10:00:00 id=uber-1 etapa=capturado '
            'resultado=ok motivo=outro cap=cap-uber-aaa\n'
            '[CICLO] ts=10:01:00 id=uber-1 etapa=aceite '
            'resultado=ok motivo=aceite-casado cap=cap-uber-aaa\n'
            '[CICLO] ts=10:02:00 id=99-1 etapa=capturado '
            'resultado=ok motivo=outro cap=cap-99-bbb',
        agora: DateTime(2026, 12, 31, 12),
      );
      expect(pacote, contains('== Contadores por captureId =='));
      expect(
        pacote,
        contains(
          '- cap-uber-aaa: 2 transição(ões) no log, '
          '2 corrida(s) recente(s)',
        ),
      );
      expect(
        pacote,
        contains(
          '- cap-99-bbb: 1 transição(ões) no log, '
          '0 corrida(s) recente(s)',
        ),
      );
      expect(pacote, contains('Corridas recentes sem captureId: 1'));
      expect(pacote, contains('Ids fora do formato omitidos: 1'));
      // Id fora do formato fechado nunca é ecoado.
      expect(pacote, isNot(contains('Nome Do Passageiro')));
    });

    test('sem captureId disponível declara, não inventa', () {
      final texto = textoContadoresPorCaptureId(
        logMascarado: 'sem ciclos',
        corridasRecentes: const [],
      );
      expect(texto, contains('Nenhum captureId disponível'));
    });

    test('pacote completo leva as telas coletadas junto', () {
      final pacote = montarPacoteFeedbackCompleto(
        pacoteBase: 'DIAGNOSTICO',
        depuradorLigado: true,
        logDepurador: 'TELA COLETADA',
        imagemBase64: 'QUJD',
      );
      expect(pacote, contains('Telas coletadas neste aparelho'));
      expect(pacote, contains('TELA COLETADA'));
      expect(pacote, contains('QUJD'));
      expect(pacote, isNot(contains('Compartilhar')));
    });
  });
}
