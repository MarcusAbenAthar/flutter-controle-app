import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:controle/models/lancamento.dart';
import 'package:controle/services/leitura_corrida.dart';

/// Motor V3 — teste de contrato único (JSON <-> Dart),
/// replay de rua sanitizado (Uber E 99), invariantes duras
/// do cérebro de dinheiro e tabela compacta por captureId.
void main() {
  const uber = 'com.ubercab.driver';
  const app99 = 'com.app99.driver';
  DateTime h(int hh, int mm, [int ss = 0]) =>
      DateTime(2026, 12, 31, hh, mm, ss);

  group('Contrato único config/regras_leitor_v3.json', () {
    test('limites do cofre e contrato batem com o JSON canônico', () {
      final arquivo = File('config/regras_leitor_v3.json');
      expect(arquivo.existsSync(), isTrue);
      final json = jsonDecode(arquivo.readAsStringSync()) as Map<String, dynamic>;
      expect(json['motor'], MotorV3Regras.motor);
      expect(json['versao_contrato'], MotorV3Regras.versaoContrato);
      expect(json['status_filtro_missao'], MotorV3Regras.statusFiltroMissao);

      final cofre = json['limites_cofre_fotos'] as Map<String, dynamic>;
      expect(cofre['max_fotos'], MotorV3Regras.maxFotosCofre);
      expect(cofre['slots'], MotorV3Regras.slotsCofre);
      expect(cofre['max_lado_px'], MotorV3Regras.maxLadoFotoPx);
      expect(cofre['jpeg_qualidade'], MotorV3Regras.jpegQualidadeFoto);
      expect(cofre['max_bytes_foto'], MotorV3Regras.maxBytesFoto);
      expect(cofre['max_bytes_total'], MotorV3Regras.maxBytesTotalCofre);
      expect(cofre['limite_pacote_chars'], MotorV3Regras.limitePacoteChars);
      expect(cofre['prioridade_pacote'], [
        'descarte_missao',
        'encerrada_suspeita',
        'oferta_99',
        'oferta_uber',
      ]);

      // Vocabulario completo JSON x Dart.
      expect(json['botoes_aceitar'], MotorV3Regras.botoesAceitar);
      expect(json['botoes_selecionar'], MotorV3Regras.botoesSelecionar);
      expect(json['tela_ignorada_sem_botao'],
          MotorV3Regras.telaIgnoradaSemBotao);
      expect(json['missao_palavras_chave'],
          MotorV3Regras.missaoPalavrasChave);
      expect(json['parcelas_sufixo_excluido'],
          MotorV3Regras.sufixosParcelaExcluidos);
      expect(json['parcelas_prefixo_excluido'],
          MotorV3Regras.prefixosParcelaExcluidos);
      expect(json['linhas_excluidas_valor'],
          MotorV3Regras.linhasExcluidasValor);
      expect(json['linhas_excluidas_somente_card_oferta'],
          MotorV3Regras.linhasExcluidasSomenteCardOferta);
      expect(json['frases_cancelada'], MotorV3Regras.frasesCancelada);
      expect(json['frases_encerrada'], MotorV3Regras.frasesEncerrada);
      expect(json['frases_aceita'], MotorV3Regras.frasesAceita);
      expect(json['frases_andamento'], MotorV3Regras.frasesAndamento);
      final categorias = json['categorias_por_app'] as Map<String, dynamic>;
      expect(categorias['Uber'], MotorV3Regras.categoriasUber);
      expect(categorias['99'], MotorV3Regras.categorias99);
      final dinheiro = json['regras_dinheiro'] as Map<String, dynamic>;
      expect(dinheiro['valor_min'], MotorV3Regras.valorMin);
      expect(dinheiro['valor_max_card'], MotorV3Regras.valorMaxCard);
      expect(
        dinheiro['valor_max_encerrada'],
        MotorV3Regras.valorMaxEncerrada,
      );
      expect(dinheiro['janela_duplicidade_ms'],
          MotorV3Regras.janelaDuplicidadeMs);
      expect(dinheiro['tolerancia_km_identidade'],
          MotorV3Regras.toleranciaKmIdentidade);
      expect(dinheiro['tolerancia_valor_centavos'],
          MotorV3Regras.toleranciaValorCentavos);
      expect(
        (json['deriva_layout'] as Map)['falhas_consecutivas_alerta'],
        MotorV3Regras.falhasConsecutivasDeriva,
      );
      final portao = json['portao_coleta'] as Map<String, dynamic>;
      expect(portao['retry_arvore_vazia_ms'], 350);
      expect(portao['max_retries_arvore_vazia'], 1);
    });

    test('Java RegrasV3/Olhos/Portao/Cofre batem com JSON e Dart', () {
      final json = jsonDecode(
        File('config/regras_leitor_v3.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      const base =
          'android/app/src/main/kotlin/br/com/marcusaben/controle/';
      final regrasJava = File('${base}RegrasV3.java').readAsStringSync();
      final olhosJava = File('${base}OlhosV3.java').readAsStringSync();
      final portaoJava = File('${base}PortaoColetaV3.java')
          .readAsStringSync();
      final cofreJava = File('${base}PoliticaCofreFotosV3.java')
          .readAsStringSync();
      final servicoJava = File('${base}CorridaAccessibilityService.java')
          .readAsStringSync();

      List<String> arrayJava(String nome) {
        final m = RegExp(
          '$nome\\s*=\\s*\\{([^}]*)\\}',
          dotAll: true,
        ).firstMatch(regrasJava);
        expect(m, isNotNull, reason: 'array Java $nome ausente');
        return RegExp(r'"([^"]*)"')
            .allMatches(m!.group(1)!)
            .map((e) => e.group(1)!)
            .toList();
      }

      expect(arrayJava('BOTOES_ACEITAR'), json['botoes_aceitar']);
      expect(arrayJava('BOTOES_SELECIONAR'), json['botoes_selecionar']);
      expect(arrayJava('TELA_IGNORADA_SEM_BOTAO'),
          json['tela_ignorada_sem_botao']);
      expect(arrayJava('MISSAO_PALAVRAS_CHAVE'),
          json['missao_palavras_chave']);
      expect(arrayJava('SUFIXOS_PARCELA_EXCLUIDOS'),
          json['parcelas_sufixo_excluido']);
      expect(arrayJava('PREFIXOS_PARCELA_EXCLUIDOS'),
          json['parcelas_prefixo_excluido']);
      expect(arrayJava('LINHAS_EXCLUIDAS_VALOR'),
          json['linhas_excluidas_valor']);
      expect(arrayJava('LINHAS_EXCLUIDAS_SOMENTE_CARD'),
          json['linhas_excluidas_somente_card_oferta']);
      expect(arrayJava('FRASES_CANCELADA'), json['frases_cancelada']);
      expect(arrayJava('FRASES_ENCERRADA'), json['frases_encerrada']);
      expect(arrayJava('FRASES_ACEITA'), json['frases_aceita']);
      expect(arrayJava('FRASES_ANDAMENTO'), json['frases_andamento']);
      final categorias = json['categorias_por_app'] as Map<String, dynamic>;
      expect(arrayJava('CATEGORIAS_UBER'), categorias['Uber']);
      expect(arrayJava('CATEGORIAS_99'), categorias['99']);

      // Constantes numericas Java x JSON/Dart.
      expect(regrasJava, contains('VALOR_MAX_CARD = 600.0'));
      expect(regrasJava, contains('VALOR_MAX_ENCERRADA = 2000.0'));
      expect(regrasJava, contains('VALOR_MIN = 3.0'));
      expect(portaoJava, contains('RETRY_ARVORE_VAZIA_MS = 350L'));
      expect(portaoJava, contains('MAX_RETRIES_ARVORE_VAZIA = 1'));
      for (final slot in MotorV3Regras.slotsCofre) {
        expect(cofreJava, contains('"$slot"'));
      }
      // Caminho vivo ligado (nao so modulo isolado).
      expect(servicoJava, contains('resolverIdentidadeCiclo('));
      expect(servicoJava, contains('OlhosV3.avaliar('));
      expect(servicoJava, contains('RegrasV3.tokenValorExcluido(l,'));
      expect(servicoJava, contains('"encerrada", "encerrada"'));
      expect(olhosJava, contains('avaliarCiclo('));
      // Regex comportamental Dart (espelho dos formatos Java).
      expect(MotorV3Regras.reValor.hasMatch(r'R$36,18'), isTrue);
      expect(MotorV3Regras.reValor.hasMatch(r'R$ 8.63'), isTrue);
      expect(MotorV3Regras.reMinKm.hasMatch('25 min (21.12 km)'), isTrue);
      expect(MotorV3Regras.reXdeYViagens.hasMatch('7/7 viagens'), isTrue);
      expect(MotorV3Regras.ehBotaoAceitar('aceitar'), isTrue);
      expect(MotorV3Regras.ehBotaoAceitar('aceitar dinheiro'), isFalse);
      expect(MotorV3Regras.ehBotaoSelecionar('escolher'), isTrue);
    });
  });

  group('Replay de rua sanitizado (Uber e 99)', () {
    test('todos os casos de test/fixtures/rua/casos_reais_v3.json passam', () {
      final arquivo = File('test/fixtures/rua/casos_reais_v3.json');
      expect(arquivo.existsSync(), isTrue);
      final data = jsonDecode(arquivo.readAsStringSync()) as Map<String, dynamic>;
      final casos = (data['casos'] as List).cast<Map<String, dynamic>>();

      for (final caso in casos) {
        final id = caso['id'] as String;
        final pacote = caso['pacote'] as String;
        final linhas = (caso['linhas'] as List).cast<String>();
        final esperadoFase = caso['esperado_fase'] as String;
        final leitura = interpretarTela(pacote, linhas, quando: h(15, 30));

        if (esperadoFase == 'null') {
          expect(leitura, isNull, reason: 'Caso $id deve ser ignorado');
          continue;
        }
        expect(leitura, isNotNull, reason: 'Caso $id deve ser reconhecido');
        expect(
          leitura!.fase.name,
          esperadoFase,
          reason: 'Fase errada em $id',
        );
        expect(
          leitura.valor,
          closeTo((caso['esperado_valor'] as num).toDouble(), 0.01),
          reason: 'Valor errado em $id',
        );
        if (caso.containsKey('esperado_km_destino')) {
          expect(
            leitura.kmDestino,
            closeTo((caso['esperado_km_destino'] as num).toDouble(), 0.01),
            reason: 'kmDestino errado em $id',
          );
        }
      }
    });

    test('R\$ 8.63 com Est. R\$2,78/km e +15% Uber Pro não captura taxa', () {
      final l = interpretarTela(uber, [
        'Exclusivo',
        'Comfort',
        r'R$ 8.63',
        r'Est. de R$2,78/km',
        '+15% de ganhos Uber Pro',
        '3 min (0,7 km)',
        '6 min (2,4 km)',
        'Centro, Campinas - SP',
        'Cambuí, Campinas - SP',
        'Aceitar',
      ], quando: h(13, 42));
      expect(l, isNotNull);
      expect(l!.valor, closeTo(8.63, 0.01));
      expect(l.valoresCandidatos, [8.63]);
      expect(l.exclusivaProvada, isTrue);
    });

    test('card 99 com tarifa base, parada e dinâmico isola principal R\$ 19,10', () {
      final l = interpretarTela(app99, [
        '99Pop',
        r'R$19,10',
        'Dinâmico 1,5x',
        r'R$1,80 por km',
        r'Tarifa base dinâmica R$ 3,46 inclusa',
        r'Taxa de parada R$ 0,70 inclusa',
        '9Min (2,7km)',
        '1 parada',
        '19Min (7,9km)',
        'Botafogo, Campinas - SP',
        'Cambuí, Campinas - SP',
      ], quando: h(15, 35));
      expect(l, isNotNull);
      expect(l!.app, '99');
      expect(l.fase, FaseCorrida.oferta);
      expect(l.valor, closeTo(19.10, 0.01));
      expect(l.valoresCandidatos, [19.10]);
      expect(l.kmDestino, closeTo(7.9, 0.01));
      expect(l.paradas, 1);
    });

    test('missão nunca contamina valor nem destino (Uber e 99)', () {
      expect(
        MotorV3Regras.ehTextoDestinoContaminado(
          'Parabéns! Você ganhou R\$ 28',
        ),
        isTrue,
      );
      expect(
        interpretarTela(uber, [
          'Parabéns! Você ganhou R\$ 28,00',
          'Missão concluída',
          '7/7 viagens',
        ], quando: h(15, 25)),
        isNull,
      );
      expect(
        interpretarTela(app99, [
          'Parabéns! Você ganhou R\$ 28,00',
          'Missão 7/7 viagens',
        ], quando: h(15, 24)),
        isNull,
      );
    });
  });

  group('Invariantes duras V3 (cérebro de dinheiro)', () {
    test('viagem 0 km com valor cheio vai para Conferir, fora do bruto', () {
      final aberta = Corrida(
        id: 'auto-km0-base',
        data: '2026-12-31',
        hora: '15:50',
        origem: '99',
        valor: 0,
        kmDestino: 0,
        tempoMin: 0,
        status: 'rascunho',
        automatica: true,
        inicioMs: h(15, 50).millisecondsSinceEpoch,
        atualizadaMs: h(15, 50).millisecondsSinceEpoch,
        captureId: 'cap-km0',
      );
      final res = processarEventosLeituraDetalhado(
        existentes: [aberta],
        eventos: [
          EventoLeitura(
            quando: h(16, 0),
            pacote: app99,
            captureId: 'cap-km0',
            textos: [
              'Você ganhou',
              r'R$ 10,80',
              'Corrida finalizada',
            ],
          ),
        ],
      );
      expect(res.tocadas, hasLength(1));
      final c = res.tocadas.first;
      expect(c.valor, closeTo(10.80, 0.01));
      expect(c.kmDestino, 0);
      expect(c.reajusteAConfirmar, isTrue);
      expect(c.confirmado, isFalse);
      expect(c.valorConfirmado, 0);
      expect(c.reajusteMotivo, 'km-viagem-ausente');
    });

    test('mesmo valor + app + janela com km divergente nasce Conferir', () {
      final existente = Corrida(
        id: 'auto-1621-a',
        data: '2026-12-31',
        hora: '15:50',
        origem: 'Uber',
        valor: 16.21,
        kmDestino: 3.5,
        tempoMin: 8,
        status: 'fechada',
        automatica: true,
        inicioMs: h(15, 50).millisecondsSinceEpoch,
        fimMs: h(15, 58).millisecondsSinceEpoch,
        atualizadaMs: h(15, 58).millisecondsSinceEpoch,
        captureId: 'cap-1621-a',
      );
      final duplicada = Corrida(
        id: 'auto-1621-b',
        data: '2026-12-31',
        hora: '15:50',
        origem: 'Uber',
        valor: 16.21,
        kmDestino: 4.5,
        tempoMin: 8,
        status: 'fechada',
        automatica: true,
        inicioMs: h(15, 50).millisecondsSinceEpoch,
        fimMs: h(15, 58).millisecondsSinceEpoch,
        atualizadaMs: h(15, 58).millisecondsSinceEpoch,
        captureId: 'cap-1621-b',
      );
      expect(
        suspeitaDuplicidadeMesmoValor(
          candidata: duplicada,
          existentes: [existente],
        ),
        isTrue,
      );
      // Km dentro da tolerância (<0.2 km) não é divergência suspeita.
      final mesmaKm = Corrida(
        id: 'auto-1621-c',
        data: '2026-12-31',
        hora: '15:50',
        origem: 'Uber',
        valor: 16.21,
        kmDestino: 3.55,
        tempoMin: 8,
        status: 'fechada',
        automatica: true,
        inicioMs: h(15, 50).millisecondsSinceEpoch,
        fimMs: h(15, 58).millisecondsSinceEpoch,
        atualizadaMs: h(15, 58).millisecondsSinceEpoch,
        captureId: 'cap-1621-c',
      );
      expect(
        suspeitaDuplicidadeMesmoValor(
          candidata: mesmaKm,
          existentes: [existente],
        ),
        isFalse,
      );
    });

    test('confirmada com valorFinalVisto é imutável mesmo com final menor', () {
      final confirmada = Corrida(
        id: 'auto-conf-1',
        data: '2026-12-31',
        hora: '12:00',
        origem: 'Uber',
        categoria: 'Comfort',
        valor: 30.00,
        kmDestino: 10.0,
        tempoMin: 18,
        status: 'fechada',
        automatica: true,
        inicioMs: h(12, 0).millisecondsSinceEpoch,
        fimMs: h(12, 18).millisecondsSinceEpoch,
        atualizadaMs: h(12, 18).millisecondsSinceEpoch,
        valorDoCard: true,
        valorFinalVisto: 30.00,
        captureId: 'cap-conf-1',
      );
      expect(confirmada.confirmado, isTrue);
      final res = processarEventosLeituraDetalhado(
        existentes: [confirmada],
        eventos: [
          EventoLeitura(
            quando: h(12, 22),
            pacote: uber,
            captureId: 'cap-conf-1',
            textos: [
              'Última viagem de Comfort',
              r'R$ 15,00',
              '18min',
              '10,0 km',
            ],
          ),
        ],
      );
      if (res.tocadas.isNotEmpty) {
        final depois = res.tocadas.first;
        expect(depois.valor, closeTo(30.00, 0.01));
        expect(depois.confirmado, isTrue);
        expect(depois.reajusteAConfirmar, isFalse);
        expect(depois.valorFinalVisto, closeTo(30.00, 0.01));
      }
    });
  });

  group('Tabela compacta por captureId e alerta de deriva', () {
    test('tabela mostra 1 linha por captureId + alerta de deriva + legado', () {
      final tabela = tabelaResumoCaptureIdV3(
        logMascarado: 'cap=capA fase=oferta\ncap=capA fase=aceita\ncap=capB fase=oferta',
        flagsDeriva: 'deriva-layout-99(5)',
        corridasRecentes: [
          Corrida(
            id: 'c1',
            data: '2026-12-31',
            hora: '15:00',
            origem: 'Uber',
            valor: 36.18,
            kmDestino: 21.1,
            tempoMin: 25,
            status: 'fechada',
            automatica: true,
            captureId: 'capA',
          ),
          Corrida(
            id: 'legado',
            data: '2026-12-30',
            hora: '10:00',
            origem: '99',
            valor: 12.00,
            status: 'fechada',
            automatica: true,
            captureId: '',
          ),
        ],
      );
      expect(tabela, contains('Motor V3'));
      expect(tabela, contains('ALERTA DERIVA LAYOUT: deriva-layout-99(5)'));
      expect(tabela, contains('capA | Uber | 2 | 1 | R\$36.18 | 21.1 | 25 | confirmada'));
      expect(tabela, contains('capB | - | 1 | 0 | - | - | - | sem-corrida'));
      expect(tabela, contains('legado-sem-captureId: 1 registro(s)'));
    });
  });
}
