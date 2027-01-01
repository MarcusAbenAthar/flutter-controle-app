import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle/screens/tela_conta.dart';
import 'package:controle/services/atualizacao.dart';
import 'package:controle/widgets/adaptacoes.dart';
import 'package:controle/widgets/temas.dart';

/// v57: Conta em seções expansíveis (pedido do Marcus 25/12:
/// "Precisa criar sessões expansíveis pra melhorar. É muita
/// coisa."). Fechadas por padrão, resumo de estado com símbolo
/// no cabeçalho, monitoramento acessível sem abrir a seção.
void main() {
  group('resumos de cabeçalho (v57)', () {
    test('atualização pronta/disponível/baixando/atualizado', () {
      expect(
        resumoAtualizacaoCabecalho(
          const EstadoUnicoAtualizacao(
            EstadoBotaoAtualizacao.pronta,
            versaoNova: '1.51.0',
          ),
          automaticaLigada: true,
        ),
        contains('▲'),
      );
      expect(
        resumoAtualizacaoCabecalho(
          const EstadoUnicoAtualizacao(
            EstadoBotaoAtualizacao.pronta,
            versaoNova: '1.51.0',
          ),
          automaticaLigada: true,
        ),
        contains('pronta pra instalar'),
      );
      expect(
        resumoAtualizacaoCabecalho(
          const EstadoUnicoAtualizacao(
            EstadoBotaoAtualizacao.baixando,
            versaoNova: '1.51.0',
            percentual: 42,
          ),
          automaticaLigada: true,
        ),
        contains('42%'),
      );
      expect(
        resumoAtualizacaoCabecalho(
          const EstadoUnicoAtualizacao(EstadoBotaoAtualizacao.atualizado),
          automaticaLigada: true,
          versaoInstalada: 'Versão 1.50.0 (56)',
        ),
        '● Versão 1.50.0 (56) • atualizado',
      );
      expect(
        resumoAtualizacaoCabecalho(
          const EstadoUnicoAtualizacao(EstadoBotaoAtualizacao.inicial),
          automaticaLigada: false,
        ),
        contains('○'),
      );
    });

    test('leitura: desligado e aguardando valor visíveis fechado', () {
      expect(
        resumoLeituraCabecalho(
          monitoramentoLigado: false,
          leituraAtiva: true,
          aguardandoValor: 2,
        ),
        '○ Monitoramento DESLIGADO • ⚠ 2 aguardando valor',
      );
      expect(
        resumoLeituraCabecalho(
          monitoramentoLigado: true,
          leituraAtiva: true,
          aguardandoValor: 0,
        ),
        '● Monitoramento ligado',
      );
      expect(
        resumoLeituraCabecalho(
          monitoramentoLigado: true,
          leituraAtiva: false,
          aguardandoValor: 1,
        ),
        contains('⚠'),
      );
    });

    test('aparência e adaptações com símbolo além de cor', () {
      expect(
        resumoAparenciaCabecalho(ThemeMode.system, PaletaTema.padrao),
        '◐ Automático • paleta Padrão',
      );
      expect(resumoAdaptacoesCabecalho(const Adaptacoes()), contains('○'));
      expect(
        resumoAdaptacoesCabecalho(
          const Adaptacoes(botoesGrandes: true, fonteMaior: true),
        ),
        '● 2 ligadas',
      );
    });
  });

  group('seção expansível (v57)', () {
    Future<void> montar(
      WidgetTester tester, {
      bool aberta = false,
      Widget? trailing,
      Adaptacoes adaptacoes = const Adaptacoes(),
      String resumo = '○ Monitoramento DESLIGADO • ⚠ 2 aguardando valor',
      String titulo = 'Leitura automática de corrida',
      required VoidCallback onAlternar,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AdaptacoesScope(
            adaptacoes: adaptacoes,
            notifier: ValueNotifier(adaptacoes),
            child: Scaffold(
              body: Align(
                alignment: Alignment.topCenter,
                child: SecaoExpansivelConta(
                  titulo: titulo,
                  resumo: resumo,
                  icone: Icons.directions_car_outlined,
                  aberta: aberta,
                  alerta: true,
                  trailing: trailing,
                  onAlternar: onAlternar,
                  children: const [Text('conteúdo interno da seção')],
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('fechada por padrão: cabeçalho-resumo, sem conteúdo', (
      tester,
    ) async {
      await montar(tester, onAlternar: () {});
      expect(find.text('Leitura automática de corrida'), findsOneWidget);
      expect(find.textContaining('DESLIGADO'), findsOneWidget);
      expect(find.textContaining('aguardando valor'), findsOneWidget);
      expect(find.text('conteúdo interno da seção'), findsNothing);
    });

    testWidgets('toque no cabeçalho alterna abrir/fechar', (tester) async {
      var aberta = false;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: SecaoExpansivelConta(
                titulo: 'Backup',
                resumo: 'Exportar / importar arquivo de backup',
                icone: Icons.backup_outlined,
                aberta: aberta,
                onAlternar: () => setState(() => aberta = !aberta),
                children: const [Text('Exportar backup')],
              ),
            ),
          ),
        ),
      );
      expect(find.text('Exportar backup'), findsNothing);
      await tester.tap(find.text('Backup'));
      await tester.pumpAndSettle();
      expect(find.text('Exportar backup'), findsOneWidget);
      await tester.tap(find.text('Backup'));
      await tester.pumpAndSettle();
      expect(find.text('Exportar backup'), findsNothing);
    });

    testWidgets('monitoramento no cabeçalho: acessível sem abrir', (
      tester,
    ) async {
      var alternou = 0;
      bool? valorSwitch;
      await montar(
        tester,
        onAlternar: () => alternou++,
        trailing: Switch(value: false, onChanged: (v) => valorSwitch = v),
      );
      expect(find.byType(Switch), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await tester.pump();
      expect(valorSwitch, isTrue);
      // Tocar no interruptor não abre/fecha a seção.
      expect(alternou, 0);
      expect(find.text('conteúdo interno da seção'), findsNothing);
    });

    testWidgets('botões grandes: cabeçalho mais alto', (tester) async {
      await montar(
        tester,
        onAlternar: () {},
        resumo: '● Ligado',
        titulo: 'Leitura',
      );
      final alturaNormal = tester
          .getSize(find.byType(SecaoExpansivelConta))
          .height;
      await montar(
        tester,
        onAlternar: () {},
        adaptacoes: const Adaptacoes(botoesGrandes: true),
        resumo: '● Ligado',
        titulo: 'Leitura',
      );
      final alturaGrande = tester
          .getSize(find.byType(SecaoExpansivelConta))
          .height;
      expect(alturaGrande, greaterThan(alturaNormal));
    });
  });
}
