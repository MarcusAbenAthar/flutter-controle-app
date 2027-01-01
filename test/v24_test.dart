import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/atualizacao.dart';
import 'package:controle/services/leitura_corrida.dart';

/// v24: depurador vazio na rua (23/12) sem explicação. Agora
/// contadores/motivos visíveis, habilitado × conectado, e
/// nenhum descarte silencioso no caminho do depurador.
void main() {
  group('contadores e motivos (v24)', () {
    test('mapa nativo completo é interpretado', () {
      final descarte = DateTime(2026, 12, 23, 11, 37, 5);
      final e = estadoLeitorDeMapa({
        'servicoAtivo': true,
        'servicoConectado': true,
        'monitoramentoLigado': true,
        'depuradorLigado': true,
        'contEventos': 120,
        'contUber': 40,
        'cont99': 55,
        'contOutros': 25,
        'contDumps': 7,
        'descarteMotivo': 'janela-de-outro-app',
        'descarteMs': descarte.millisecondsSinceEpoch,
        'descartePacote': 'com.google.android.apps.maps',
        'ultimoErro': 'IOException: sem espaço',
        'ultimoErroMs': descarte.millisecondsSinceEpoch,
      });
      expect(e.contEventos, 120);
      expect(e.contUber, 40);
      expect(e.cont99, 55);
      expect(e.contOutros, 25);
      expect(e.contDumps, 7);
      expect(e.monitorando, isTrue);
      final texto = textoContadores(e, DateTime(2026, 12, 23, 12));
      expect(texto, contains('120 evento(s)'));
      expect(texto, contains('Uber 40'));
      expect(texto, contains('99 55'));
      expect(texto, contains('Dumps gravados: 7'));
      expect(texto, contains('janela ativa de outro app'));
      expect(texto, contains('com.google.android.apps.maps'));
      expect(texto, contains('hoje às 11:37:05'));
      expect(texto, contains('IOException'));
    });

    test('todos os motivos têm rótulo simples', () {
      for (final m in [
        'pacote-fora-da-lista',
        'janela-de-outro-app',
        'raiz-nula',
        'arvore-vazia',
        'depurador-desligado',
        'monitoramento-desligado',
        'tela-repetida',
        'erro-ao-gravar',
        'erro-interno',
        'sem-pacote',
      ]) {
        expect(rotuloDescarte(m), isNot(m), reason: m);
        expect(rotuloDescarte(m), isNotEmpty);
      }
      expect(rotuloDescarte('pacote-fora-da-lista'),
          contains('fora da lista'));
      expect(rotuloDescarte('erro-ao-gravar'), contains('gravar'));
    });

    test('sem descarte/erro, contadores não inventam', () {
      final texto =
          textoContadores(const EstadoLeitor(), DateTime(2026, 12, 23));
      expect(texto, contains('0 evento(s)'));
      expect(texto, contains('Dumps gravados: 0'));
      expect(texto, isNot(contains('Último descarte')));
      expect(texto, isNot(contains('Último erro')));
    });
  });

  group('habilitado x conectado (v24)', () {
    test('habilitado sem conexão não é monitorando e avisa', () {
      final e = estadoLeitorDeMapa({
        'servicoAtivo': true,
        'servicoConectado': false,
        'monitoramentoLigado': true,
      });
      expect(e.habilitadoSemConexao, isTrue);
      expect(e.monitorando, isFalse);
      final texto = textoSinalVida(e, DateTime(2026, 12, 23, 12));
      expect(texto, contains('sem sinal'));
      expect(texto, contains('religue o serviço uma vez'));
    });

    test('mapa antigo sem conectado assume habilitado', () {
      final e = estadoLeitorDeMapa(
          {'servicoAtivo': true, 'monitoramentoLigado': true});
      expect(e.servicoConectado, isTrue);
      expect(e.monitorando, isTrue);
    });

    test('conectado sem evento Uber/99 aponta os contadores', () {
      final e = estadoLeitorDeMapa({
        'servicoAtivo': true,
        'servicoConectado': true,
        'monitoramentoLigado': true,
      });
      expect(textoSinalVida(e, DateTime(2026, 12, 23)),
          contains('contadores abaixo'));
    });
  });

  group('atualização automática (v24)', () {
    const sha =
        'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2';
    Map<String, dynamic> doc({
      int codigo = 25,
      String nome = '1.19.0',
      String url = 'https://exemplo.com/controle-release-v25.apk',
      String hash = sha,
    }) =>
        {
          'versionCode': codigo,
          'versionName': nome,
          'url': url,
          'sha256': hash,
        };

    test('versão maior válida é oferecida', () {
      final a = analisarDocumentoAtualizacao(doc(), 24);
      expect(a, isNotNull);
      expect(a!.versionCode, 25);
      expect(a.versionName, '1.19.0');
    });

    test('versão igual ou menor não é oferecida', () {
      expect(analisarDocumentoAtualizacao(doc(codigo: 24), 24), isNull);
      expect(analisarDocumentoAtualizacao(doc(codigo: 23), 24), isNull);
    });

    test('documento ausente/vazio/inválido = silêncio', () {
      expect(analisarDocumentoAtualizacao(null, 24), isNull);
      expect(analisarDocumentoAtualizacao({}, 24), isNull);
      expect(analisarDocumentoAtualizacao({'versionCode': 25}, 24),
          isNull);
      expect(analisarDocumentoAtualizacao(doc(nome: '  '), 24), isNull);
      expect(analisarDocumentoAtualizacao(doc(hash: 'xyz'), 24), isNull);
    });

    test('URL não-HTTPS é recusada', () {
      expect(
          analisarDocumentoAtualizacao(
              doc(url: 'http://exemplo.com/app.apk'), 24),
          isNull);
      expect(analisarDocumentoAtualizacao(doc(url: 'app.apk'), 24),
          isNull);
    });

    test('hash divergente bloqueia, igual libera', () {
      expect(hashConfere(sha, sha), isTrue);
      expect(hashConfere(sha, sha.toUpperCase()), isTrue);
      expect(hashConfere(sha, 'b${sha.substring(1)}'), isFalse);
      expect(hashConfere('curto', 'curto'), isFalse);
    });
  });
}
