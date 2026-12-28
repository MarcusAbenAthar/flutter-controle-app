import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:controle/services/changelog.dart';
import 'package:controle/services/leitura_corrida.dart';
import 'package:controle/widgets/changelog_dialog.dart';

/// v70 (Marcus 26/12 20:10-20:12): separacao do leitor
/// (retrato fechado, detector barato, duas filas), marca
/// d'agua de versao nos diagnosticos/feedback e changelog
/// uma unica vez apos atualizar.
void main() {
  const uber = 'com.ubercab.driver';
  const app99 = 'com.app99.driver';
  DateTime h(int hh, int mm, [int ss = 0]) =>
      DateTime(2026, 12, 26, hh, mm, ss);
  EventoLeitura ev(DateTime q, List<String> t, [String p = app99]) =>
      EventoLeitura(quando: q, pacote: p, textos: t);

  RetratoOferta retrato({
    double valor = 20,
    double kmIda = 1,
    double kmDestino = 9,
    int tempo = 18,
    String categoria = '99Pop',
    double nota = 4.9,
    int quandoMs = 1000000,
    bool lidoDaTela = false,
  }) => RetratoOferta(
    app: '99',
    quandoMs: quandoMs,
    categoria: categoria,
    valor: valor,
    kmIda: kmIda,
    kmDestino: kmDestino,
    tempoMin: tempo,
    notaPassageiro: nota,
    viagensPassageiro: 120,
    passageiroVerificado: true,
    lidoDaTela: lidoDaTela,
    tipoOferta: 'exclusiva',
    bairroDestino: 'Taquaral',
    cidadeDestino: 'Campinas',
    ufDestino: 'SP',
  );

  group('retrato fechado imutavel', () {
    test('campo posterior nao altera o retrato congelado', () {
      final candidatos = [20.0, 22.0];
      final r = RetratoOferta(
        app: '99',
        quandoMs: 1,
        valor: 20,
        valoresCandidatos: candidatos,
      );
      candidatos.add(99);
      expect(r.valoresCandidatos, [20.0, 22.0]);
      expect(() => r.valoresCandidatos.add(1), throwsUnsupportedError);
      expect(r.valor, 20);
      expect(r.proveniencia, 'arvore');
      expect(retrato(lidoDaTela: true).proveniencia, 'ocr');
    });

    test('mesma aparicao relida nao substitui nem conta de novo', () {
      final fila = FilaOfertas();
      expect(fila.registrar(retrato()), isTrue);
      // Relido 5s depois com tempo diferente: retrato original
      // fica congelado, contador nao anda.
      expect(
        fila.registrar(retrato(tempo: 99, quandoMs: 1005000)),
        isFalse,
      );
      expect(fila.retratosContados, 1);
      expect(fila.values.single.tempoMin, 18);
    });

    test('contador conta retratos, nao eventos', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(16, 19, 0), [
            'Valor lido da tela',
            'R\$7,60',
            'R\$1,72 por km',
            '2Min (1,4km)',
            '5Min (3,0km)',
          ]),
          ev(h(16, 19, 3), [
            'Valor lido da tela',
            'R\$7,60',
            'R\$1,72 por km',
            '2Min (1,4km)',
            '5Min (3,0km)',
          ]),
        ],
      );
      expect(r.retratosOferta, 1);
      expect(r.tocadas, isEmpty);
    });
  });

  group('casamento escolhe retrato inteiro', () {
    test('nota casa o retrato certo sem misturar campos', () {
      final fila = FilaOfertas();
      fila.registrar(
        retrato(valor: 20, kmDestino: 9, categoria: '99Pop', nota: 4.9),
      );
      fila.registrar(
        retrato(
          valor: 35,
          kmDestino: 20,
          categoria: '99Plus',
          nota: 4.7,
          quandoMs: 1002000,
        ),
      );
      final escolhido = fila.escolherCasamento(
        const LeituraTela(
          app: '99',
          fase: FaseCorrida.aceita,
          notaPassageiro: 4.7,
        ),
        1005000,
      );
      expect(escolhido!.valor, 35);
      expect(escolhido.kmDestino, 20);
      expect(escolhido.categoria, '99Plus');
    });

    test('aceite nasce com campos so do retrato, nao da tela seguinte',
        () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(10, 0), [
            'Exclusivo',
            'Comfort',
            'R\$ 30,00',
            'R\$2,00/km aprox.',
            '4 min (1.5 km)',
            '16 min (13.5 km)',
            'Aceitar',
          ], uber),
          // Tela do aceite traz categoria/bairro diferentes:
          // nao podem completar nem trocar o retrato.
          ev(h(10, 0, 20), [
            'Corrida aceita',
            'UberX',
            'Destino: Centro, Campinas - SP',
          ], uber),
        ],
      );
      final c = r.tocadas.single;
      expect(c.valor, 30);
      expect(c.categoria, 'Comfort');
      expect(c.bairroDestino, isNot('Centro'));
    });

    test('rua v67 continua: 99 16:19 nasce do card OCR', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(16, 19, 0), [
            'Valor lido da tela',
            'R\$7,60',
            'R\$1,72 por km',
            '2Min (1,4km)',
            '5Min (3,0km)',
          ]),
          ev(h(16, 19, 10), ['Corrida aceita']),
        ],
      );
      final c = r.tocadas.single;
      expect(c.valor, 7.60);
      expect(c.kmIda + c.kmDestino, closeTo(4.4, 0.001));
      expect(r.valoresDoCard, 1);
    });
  });

  group('detector barato isolado', () {
    const detector = DetectorOferta();
    test('sem farejo nao acorda leitura pesada', () {
      expect(detector.farejar(['Mapa', 'Rua qualquer']), Farejo.semFarejo);
      expect(detector.acordaLeituraPesada(['Mapa']), isFalse);
      // Valor solto (total do dia) nao acorda sozinho.
      expect(detector.farejar(['R\$ 336,44 hoje']), Farejo.semFarejo);
      // Aceitar dinheiro e preferencias, nao card.
      expect(
        detector.farejar(['Preferências', 'Aceitar dinheiro']),
        isNot(Farejo.ofertaProvavel),
      );
    });

    test('farejo de oferta e ciclo forte acordam', () {
      expect(
        detector.farejar(['R\$ 20,00', 'Aceitar']),
        Farejo.ofertaProvavel,
      );
      expect(
        detector.farejar(['Radar de viagens', 'Selecionar']),
        Farejo.ofertaProvavel,
      );
      expect(detector.farejar(['Corrida aceita']), Farejo.cicloForte);
      expect(
        detector.farejar(['Encontro com Passageiro']),
        Farejo.cicloForte,
      );
      expect(detector.farejar(['Você ganhou R\$ 12,00']),
          Farejo.cicloForte);
      // Layout novo: valor + min/km fareja pelo generico.
      expect(
        detector.farejar(['R\$ 18,50', '12 min (8 km)']),
        Farejo.ofertaProvavel,
      );
    });

    test('evento sem farejo nao vira registro nem retrato', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(9, 0), ['Mapa da cidade', 'Procurar endereco']),
        ],
      );
      expect(r.eventosSemFarejo, 1);
      expect(r.retratosOferta, 0);
      expect(r.tocadas, isEmpty);
    });
  });

  group('duas filas, dois relogios', () {
    test('oferta expirada nao toca ciclo aberto', () {
      final fila = FilaOfertas();
      fila.registrar(retrato(quandoMs: 0));
      expect(fila.expirar(31 * 60 * 1000), 1);
      expect(fila.isEmpty, isTrue);
      expect(fila.expirados, 1);
      // Agendada nao expira pelo relogio da oferta.
      fila.registrar(
        RetratoOferta(
          app: 'Uber',
          quandoMs: 0,
          valor: 148.36,
          agendada: true,
          horarioAgendadoMs: 999999999,
        ),
      );
      expect(fila.expirar(60 * 60 * 1000), 0);
      expect(fila.values.single.agendada, isTrue);
    });

    test('oferta vencida no fluxo nao fecha corrida aberta', () {
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [
          ev(h(8, 1), [
            'Valor lido da tela',
            'R\$9,00',
            'R\$1,50 por km',
            '3Min (1,0km)',
            '9Min (5,0km)',
          ]),
          // 40 min depois sem aceite: retrato venceu na fila
          // da oferta e nao virou registro do ciclo.
          ev(h(8, 41), ['A caminho do destino', '5 min (2 km)']),
        ],
      );
      expect(r.ofertasExpiradas, greaterThanOrEqualTo(1));
      expect(r.tocadas.where((c) => c.valor == 9), isEmpty);
      expect(r.cardsPendentes, isEmpty);
    });

    test('fila do ciclo drena em ordem', () {
      final fila = FilaCiclo();
      fila.enfileirar(ev(h(8, 0), ['Corrida aceita']));
      fila.enfileirar(ev(h(8, 5), ['Você ganhou R\$ 10,00']));
      expect(fila.drenarUm()!.quando, h(8, 0));
      expect(fila.drenarUm()!.quando, h(8, 5));
      expect(fila.drenarUm(), isNull);
      expect(fila.processados, 2);
    });
  });

  group('privacidade do retrato', () {
    test('nota/nome/endereco ausentes de JSON e log', () {
      final r = retrato();
      final json = jsonEncode(r.toJson());
      expect(json.contains('4.9'), isFalse);
      expect(json.contains('nota'), isFalse);
      expect(json.contains('Passageiro'), isFalse);
      expect(r.semNota().notaPassageiro, 0);
      final pacote = montarPacoteFeedback(
        versaoApp: '1.64.0',
        versaoCodigo: 70,
        estado: const EstadoLeitor(),
        corridasRecentes: const [],
        logMascarado: '(v70 • 1.64.0) card capturado R\$ 20,00',
        agora: h(20, 15),
      );
      expect(pacote.contains('★'), isFalse);
    });
  });

  group('marca d\'agua de versao', () {
    test('evento de versao anterior sai etiquetado com ela', () {
      // Buffer atravessa atualizacao: linhas da v68 e da v70
      // enviadas ja na v70 saem em secoes separadas.
      final agrupado = agruparDiagnosticoPorVersao(
        '(v68 • 1.62.0) 16:19 card 99 R\$ 7,60\n'
        '(v68 • 1.62.0) 16:20 aceite\n'
        '(v70 • 1.64.0) 20:15 card Uber R\$ 30,00\n'
        'linha antiga sem marca',
      );
      expect(agrupado, contains('--- Diagnóstico capturado em v68'));
      expect(agrupado, contains('--- Diagnóstico capturado em v70'));
      expect(
        agrupado,
        contains('sem marca de versão (anterior à v70)'),
      );
      // Ordem de origem preservada, sem misturar.
      expect(
        agrupado.indexOf('v68'),
        lessThan(agrupado.indexOf('v70')),
      );
    });

    test('pacote mistura duas versoes com marca em cada secao', () {
      final pacote = montarPacoteFeedback(
        versaoApp: '1.64.0',
        versaoCodigo: 70,
        estado: const EstadoLeitor(
          versaoEtiqueta: '(v70 • 1.64.0)',
          contadoresDeltaVersao:
              'total acumulado atravessa versoes; desde a '
              'troca para v70: eventos 12, ofertas 3.',
        ),
        corridasRecentes: const [],
        logMascarado:
            '(v69 • 1.63.0) evento antigo\n'
            '(v70 • 1.64.0) evento novo',
        agora: h(20, 15),
      );
      expect(pacote, contains('(v70 • 1.64.0)'));
      expect(pacote, contains('Marca d\'água de versão'));
      expect(pacote, contains('capturado em v69 • 1.63.0'));
      expect(pacote, contains('capturado em v70 • 1.64.0'));
      expect(pacote, contains('Contadores por versão'));
    });

    test('manifesto JSON carrega versao e versionCode', () {
      final manifesto = jsonDecode(
        montarManifestoFeedback(
          versaoApp: '1.64.0',
          versaoCodigo: 70,
          agora: h(20, 15),
          comImagem: true,
          imagemVersaoOrigem: '(v69 • 1.63.0)',
        ),
      ) as Map<String, dynamic>;
      expect(manifesto['versao'], '1.64.0');
      expect(manifesto['versionCode'], 70);
      expect(manifesto['imagemVersaoOrigem'], '(v69 • 1.63.0)');
    });
  });

  group('changelog uma unica vez', () {
    test('atualizacao simples mostra so a versao nova', () {
      final entradas = changelogParaMostrar(
        codigoAtual: 70,
        ultimoVisto: 69,
        instalacaoNova: false,
      );
      expect(entradas.map((e) => e.codigo), [70]);
      expect(entradas.single.rotulo, 'v70 • 1.64.0');
    });

    test('salto de versao acumula etiquetado em ordem', () {
      final entradas = changelogParaMostrar(
        codigoAtual: 70,
        ultimoVisto: 68,
        instalacaoNova: false,
      );
      expect(entradas.map((e) => e.codigo), [69, 70]);
    });

    test('ja visto nao mostra de novo; instalacao nova nao despeja',
        () {
      expect(
        changelogParaMostrar(
          codigoAtual: 70,
          ultimoVisto: 70,
          instalacaoNova: false,
        ),
        isEmpty,
      );
      expect(
        changelogParaMostrar(
          codigoAtual: 70,
          ultimoVisto: null,
          instalacaoNova: true,
        ),
        isEmpty,
      );
      expect(
        changelogParaMostrar(
          codigoAtual: 70,
          ultimoVisto: 0,
          instalacaoNova: false,
        ),
        isEmpty,
      );
    });

    test('consulta sob demanda da mais nova pra antiga', () {
      final consulta = changelogParaConsulta(70);
      expect(consulta.first.codigo, 70);
      expect(consulta.last.codigo, 56);
    });

    testWidgets('dialogo mostra versao, itens e fecha no Entendi',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () => mostrarChangelog(
                  context,
                  changelogParaMostrar(
                    codigoAtual: 70,
                    ultimoVisto: 68,
                    instalacaoNova: false,
                  ),
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      // Abertura nao bloqueia: home renderiza antes do toque.
      expect(find.text('abrir'), findsOneWidget);
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(find.text('O que mudou'), findsOneWidget);
      expect(find.textContaining('v69 • 1.63.0'), findsOneWidget);
      expect(find.textContaining('v70 • 1.64.0'), findsOneWidget);
      expect(find.textContaining('retrato fechado'), findsOneWidget);
      await tester.tap(find.text('Entendi'));
      await tester.pumpAndSettle();
      expect(find.text('O que mudou'), findsNothing);
    });
  });
}
