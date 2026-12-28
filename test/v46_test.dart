import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/atualizacao.dart';

/// v46: notificação "Baixando atualização vX…" com progresso e
/// "Atualização pronta" ao terminar. Baixando aparece mesmo com
/// corrida aberta (silenciosa, prioridade baixa); pronta espera
/// a corrida fechar; falha é silêncio + status na Conta; chave
/// desligada silencia as duas; baixando presa expira.
void main() {
  group('início mostra baixando (v46)', () {
    test('chave ligada + versão nova notifica baixando', () {
      expect(
        deveNotificarBaixando(
          chaveLigada: true,
          codigoNovo: 46,
          codigoInstalado: 45,
        ),
        isTrue,
      );
    });

    test('versão igual/menor não notifica', () {
      expect(
        deveNotificarBaixando(
          chaveLigada: true,
          codigoNovo: 45,
          codigoInstalado: 45,
        ),
        isFalse,
      );
    });

    test('chave desligada silencia baixando e pronta', () {
      expect(
        deveNotificarBaixando(
          chaveLigada: false,
          codigoNovo: 46,
          codigoInstalado: 45,
        ),
        isFalse,
      );
      expect(
        acaoAoTerminarDownload(
          chaveLigada: false,
          sucesso: true,
          corridaAberta: false,
        ),
        'nada',
      );
    });
  });

  group('progresso atualiza com moderação (v46)', () {
    test('percentual calculado e limitado', () {
      expect(percentualDownload(0, 100), 0);
      expect(percentualDownload(50, 100), 50);
      expect(percentualDownload(150, 100), 100);
      expect(percentualDownload(10, 0), isNull);
      expect(percentualDownload(10, -1), isNull);
    });

    test('atualiza a cada 2 pontos, não a cada byte', () {
      expect(
        deveAtualizarProgresso(
          ultimoPercentual: 10,
          novoPercentual: 11,
          desdeUltima: const Duration(milliseconds: 200),
        ),
        isFalse,
      );
      expect(
        deveAtualizarProgresso(
          ultimoPercentual: 10,
          novoPercentual: 12,
          desdeUltima: const Duration(milliseconds: 200),
        ),
        isTrue,
      );
    });

    test('3 s com mudança atualiza mesmo com 1 ponto', () {
      expect(
        deveAtualizarProgresso(
          ultimoPercentual: 10,
          novoPercentual: 11,
          desdeUltima: const Duration(seconds: 3),
        ),
        isTrue,
      );
      expect(
        deveAtualizarProgresso(
          ultimoPercentual: 10,
          novoPercentual: 10,
          desdeUltima: const Duration(seconds: 10),
        ),
        isFalse,
      );
    });

    test('primeiro aviso e indeterminado sempre mostram', () {
      expect(
        deveAtualizarProgresso(
          ultimoPercentual: null,
          novoPercentual: 0,
          desdeUltima: Duration.zero,
        ),
        isTrue,
      );
      expect(
        deveAtualizarProgresso(
          ultimoPercentual: null,
          novoPercentual: null,
          desdeUltima: Duration.zero,
        ),
        isFalse,
      );
    });
  });

  group('pronta substitui, corrida segura só a pronta (v46)', () {
    test('sucesso sem corrida notifica pronta', () {
      expect(
        acaoAoTerminarDownload(
          chaveLigada: true,
          sucesso: true,
          corridaAberta: false,
        ),
        'notificar-pronta',
      );
    });

    test('sucesso com corrida aberta aguarda fechar', () {
      expect(
        acaoAoTerminarDownload(
          chaveLigada: true,
          sucesso: true,
          corridaAberta: true,
        ),
        'aguardar-corrida',
      );
      // A de baixando pôde aparecer durante a corrida; quem
      // espera é só a pronta (regra da v41 intacta).
      expect(
        deveNotificarPronta(
          chaveLigada: true,
          prontaCodigo: 46,
          codigoInstalado: 45,
          corridaAberta: true,
        ),
        isFalse,
      );
    });
  });

  group('falha limpa e fica na Conta (v46)', () {
    test('falha é silêncio + status, sem notificação', () {
      expect(
        acaoAoTerminarDownload(
          chaveLigada: true,
          sucesso: false,
          corridaAberta: false,
        ),
        'silencio-conta',
      );
      expect(
        acaoAoTerminarDownload(
          chaveLigada: true,
          sucesso: false,
          corridaAberta: true,
        ),
        'silencio-conta',
      );
    });

    test('texto da Conta explica a falha sem assustar', () {
      expect(textoFalhaAtualizacao('hash-divergente'),
          contains('não conferiu'));
      expect(textoFalhaAtualizacao('pacote-divergente'),
          contains('não conferiu'));
      expect(textoFalhaAtualizacao('erro: HTTP 500'),
          contains('Tento de novo sozinho'));
      expect(textoFalhaAtualizacao('pronta'), isNull);
      expect(textoFalhaAtualizacao('sem-atualizacao'), isNull);
      expect(textoFalhaAtualizacao(''), isNull);
    });

    test('baixando presa expira, viva não', () {
      final agora = DateTime(2026, 12, 25, 7, 30)
          .millisecondsSinceEpoch;
      expect(
        baixandoPresa(
          inicioMs: agora - 31 * 60 * 1000,
          agoraMs: agora,
          baixandoAgora: false,
        ),
        isTrue,
      );
      expect(
        baixandoPresa(
          inicioMs: agora - 31 * 60 * 1000,
          agoraMs: agora,
          baixandoAgora: true,
        ),
        isFalse,
      );
      expect(
        baixandoPresa(
          inicioMs: agora - 5 * 60 * 1000,
          agoraMs: agora,
          baixandoAgora: false,
        ),
        isFalse,
      );
      expect(
        baixandoPresa(
            inicioMs: 0, agoraMs: agora, baixandoAgora: false),
        isFalse,
      );
    });
  });

  group('estado baixando vindo do nativo (v46)', () {
    test('mapa com download em andamento é interpretado', () {
      final e = estadoAutomaticaDeMapa({
        'ligada': true,
        'baixandoCodigo': 46,
        'baixandoNome': '1.40.0',
        'baixandoPercentual': 37,
      });
      expect(e.baixando, isTrue);
      expect(e.baixandoNome, '1.40.0');
      expect(e.baixandoPercentual, 37);
    });

    test('sem download, estado limpo', () {
      final e = estadoAutomaticaDeMapa({});
      expect(e.baixando, isFalse);
      expect(e.baixandoPercentual, -1);
    });
  });
}
