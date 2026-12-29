import 'dart:io';

import 'package:controle/services/feedback_central.dart';
import 'package:flutter_test/flutter_test.dart';

String repetir(String valor, int quantidade) =>
    List<String>.filled(quantidade, valor).join();

void main() {
  group('A2 — limites e validação de feedback_avisos', () {
    test('normaliza e limita nome, relato e campos de identidade', () {
      final relato = repetir('x', 3000);
      final aviso = montarAvisoFeedback(
        uid: '  uid-1  ',
        nome: repetir('N', 140),
        email: ' TESTE@EXEMPLO.COM ',
        versaoCodigo: 84,
        relato: relato,
        agora: DateTime.utc(2026, 12, 29),
      );

      expect(aviso['uid'], 'uid-1');
      expect((aviso['nome'] as String).length, limiteAvisoNome);
      expect(aviso['email'], 'teste@exemplo.com');
      expect((aviso['relato'] as String).length, limiteAvisoRelato);
      expect(
        aviso['grupoChave'],
        grupoChaveFeedback(repetir('x', limiteAvisoRelato), 84),
      );
      expect(aviso.keys, isNot(contains('pacote')));
      expect(aviso.keys, isNot(contains('passageiro')));
      expect(aviso.keys, isNot(contains('endereco')));
    });

    test('remove controles e espaços repetidos do relato', () {
      final aviso = montarAvisoFeedback(
        uid: 'uid-1',
        nome: '',
        email: '',
        versaoCodigo: 84,
        relato: '  falha\n\t ao\u0000 salvar  ',
        agora: DateTime.utc(2026),
      );
      expect(aviso['relato'], 'falha ao salvar');
    });

    test('rejeita UID ausente ou acima do limite', () {
      for (final uid in ['', repetir('u', limiteAvisoUid + 1)]) {
        expect(
          () => montarAvisoFeedback(
            uid: uid,
            nome: '',
            email: '',
            versaoCodigo: 84,
            relato: '',
            agora: DateTime.utc(2026),
          ),
          throwsArgumentError,
        );
      }
    });

    test('rejeita versão e e-mail inválidos', () {
      for (final versao in [0, limiteAvisoVersao + 1]) {
        expect(
          () => montarAvisoFeedback(
            uid: 'uid-1',
            nome: '',
            email: '',
            versaoCodigo: versao,
            relato: '',
            agora: DateTime.utc(2026),
          ),
          throwsArgumentError,
        );
      }
      for (final email in ['sem-email', repetir('a', 201)]) {
        expect(
          () => montarAvisoFeedback(
            uid: 'uid-1',
            nome: '',
            email: email,
            versaoCodigo: 84,
            relato: '',
            agora: DateTime.utc(2026),
          ),
          throwsArgumentError,
        );
      }
    });

    test('regras Firestore exigem contrato fechado e os mesmos limites', () {
      final regras = File('firestore.rules').readAsStringSync();
      final inicio = regras.indexOf('match /feedback_avisos/{avisoId}');
      final fim = regras.indexOf('// Todo caminho não declarado', inicio);
      expect(inicio, greaterThanOrEqualTo(0));
      final bloco = regras.substring(inicio, fim);
      for (final trecho in [
        'keys().hasAll(',
        'keys().hasOnly(',
        'request.resource.data.uid == request.auth.uid',
        'request.resource.data.nome.size() <= 120',
        'request.resource.data.email.size() <= 200',
        'request.resource.data.versaoCodigo <= 999999',
        'request.resource.data.relato.size() <= 2000',
        'nivelDoSolicitante() >= 3',
      ]) {
        expect(bloco, contains(trecho));
      }
      expect(bloco, isNot(contains("'pacote'")));
      expect(bloco, isNot(contains("'endereco'")));
    });
  });
}
