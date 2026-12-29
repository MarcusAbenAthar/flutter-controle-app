import 'dart:io';

import 'package:controle/services/changelog.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:flutter_test/flutter_test.dart';

/// v83 (Marcus 28/12 17:58): detecção + guia, sem botão
/// grande permanente. Desligado = avisado e levado pela mão;
/// ligado e conectado = não vê nada; ligado ≠ conectado.
void main() {
  final agora = DateTime(2026, 12, 28, 18);

  group('v83 detecção da leitura desligada', () {
    test('acessibilidade desativada: guia com um toque', () {
      final g = leituraHomeDe(
        const EstadoLeitor(servicoAtivo: false, monitoramentoLigado: true),
        agora,
      );
      expect(g.situacao, SituacaoLeituraHome.desligadoAndroid);
      expect(g.deveGuiar, isTrue);
      expect(g.rotuloBotao, 'Ligar agora');
      // Linguagem de motorista: o que é e pra que serve.
      expect(g.titulo, contains('desligada'));
      expect(g.proximoPasso, contains('anota suas corridas'));
      // Passo a passo curto com o nome exato da lista Android.
      expect(g.passos.length, lessThanOrEqualTo(5)); // +passo config. restrita G53
      expect(g.passos.join(' '), contains(nomeServicoAcessibilidade));
      expect(g.passos.join(' '), contains('Permitir'));
    });

    test('ligado sem sinal: guia de religar, não presume conectado', () {
      final g = leituraHomeDe(
        const EstadoLeitor(
          servicoAtivo: true,
          servicoConectado: false,
          servicoVinculado: false,
          monitoramentoLigado: true,
        ),
        agora,
      );
      expect(g.situacao, SituacaoLeituraHome.ligadoSemSinal);
      expect(g.deveGuiar, isTrue);
      expect(g.rotuloBotao, 'Religar agora');
      expect(g.titulo, contains('sem sinal'));
      expect(g.passos.join(' '), contains('Desligue'));
      expect(g.passos.join(' '), contains(nomeServicoAcessibilidade));
    });

    test('ligado e conectado: nenhum popup, nenhum botão', () {
      final g = leituraHomeDe(
        const EstadoLeitor(
          servicoAtivo: true,
          servicoConectado: true,
          servicoVinculado: true,
          monitoramentoLigado: true,
        ),
        agora,
      );
      expect(g.situacao, SituacaoLeituraHome.ligadoConectado);
      expect(g.deveGuiar, isFalse);
      expect(g.rotuloBotao, isNull);
      expect(g.passos, isEmpty);
    });

    test('monitoramento desligado por escolha: sem popup', () {
      // Quem desligou de propósito não é preso por aviso;
      // o indicador da tela principal continua mostrando.
      final g = leituraHomeDe(
        const EstadoLeitor(servicoAtivo: false, monitoramentoLigado: false),
        agora,
      );
      expect(g.situacao, SituacaoLeituraHome.monitoramentoDesligado);
      expect(g.deveGuiar, isFalse);
      expect(g.rotuloBotao, isNull);
    });

    test('nome do serviço igual ao da lista do Android', () {
      final strings = File(
        'android/app/src/main/res/values/strings.xml',
      ).readAsStringSync();
      expect(strings, contains('>$nomeServicoAcessibilidade<'));
    });
  });

  group('v83 popup sem prender', () {
    final main = File('lib/main.dart').readAsStringSync();

    test('uma vez por abertura, dispensável, sem reabrir', () {
      expect(main, contains('_guiaLeituraMostrado'));
      expect(main, contains("Text('Agora não')"));
      expect(main, contains('guia.deveGuiar'));
    });

    test('um toque abre a acessibilidade pelo canal existente', () {
      expect(main, contains('abrirConfiguracoesAcessibilidade'));
    });

    test('sem botão grande permanente na tela principal', () {
      final home = File('lib/screens/tela_lancamentos.dart').readAsStringSync();
      expect(home, isNot(contains('Ligar a leitura automática')));
      // Botão do indicador só no estado que pede ação.
      expect(home, contains("estado.servicoAtivo ? 'Religar' : 'Ligar'"));
    });

    test('deep link nativo com fallbacks, dono único', () {
      final canal = File(
        'android/app/src/main/kotlin/br/com/marcusaben/controle/'
        'LeituraCorridaChannel.java',
      ).readAsStringSync();
      expect(canal, contains('ACCESSIBILITY_DETAILS_SETTINGS'));
      expect(canal, contains('fragment_args_key'));
      expect(canal, contains('ACTION_ACCESSIBILITY_SETTINGS'));
      final notif = File(
        'android/app/src/main/kotlin/br/com/marcusaben/controle/'
        'NotificacoesLeitor.java',
      ).readAsStringSync();
      expect(notif, contains('intentAcessibilidade'));
    });
  });

  test('v83 changelog presente', () {
    final e = historicoChangelog.where((e) => e.codigo == 83);
    expect(e, hasLength(1));
    expect(e.single.nome, '1.77.0');
  });
}
