import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/atualizacao.dart';

/// v41: atualização automática de verdade fora da Play Store —
/// verifica/baixa/confere sozinho, notifica pronta só sem
/// corrida aberta, chave desligada não baixa, hash divergente
/// descarta, e pós-instalação guia religar a acessibilidade.
void main() {
  const sha =
      'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2';
  Map<String, dynamic> doc({int codigo = 42}) => {
        'versionCode': codigo,
        'versionName': '1.36.0',
        'url': 'https://exemplo.com/controle-release-v42.apk',
        'sha256': sha,
      };

  group('detecção de versão nova (v41)', () {
    test('versão maior válida é detectada para baixar sozinho', () {
      final a = analisarDocumentoAtualizacao(doc(), 41);
      expect(a, isNotNull);
      expect(a!.versionCode, 42);
      expect(
        deveBaixarAutomatico(chaveLigada: true, atualizacao: a),
        isTrue,
      );
    });

    test('versão igual/menor ou documento inválido não baixa', () {
      expect(analisarDocumentoAtualizacao(doc(codigo: 41), 41), isNull);
      expect(analisarDocumentoAtualizacao(doc(codigo: 40), 41), isNull);
      expect(analisarDocumentoAtualizacao(null, 41), isNull);
      expect(
        deveBaixarAutomatico(chaveLigada: true, atualizacao: null),
        isFalse,
      );
    });
  });

  group('chave liga/desliga (v41)', () {
    test('chave desligada não baixa nem notifica', () {
      final a = analisarDocumentoAtualizacao(doc(), 41);
      expect(
        deveBaixarAutomatico(chaveLigada: false, atualizacao: a),
        isFalse,
      );
      expect(
        deveNotificarPronta(
          chaveLigada: false,
          prontaCodigo: 42,
          codigoInstalado: 41,
          corridaAberta: false,
        ),
        isFalse,
      );
    });

    test('estado nativo sem chave assume ligada (padrão)', () {
      expect(estadoAutomaticaDeMapa(null).ligada, isTrue);
      expect(estadoAutomaticaDeMapa({}).ligada, isTrue);
      expect(
        estadoAutomaticaDeMapa({'ligada': false}).ligada,
        isFalse,
      );
    });
  });

  group('notificação pronta só sem corrida (v41)', () {
    test('sem corrida aberta notifica', () {
      expect(
        deveNotificarPronta(
          chaveLigada: true,
          prontaCodigo: 42,
          codigoInstalado: 41,
          corridaAberta: false,
        ),
        isTrue,
      );
    });

    test('corrida aberta segura a notificação', () {
      expect(
        deveNotificarPronta(
          chaveLigada: true,
          prontaCodigo: 42,
          codigoInstalado: 41,
          corridaAberta: true,
        ),
        isFalse,
      );
    });

    test('pronta obsoleta (já instalada) não notifica', () {
      expect(
        deveNotificarPronta(
          chaveLigada: true,
          prontaCodigo: 41,
          codigoInstalado: 41,
          corridaAberta: false,
        ),
        isFalse,
      );
    });
  });

  group('hash divergente descarta (v41)', () {
    test('hash igual confere, diferente bloqueia', () {
      expect(hashConfere(sha, sha), isTrue);
      expect(hashConfere(sha, 'b${sha.substring(1)}'), isFalse);
      expect(hashConfere(sha, ''), isFalse);
    });

    test('documento com hash malformado nem é detectado', () {
      final d = doc()..['sha256'] = 'xyz';
      expect(analisarDocumentoAtualizacao(d, 41), isNull);
    });
  });

  group('estado da automática (v41)', () {
    test('mapa nativo completo é interpretado', () {
      final quando = DateTime(2026, 12, 24, 15, 30);
      final e = estadoAutomaticaDeMapa({
        'ligada': true,
        'prontaCodigo': 42,
        'prontaNome': '1.36.0',
        'ultimaVerificacaoMs': quando.millisecondsSinceEpoch,
        'ultimoStatus': 'pronta',
        'corridaAberta': true,
        'podeInstalar': false,
      });
      expect(e.prontaPara(41), isTrue);
      expect(e.prontaPara(42), isFalse);
      expect(e.prontaNome, '1.36.0');
      expect(e.ultimaVerificacao, quando);
      expect(e.corridaAberta, isTrue);
      expect(e.podeInstalar, isFalse);
    });
  });

  group('guia pós-instalação (v41)', () {
    test('versão nova + acessibilidade desligada guia religar', () {
      expect(
        deveGuiarReligarAcessibilidade(
          codigoInstalado: 41,
          ultimaVersaoVista: 40,
          servicoAtivo: false,
          servicoSemSinal: false,
          monitoramentoLigado: true,
        ),
        isTrue,
      );
      expect(
        deveGuiarReligarAcessibilidade(
          codigoInstalado: 41,
          ultimaVersaoVista: 40,
          servicoAtivo: true,
          servicoSemSinal: true,
          monitoramentoLigado: true,
        ),
        isTrue,
      );
    });

    test('serviço saudável não guia', () {
      expect(
        deveGuiarReligarAcessibilidade(
          codigoInstalado: 41,
          ultimaVersaoVista: 40,
          servicoAtivo: true,
          servicoSemSinal: false,
          monitoramentoLigado: true,
        ),
        isFalse,
      );
    });

    test('mesma versão ou primeira instalação não guia', () {
      expect(
        deveGuiarReligarAcessibilidade(
          codigoInstalado: 41,
          ultimaVersaoVista: 41,
          servicoAtivo: false,
          servicoSemSinal: false,
          monitoramentoLigado: true,
        ),
        isFalse,
      );
      expect(
        deveGuiarReligarAcessibilidade(
          codigoInstalado: 41,
          ultimaVersaoVista: 0,
          servicoAtivo: false,
          servicoSemSinal: false,
          monitoramentoLigado: true,
        ),
        isFalse,
      );
    });

    test('monitoramento desligado por escolha não é cobrado', () {
      expect(
        deveGuiarReligarAcessibilidade(
          codigoInstalado: 41,
          ultimaVersaoVista: 40,
          servicoAtivo: false,
          servicoSemSinal: false,
          monitoramentoLigado: false,
        ),
        isFalse,
      );
    });
  });
}
