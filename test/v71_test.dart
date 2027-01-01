import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/changelog.dart';
import 'package:controle/services/diagnostico_detalhado.dart';
import 'package:controle/services/leitura_corrida.dart';

/// v71 (Marcus 26/12 22:02 + capacidade 22:04/22:05):
/// observabilidade estrita — taxonomia CLS/ENT/CAS/FCH,
/// linha do tempo do watchdog, placar por versão de captura
/// e tetos do feedback triplicados com truncamento
/// declarado. Nenhuma regra de leitura muda.
void main() {
  const app99 = 'com.app99.driver';
  DateTime h(int hh, int mm, [int ss = 0]) =>
      DateTime(2026, 12, 26, hh, mm, ss);
  EventoLeitura ev(DateTime q, List<String> t) =>
      EventoLeitura(quando: q, pacote: app99, textos: t);

  group('taxonomia CLS sem mudar o filtro', () {
    test('campanha ganha CLS e continua sem registrar', () {
      final textos = [
        'Ganho Garantido',
        'Detalhes da corrida',
        'Você finalizou 11 corrida(s)',
        'R\$ 137,00',
      ];
      expect(interpretarTela(app99, textos), isNull);
      final r = processarEventosLeituraDetalhado(
        existentes: const [],
        eventos: [ev(h(18, 39), textos)],
      );
      expect(r.tocadas, isEmpty);
      expect(
        r.falhas.any(
          (f) =>
              f.sigla == SiglaFalha.cls &&
              f.motivo == 'campanha-ganho-garantido',
        ),
        isTrue,
      );
    });

    test('contextos conhecidos nomeiam motivo fechado', () {
      expect(
        motivoClassificacaoDescartada(['Preferências', 'Aceitar dinheiro']),
        'preferencias-aceitar-dinheiro',
      );
      expect(
        motivoClassificacaoDescartada(['99Abastece', 'Preço do combustível']),
        'abastece-combustivel',
      );
      expect(
        motivoClassificacaoDescartada(['R\$ 0,69/min']),
        'taxa-por-minuto',
      );
      expect(
        motivoClassificacaoDescartada(['Ganhos do dia', 'R\$ 53,28']),
        'total-do-dia',
      );
      expect(
        motivoClassificacaoDescartada(['Tendências de ganhos']),
        'tela-ignorada',
      );
      expect(motivoClassificacaoDescartada(['Mapa']), isNull);
      // Encerrada forte vence: não etiqueta o que não descartou.
      expect(
        motivoClassificacaoDescartada(['Você ganhou', 'Ganho Garantido']),
        isNull,
      );
    });

    test(
      'linha sem texto livre nem PII, motivo fora da lista cai no outro',
      () {
        final f = FalhaEtiquetada(
          quando: h(10, 0),
          sigla: SiglaFalha.cas,
          pkg: '99',
          ocr: true,
          motivo: 'Maria Silva Rua Exemplo 123',
          assinatura: 'Maria Silva Rua Exemplo 123 ABC1D23',
        );
        final linha = f.linha(71);
        expect(linha, contains('sigla=CAS'));
        expect(linha, contains('motivo=outro-cas'));
        expect(linha, contains('v=v71'));
        expect(linha, isNot(contains('Maria')));
        expect(linha, isNot(contains('Rua Exemplo')));
        expect(linha, isNot(contains('ABC1D23')));
        expect(
          RegExp(
            r'^\[FALHA\] ts=\d{2}:\d{2}:\d{2} sigla=(CLS|ENT|CAS|FCH) '
            r'pkg=(uber|99) ocr=[01] motivo=[a-z0-9-]+ sig=[0-9a-f]{4} '
            r'v=v\d+$',
          ).hasMatch(linha),
          isTrue,
        );
      },
    );
  });

  group('CAS placeholder e FCH cronômetro', () {
    test('placeholder removido pelo pontuado etiqueta CAS', () {
      final fila = FilaOfertas();
      fila.registrar(
        RetratoOferta(app: '99', quandoMs: 1000000, valor: 0),
      );
      fila.registrar(
        RetratoOferta(app: '99', quandoMs: 1030000, valor: 20),
      );
      expect(fila.placeholdersRemovidosUltimoRegistro, 1);
      expect(fila.values.single.valor, 20);
    });

    test('fechamento pelo cronômetro é identificado sem mudar status', () {
      final inicio = h(16, 19);
      final corrida = Corrida(
        data: '2026-12-26',
        hora: '16:19',
        valor: 7.60,
        origem: '99',
        id: 'c1',
        automatica: true,
        status: 'rascunho',
        inicioMs: inicio.millisecondsSinceEpoch,
        atualizadaMs: h(16, 33).millisecondsSinceEpoch,
        tempoEstimadoMin: 5,
        tempoIdaMin: 2,
      );
      final (alteradas, cronometro) = expirarRascunhosPresosDetalhado([
        corrida,
      ], h(16, 39));
      expect(alteradas.single.status, 'fechada');
      expect(cronometro, {'c1'});
      // Wrapper antigo devolve o mesmo resultado.
      expect(
        expirarRascunhosPresos([corrida], h(16, 39)).single.status,
        'fechada',
      );
    });
  });

  group('watchdog', () {
    test('anel respeita teto novo 90 e descarta o mais antigo', () {
      final episodios = [
        for (var i = 0; i < 120; i++)
          EpisodioWatchdog(
            downMs: i * 1000,
            upMs: i * 1000 + 500,
            causa: 'onUnbind',
            versaoCodigo: 71,
          ),
      ];
      final anel = anelWatchdog(episodios);
      expect(tetoEpisodiosWatchdog, 90);
      expect(anel.length, 90);
      expect(anel.first.downMs, 30000);
      expect(anel.last.downMs, 119000);
    });

    test('gap calculado e episódio aberto parcial sem inventar up', () {
      final agora = h(12, 0);
      final fechado = EpisodioWatchdog(
        downMs: h(11, 0).millisecondsSinceEpoch,
        upMs: h(11, 40).millisecondsSinceEpoch,
        causa: 'sem-sinal-hyperos',
        versaoCodigo: 71,
      );
      final aberto = EpisodioWatchdog(
        downMs: h(11, 50).millisecondsSinceEpoch,
        upMs: null,
        causa: 'desconhecida',
        versaoCodigo: 71,
      );
      expect(fechado.gapSegundos(agora), 2400);
      expect(fechado.linha(agora), contains('gap_s=2400'));
      expect(aberto.linha(agora), contains('up=pendente'));
      expect(aberto.linha(agora), contains('gap_s=600 parcial=1'));
      expect(
        textoResumoWatchdog([fechado, aberto], agora),
        contains('maior gap 40min00s'),
      );
    });
  });

  group('placar por versão', () {
    test('soma por sigla e separa captura v70 de v71', () {
      const log = '''
(v70 • 1.64.0) [FALHA] ts=10:00:00 sigla=CLS pkg=99 ocr=0 motivo=total-do-dia sig=aaaa v=v70
(v71 • 1.65.0) [FALHA] ts=11:00:00 sigla=CLS pkg=99 ocr=0 motivo=total-do-dia sig=bbbb v=v71
(v71 • 1.65.0) [FALHA] ts=11:01:00 sigla=ENT pkg=uber ocr=1 motivo=captura-preta sig=cccc v=v71
(v71 • 1.65.0) [FALHA] ts=11:02:00 sigla=ENT pkg=99 ocr=0 motivo=throttle-sem-sinal-forte sig=dddd v=v71
''';
      expect(
        textoPlacarFalhas(log, 71),
        'Falhas por sigla (desde a troca para v71): '
        'CLS=1 ENT=2 CAS=0 FCH=0',
      );
      expect(textoPlacarFalhas(log, 70), contains('CLS=1 ENT=0'));
    });

    test('feedback usa placar persistido e declara truncamento', () {
      final pacote = montarPacoteFeedback(
        versaoApp: '1.65.0',
        versaoCodigo: 71,
        estado: const EstadoLeitor(
          placarFalhasTexto:
              'Falhas por sigla (desde a troca para v71): '
              'CLS=9 ENT=8 CAS=7 FCH=6',
          watchdogLinhaTempo: 'Watchdog: 2 episódio(s), maior gap 40min00s',
          truncamentoDiagnostico:
              'TRUNCAMENTO DECLARADO: 3 linha(s) do log mascarado',
        ),
        corridasRecentes: const [],
        logMascarado: '',
        agora: h(23, 0),
      );
      expect(pacote, contains('CLS=9 ENT=8 CAS=7 FCH=6'));
      expect(pacote, contains('maior gap 40min00s'));
      expect(pacote, contains('TRUNCAMENTO DECLARADO'));
    });
  });

  group('capacidade triplicada e retenção', () {
    test('tetos novos são 3x a base auditada', () {
      expect(tetoLogMascaradoCaracteres, 12000 * 3);
      expect(tetoEpisodiosWatchdog, 30 * 3);
      expect(maxSnapshotsDiagnostico, 100 * 3);
      expect(maxBytesLogDepurador, 2 * 1024 * 1024 * 3);
      expect(retencaoDiagnostico, const Duration(hours: 48 * 3));
    });

    test('poda descarta comum antiga antes de FALHA/watchdog', () {
      final comum = 'x' * 80;
      final falha =
          '[FALHA] ts=10:00:00 sigla=ENT pkg=99 ocr=0 '
          'motivo=arvore-vazia sig=abcd v=v71';
      final log = [comum, falha, comum, comum].join('\n');
      final poda = podarLogMascaradoPrioritario(log, teto: 180);
      expect(poda.log, contains('[FALHA]'));
      expect(poda.linhasDescartadas, greaterThan(0));
      expect(poda.log.length, lessThanOrEqualTo(180));
    });

    test('placar e watchdog sobrevivem ao truncamento do dump', () {
      // O placar persistido e o resumo do vigia não derivam do
      // dump: mesmo com log vazio/truncado eles aparecem.
      final pacote = montarPacoteFeedback(
        versaoApp: '1.65.0',
        versaoCodigo: 71,
        estado: const EstadoLeitor(
          placarFalhasTexto:
              'Falhas por sigla (desde a troca para v71): '
              'CLS=1 ENT=2 CAS=3 FCH=4',
          watchdogLinhaTempo:
              'Watchdog: 1 episódio(s), maior gap 05min00s\n'
              '[WATCHDOG] down=10:00:00 up=10:05:00 gap_s=300 '
              'causa=onUnbind v=v71',
          truncamentoDiagnostico:
              'TRUNCAMENTO DECLARADO: 0 linha(s) do log mascarado, '
              '50 snapshot(s) do depurador',
        ),
        corridasRecentes: const [],
        logMascarado: '',
        agora: h(23, 0),
      );
      expect(pacote, contains('CLS=1 ENT=2 CAS=3 FCH=4'));
      expect(pacote, contains('[WATCHDOG]'));
      expect(pacote, contains('50 snapshot(s)'));
    });

    test('declaração aparece só quando o teto estoura', () {
      expect(declaracaoTruncamento(), isEmpty);
      final texto = declaracaoTruncamento(
        linhasLogDescartadas: 12,
        snapshotsDescartados: 3,
        periodoInicio: h(8, 0),
        periodoFim: h(20, 0),
      );
      expect(texto, contains('TRUNCAMENTO DECLARADO'));
      expect(texto, contains('12 linha(s)'));
      expect(texto, contains('3 snapshot(s)'));
      expect(texto, contains('26/12 08:00:00 a 26/12 20:00:00'));
    });

    test('snapshot poda guarda os mais recentes no teto novo', () {
      final agora = h(23, 0);
      final snaps = [
        for (var i = 0; i < 400; i++)
          SnapshotDiagnostico(
            quandoMs: agora.millisecondsSinceEpoch - (400 - i) * 1000,
            pacote: app99,
            fase: 'oferta',
            hash: 'h$i',
            texto: 'snapshot $i',
          ),
      ];
      final podados = podarSnapshotsDiagnostico(snaps, agora: agora);
      expect(podados.length, 300);
      expect(podados.first.hash, 'h100');
      expect(podados.last.hash, 'h399');
    });
  });

  test('changelog v71 diz diagnóstico, capacidade e regra intacta', () {
    final entrada =
        historicoChangelog.firstWhere((e) => e.codigo == 71);
    expect(entrada.codigo, 71);
    expect(entrada.nome, '1.65.0');
    expect(entrada.itens.join(' '), contains('nenhuma regra de leitura'));
    expect(entrada.itens.join(' '), contains('triplicada'));
  });
}
