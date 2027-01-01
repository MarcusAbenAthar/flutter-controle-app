import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/atualizacao.dart';

/// v48: botão manual "Verificar atualização" visível na Conta,
/// com estado — atualizado, disponível, baixando, pronta e
/// erro separados. Manual ignora throttle e chave automática.
void main() {
  const sha =
      'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  Map<String, dynamic> doc(int codigo) => {
        'versionCode': codigo,
        'versionName': '1.42.0',
        'url': 'https://exemplo.com/controle-release-v48.apk',
        'sha256': sha,
      };

  group('classificação da verificação manual (v48)', () {
    test('código maior válido = disponível com a atualização', () {
      final r = classificarVerificacaoManual(
          doc: doc(48), erroRede: false, codigoAtual: 47);
      expect(r.estado, EstadoBotaoAtualizacao.disponivel);
      expect(r.atualizacao?.versionCode, 48);
      expect(r.atualizacao?.versionName, '1.42.0');
    });

    test('mesmo código ou menor = atualizado', () {
      for (final codigo in [47, 46]) {
        final r = classificarVerificacaoManual(
            doc: doc(codigo), erroRede: false, codigoAtual: 47);
        expect(r.estado, EstadoBotaoAtualizacao.atualizado);
        expect(r.atualizacao, isNull);
      }
    });

    test('erro de rede nunca vira atualizado', () {
      final r = classificarVerificacaoManual(
          doc: doc(48), erroRede: true, codigoAtual: 47);
      expect(r.estado, EstadoBotaoAtualizacao.erro);
    });

    test('documento ausente ou inválido = erro', () {
      expect(
          classificarVerificacaoManual(
                  doc: null, erroRede: false, codigoAtual: 47)
              .estado,
          EstadoBotaoAtualizacao.erro);
      final invalido = doc(48)..['url'] = 'http://sem-https.apk';
      expect(
          classificarVerificacaoManual(
                  doc: invalido, erroRede: false, codigoAtual: 47)
              .estado,
          EstadoBotaoAtualizacao.erro);
    });

    test('manual não depende da chave automática', () {
      // A classificação nem recebe a chave: com a automática
      // desligada, o toque continua achando a versão nova.
      final r = classificarVerificacaoManual(
          doc: doc(48), erroRede: false, codigoAtual: 47);
      expect(r.estado, EstadoBotaoAtualizacao.disponivel);
      expect(
          deveBaixarAutomatico(
              chaveLigada: false, atualizacao: r.atualizacao),
          isFalse);
    });
  });

  group('textos do botão por estado (v48)', () {
    test('cada estado tem rótulo e texto próprios', () {
      expect(
          rotuloBotaoAtualizacaoManual(EstadoBotaoAtualizacao.inicial),
          'Verificar atualização');
      expect(
          rotuloBotaoAtualizacaoManual(
              EstadoBotaoAtualizacao.atualizado),
          'Verificar atualização');
      expect(
          rotuloBotaoAtualizacaoManual(
              EstadoBotaoAtualizacao.verificando),
          'Verificando…');
      expect(
          rotuloBotaoAtualizacaoManual(
              EstadoBotaoAtualizacao.disponivel,
              versaoNova: '1.42.0'),
          'Baixar versão 1.42.0');
      expect(
          rotuloBotaoAtualizacaoManual(EstadoBotaoAtualizacao.baixando,
              percentual: 37),
          'Baixando… 37%');
      expect(
          rotuloBotaoAtualizacaoManual(EstadoBotaoAtualizacao.pronta,
              versaoNova: '1.42.0'),
          'Instalar versão 1.42.0');
      expect(rotuloBotaoAtualizacaoManual(EstadoBotaoAtualizacao.erro),
          'Tentar de novo');
    });

    test('atualizado, disponível e erro dizem coisas diferentes',
        () {
      final atualizado = textoEstadoAtualizacaoManual(
          EstadoBotaoAtualizacao.atualizado);
      final disponivel = textoEstadoAtualizacaoManual(
          EstadoBotaoAtualizacao.disponivel,
          versaoNova: '1.42.0');
      final erro =
          textoEstadoAtualizacaoManual(EstadoBotaoAtualizacao.erro);
      expect(atualizado, contains('atualizado'));
      expect(disponivel, contains('1.42.0'));
      expect(erro, contains('internet'));
      expect(erro, isNot(contains('atualizado')));
    });

    test('corrida aberta avisa e espera', () {
      final t = textoEstadoAtualizacaoManual(
          EstadoBotaoAtualizacao.disponivel,
          versaoNova: '1.42.0',
          corridaAberta: true);
      expect(t, contains('corrida'));
      expect(t, contains('fechar'));
    });

    test('baixando mostra percentual', () {
      expect(
          textoEstadoAtualizacaoManual(EstadoBotaoAtualizacao.baixando,
              versaoNova: '1.42.0', percentual: 62),
          contains('62%'));
    });

    test('erro de download sem código técnico', () {
      for (final status in [
        'hash-divergente',
        'sem-permissao',
        'erro: SocketException: Failed host lookup',
        'erro: HTTP 500',
      ]) {
        final m = mensagemDownloadManual(status);
        expect(m, isNot(contains('SocketException')));
        expect(m, isNot(contains('HTTP')));
        expect(m, isNot(contains('SHA-256')));
      }
    });
  });
}
