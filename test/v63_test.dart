import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle/screens/tela_conta.dart';
import 'package:controle/models/lancamento.dart';
import 'package:controle/services/atualizacao.dart';
import 'package:controle/services/leitura_corrida.dart';

/// v63: defeito 26/12 09h50 — instalada 1.55.0 (61),
/// "pronta pra instalar 1.56.0, baixada e conferida" com botão
/// instalar e, embaixo, "Não consegui baixar a atualização...
/// nada foi instalado". Duas fontes de estado sem
/// reconciliação: erro residual (manual/ultimoStatus) exibido
/// junto da pronta automática. Um estado por vez: sucesso
/// limpa o erro.
void main() {
  EstadoUnicoAtualizacao unico({
    EstadoBotaoAtualizacao manual = EstadoBotaoAtualizacao.inicial,
    EstadoAtualizacaoAutomatica automatica =
        const EstadoAtualizacaoAutomatica(),
  }) => estadoUnicoAtualizacao(
    manual: manual,
    versaoNovaManual: '1.56.0',
    percentualManual: -1,
    automatica: automatica,
    codigoInstalado: 61,
  );

  const pronta62 = EstadoAtualizacaoAutomatica(
    prontaCodigo: 62,
    prontaNome: '1.56.0',
    ultimoStatus: 'erro: HTTP 500',
  );

  group('erro residual some com sucesso (v63)', () {
    test('texto de falha some quando há pronta/baixando', () {
      expect(textoFalhaAtualizacao('erro: HTTP 500'), isNotNull);
      expect(
        textoFalhaAtualizacao(
          'erro: HTTP 500',
          temProntaOuBaixando: true,
        ),
        isNull,
      );
    });

    test('mensagem da tentativa some se estado final é pronta', () {
      final apos = unico(
        manual: EstadoBotaoAtualizacao.erro,
        automatica: pronta62,
      );
      expect(apos.estado, EstadoBotaoAtualizacao.pronta);
      expect(
        mensagemAposTentativaAtualizacao(
          status: 'erro: HTTP 500',
          estadoApos: apos,
        ),
        isNull,
      );
    });

    test('sem pronta, erro aparece — e sem-pronta não fala internet', () {
      final apos = unico(manual: EstadoBotaoAtualizacao.erro);
      expect(
        mensagemAposTentativaAtualizacao(
          status: 'erro: HTTP 500',
          estadoApos: apos,
        ),
        contains('Confira sua internet'),
      );
      final semPronta = mensagemAposTentativaAtualizacao(
        status: 'sem-pronta',
        estadoApos: apos,
      );
      expect(semPronta, contains('não está mais no aparelho'));
      expect(semPronta, isNot(contains('internet')));
    });
  });

  group('widget: sequência erro → sucesso → pronta (v63)', () {
    Future<void> montar(
      WidgetTester tester, {
      required EstadoUnicoAtualizacao estado,
      required String? textoFalha,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlocoAtualizacaoApp(
              versaoInstalada: 'Versão 1.55.0 (61)',
              unico: estado,
              automaticaLigada: true,
              corridaAberta: false,
              textoFalha: textoFalha,
              onBotao: () {},
              onAutomatica: (_) {},
            ),
          ),
        ),
      );
    }

    testWidgets('pronta 1.56.0 sem mensagem contraditória embaixo', (
      tester,
    ) async {
      // 1) erro: falha visível, sem botão instalar.
      await montar(
        tester,
        estado: unico(manual: EstadoBotaoAtualizacao.erro),
        textoFalha: textoFalhaAtualizacao('erro: HTTP 500'),
      );
      expect(find.textContaining('Não consegui'), findsWidgets);
      expect(find.text('Instalar versão 1.56.0'), findsNothing);

      // 2) sucesso: automática baixou e conferiu; mesmo com
      // ultimoStatus antigo de erro, a tela mostra só pronta.
      final estadoPronta = unico(
        manual: EstadoBotaoAtualizacao.erro,
        automatica: pronta62,
      );
      await montar(
        tester,
        estado: estadoPronta,
        textoFalha: textoFalhaAtualizacao(
          pronta62.ultimoStatus,
          temProntaOuBaixando:
              estadoPronta.estado == EstadoBotaoAtualizacao.pronta,
        ),
      );
      expect(find.text('Instalar versão 1.56.0'), findsOneWidget);
      expect(find.textContaining('baixada e conferida'), findsOneWidget);
      expect(find.textContaining('Não consegui baixar'), findsNothing);
      expect(find.textContaining('nada foi instalado'), findsNothing);
      expect(
        find.byWidgetPredicate((w) => w is FilledButton),
        findsOneWidget,
      );
    });
  });

  group('ganhos revisitado (v63, bug 09h54)', () {
    const uber = 'com.ubercab.driver';
    DateTime h(int hh, int mm) => DateTime(2026, 12, 26, hh, mm);
    final ganhos = [
      'Ganhos do dia',
      'R\$ 320,00',
      'Última viagem de Uber X',
      'R\$ 12,22',
      'Hoje às 8:04',
    ];

    test('revisitar ganhos 2x sem pendente: zero registro novo', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          EventoLeitura(quando: h(9, 54), pacote: uber, textos: ganhos),
          EventoLeitura(quando: h(9, 56), pacote: uber, textos: ganhos),
        ],
      );
      expect(r.tocadas, isEmpty);
      expect(
        r.avisos.where((a) => a.contains('ganhos revisitado')).length,
        2,
      );
    });

    test('valor final fecha pendente, revisita nao duplica', () {
      final pendente = Corrida(
        data: '2026-12-26',
        hora: '08:07',
        valor: 0,
        origem: 'Uber',
        id: 'auto-pendente',
        automatica: true,
        status: 'pendente-valor',
        inicioMs: h(8, 7).millisecondsSinceEpoch,
        fimMs: h(8, 23).millisecondsSinceEpoch,
        atualizadaMs: h(8, 23).millisecondsSinceEpoch,
      );
      final r1 = processarEventosLeituraDetalhado(
        existentes: [pendente],
        eventos: [
          EventoLeitura(quando: h(8, 24), pacote: uber, textos: ganhos),
        ],
      );
      expect(r1.tocadas.length, 1);
      expect(r1.tocadas.single.id, 'auto-pendente');
      expect(r1.tocadas.single.valor, 12.22);
      final r2 = processarEventosLeituraDetalhado(
        existentes: r1.tocadas,
        eventos: [
          EventoLeitura(quando: h(9, 54), pacote: uber, textos: ganhos),
          EventoLeitura(quando: h(9, 56), pacote: uber, textos: ganhos),
        ],
      );
      expect(r2.tocadas.where((c) => c.id != 'auto-pendente'), isEmpty);
    });
  });

  group('pacote de feedback (v63)', () {
    test('completo, mascarado, sem dado de passageiro', () {
      final pacote = montarPacoteFeedback(
        versaoApp: 'Versão 1.57.0 (63)',
        estado: const EstadoLeitor(contEventos: 10, contFaseAceita: 2),
        corridasRecentes: [
          Corrida(
            data: '2026-12-26',
            hora: '08:58',
            valor: 23.78,
            origem: '99',
            automatica: true,
            status: 'fechada',
            kmDestino: 11.7,
            tempoMin: 10,
            bairroDestino: 'Centro',
            cidadeDestino: 'Campinas',
          ),
        ],
        logMascarado: '09:54 [encerrada] ganhos revisitado',
        agora: DateTime(2026, 12, 26, 9, 57),
      );
      expect(pacote, contains('1.57.0 (63)'));
      expect(pacote, contains('Contadores e cobertura'));
      expect(pacote, contains('Corridas automáticas recentes'));
      expect(pacote, contains('R\$ 23,78'));
      expect(pacote, contains('Diagnóstico mascarado'));
      expect(pacote, contains('sem nome de passageiro'));
      expect(pacote, contains('última imagem coletada pelo OCR'));
    });
  });
}
