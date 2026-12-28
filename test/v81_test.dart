import 'dart:io';

import 'package:controle/screens/tela_conta.dart'
    show textoMonitoramentoMotorista;
import 'package:controle/services/feedback_central.dart';
import 'package:controle/services/localizacao.dart';
import 'package:controle/services/nivel_acesso.dart';
import 'package:controle/services/rota.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('níveis de acesso', () {
    test('sem documento/campo nasce 1; clamp 1..3', () {
      expect(nivelDeDados(null), 1);
      expect(nivelDeDados({}), 1);
      expect(nivelDeDados({'nivel': 2}), 2);
      expect(nivelDeDados({'nivel': 3}), 3);
      expect(nivelDeDados({'nivel': 99}), 3);
      expect(nivelDeDados({'nivel': 0}), 1);
      expect(nivelDeDados({'nivel': 'lixo'}), 1);
    });
    test('debug só nível 3; testador a partir do 2', () {
      expect(podeVerDebug(1), isFalse);
      expect(podeVerDebug(2), isFalse);
      expect(podeVerDebug(3), isTrue);
      expect(ehTestadorOuMais(1), isFalse);
      expect(ehTestadorOuMais(2), isTrue);
    });
  });

  group('aviso leve de feedback', () {
    test('sem pacote, com quem/versão/relato/hora', () {
      final a = montarAvisoFeedback(
        uid: 'u1',
        nome: 'Paulo',
        email: 'P@Exemplo.com',
        versaoCodigo: 81,
        relato: 'busca deu Manaus',
        agora: DateTime.utc(2026, 12, 28, 18),
      );
      expect(a.keys, isNot(contains('pacote')));
      expect(a['email'], 'p@exemplo.com');
      expect(a['grupoChave'], grupoChaveFeedback('busca deu Manaus', 81));
      expect(a['criadoEm'], '2026-12-28T18:00:00.000Z');
    });
    test('relato gigante é cortado em 2000', () {
      final a = montarAvisoFeedback(
        uid: 'u',
        nome: '',
        email: 'a@b.c',
        versaoCodigo: 81,
        relato: 'x' * 3000,
        agora: DateTime.utc(2026),
      );
      expect((a['relato'] as String).length, 2000);
    });
  });

  group('bug Manaus: referência da busca', () {
    test('selecionado manda; senão minha região; senão viés', () {
      expect(
        referenciaBusca(
          selecionado: (lat: 1, lon: 2),
          minhaRegiao: (lat: 3, lon: 4),
        ).lat,
        1,
      );
      final r = referenciaBusca(minhaRegiao: (lat: -3.1, lon: -60.0));
      expect(r.lat, -3.1);
      expect(r.real, isTrue);
      expect(referenciaBusca().real, isFalse);
      expect(referenciaBusca().lat, isNull); // sem viés fixo de cidade
    });
    test('ordenação: rua perto do motorista antes do homônimo longe', () {
      // Paulo em Manaus: homônimo em Campinas não pode vir antes.
      final sugestoes = [
        const SugestaoEndereco(
          titulo: 'Rua das Flores',
          subtitulo: 'Campinas - SP',
          cidadeUf: 'Campinas - SP',
          lat: -22.91,
          lon: -47.06,
        ),
        const SugestaoEndereco(
          titulo: 'Rua das Flores',
          subtitulo: 'Manaus - AM',
          cidadeUf: 'Manaus - AM',
          lat: -3.12,
          lon: -60.02,
        ),
      ];
      final ordenadas = ordenarSugestoes(
        sugestoes,
        'rua das flores',
        referenciaLat: -3.1,
        referenciaLon: -60.0,
        referenciaReal: true,
      );
      expect(ordenadas.first.cidadeUf, 'Manaus - AM');
    });
    test('POI famoso longe não passa rua local; cidade digitada isenta', () {
      final sugestoes = [
        const SugestaoEndereco(
          titulo: 'Hospital Municipal',
          subtitulo: 'Manaus - AM',
          cidadeUf: 'Manaus - AM',
          lat: -3.12,
          lon: -60.02,
          ehEmpresa: true,
        ),
        const SugestaoEndereco(
          titulo: 'Hospital Municipal',
          subtitulo: 'Campinas - SP',
          cidadeUf: 'Campinas - SP',
          lat: -22.91,
          lon: -47.06,
        ),
      ];
      final local = ordenarSugestoes(sugestoes, 'hospital municipal',
          referenciaLat: -22.91, referenciaLon: -47.06, referenciaReal: true);
      expect(local.first.cidadeUf, 'Campinas - SP');
      final pedida = ordenarSugestoes(sugestoes, 'hospital municipal Manaus',
          referenciaLat: -22.91, referenciaLon: -47.06, referenciaReal: true);
      expect(pedida.first.cidadeUf, 'Manaus - AM');
    });
  });

  group('monitoramento linguagem de motorista', () {
    test('cada estado diz o que falta', () {
      expect(
        textoMonitoramentoMotorista(
          monitoramentoLigado: false,
          leituraAtiva: true,
          conectado: true,
        ),
        contains('desligado aqui no app'),
      );
      expect(
        textoMonitoramentoMotorista(
          monitoramentoLigado: true,
          leituraAtiva: false,
          conectado: false,
        ),
        contains('Falta um passo'),
      );
      expect(
        textoMonitoramentoMotorista(
          monitoramentoLigado: true,
          leituraAtiva: true,
          conectado: true,
        ),
        contains('ligado e lendo'),
      );
    });
  });

  group('regras firestore v81', () {
    final regras = File('firestore.rules').readAsStringSync();
    test('config feedback liberada só get autenticado', () {
      expect(regras, contains('match /configuracao/feedback'));
    });
    test('anti-autopromoção e avisos só nível 3 leem', () {
      expect(regras, contains("request.resource.data.get('nivel', 1) == 1"));
      expect(regras, contains('match /feedback_avisos/{avisoId}'));
      expect(regras, contains('nivelDoSolicitante() >= 3'));
    });
  });

  group('textos salvar/fechar e custo', () {
    test('salvar não fecha; custo rotulado', () {
      final lanc = File('lib/screens/tela_lancamentos.dart').readAsStringSync();
      expect(lanc, contains('Salvar não fecha o dia'));
      final orc = File('lib/screens/tela_orcamento.dart').readAsStringSync();
      expect(orc, contains('quanto seu carro te custa por km'));
    });
  });
}
