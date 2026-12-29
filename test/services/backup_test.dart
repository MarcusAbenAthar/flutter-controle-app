import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:controle/models/lancamento.dart';
import 'package:controle/services/backup.dart';

void main() {
  group('retomada segura de backup', () {
    Lancamento dia({
      double bruto = 100,
      double km = 20,
      double combustivel = 10,
      double alimentacao = 5,
      double outros = 2,
      double bonus = 0,
      String origemImportada = '',
    }) => Lancamento(
      data: '2026-12-27',
      bruto: bruto,
      km: km,
      combustivel: combustivel,
      alimentacao: alimentacao,
      outros: outros,
      bonus: bonus,
      origemImportada: origemImportada,
    );

    test('dia idêntico permite retomar corridas ausentes', () {
      expect(
        diaCompativelComBackup(dia(), dia()),
        isTrue,
      );
    });

    test('qualquer divergência no lançamento impede anexar corridas', () {
      expect(
        diaCompativelComBackup(dia(bruto: 110), dia()),
        isFalse,
      );
      expect(
        diaCompativelComBackup(dia(km: 21), dia()),
        isFalse,
      );
      expect(
        diaCompativelComBackup(
          dia(origemImportada: 'Uber'),
          dia(),
        ),
        isFalse,
      );
    });

    test('tolerância de centavos evita divergência por arredondamento', () {
      expect(
        diaCompativelComBackup(dia(bruto: 100.005), dia()),
        isTrue,
      );
      expect(
        diaCompativelComBackup(dia(bruto: 100.02), dia()),
        isFalse,
      );
    });

    test('JSON truncado sem coleções e configuração não vira backup vazio', () {
      final json = jsonEncode({
        'aplicativo': aplicativoBackup,
        'versaoBackup': versaoBackup,
      });

      expect(
        () => analisarBackup(json),
        throwsA(isA<BackupInvalidoException>()),
      );
    });

    test('data impossível rejeita backup em vez de descartar o registro', () {
      final json = jsonEncode({
        'aplicativo': aplicativoBackup,
        'versaoBackup': versaoBackup,
        'lancamentos': [
          {'data': '2026-02-31', 'bruto': 100},
        ],
        'corridas': [],
        'fechamentos': [],
      });

      expect(
        () => analisarBackup(json),
        throwsA(isA<BackupInvalidoException>()),
      );
    });

    Map<String, dynamic> backupValido({
      List<dynamic> lancamentos = const [],
      Map<String, dynamic>? configuracoes,
    }) => {
      'aplicativo': aplicativoBackup,
      'versaoBackup': versaoBackup,
      'exportadoEm': '2026-12-27T12:00:00.000Z',
      'lancamentos': lancamentos,
      'corridas': <dynamic>[],
      'fechamentos': <dynamic>[],
      'configuracoes': configuracoes ??
          {
            'motorista': <String, dynamic>{},
            'metaDia': 600,
            'temaModo': 'sistema',
            'graficoTipo': 'barras',
          },
    };

    test('cast inválido em campo de lançamento vira erro de backup legível', () {
      final json = jsonEncode(
        backupValido(
          lancamentos: [
            {'data': '2026-12-27', 'bruto': 'cem'},
          ],
        ),
      );
      expect(
        () => analisarBackup(json),
        throwsA(isA<BackupInvalidoException>()),
      );
    });

    test('número fora do limite rejeita backup', () {
      final json = jsonEncode(
        backupValido(
          configuracoes: {
            'motorista': <String, dynamic>{},
            'metaDia': 1e13,
          },
        ),
      );
      expect(
        () => analisarBackup(json),
        throwsA(isA<BackupInvalidoException>()),
      );
    });

    test('texto acima de 4096 caracteres rejeita backup', () {
      final json = jsonEncode(
        backupValido(
          configuracoes: {
            'motorista': <String, dynamic>{},
            'temaModo': List<String>.filled(4097, 'x').join(),
          },
        ),
      );
      expect(
        () => analisarBackup(json),
        throwsA(isA<BackupInvalidoException>()),
      );
    });

    test('estrutura JSON excessivamente profunda rejeita backup', () {
      Object? profundo = 'fim';
      for (var i = 0; i < 66; i++) {
        profundo = {'nivel': profundo};
      }
      final json = jsonEncode(
        backupValido(
          configuracoes: {
            'motorista': <String, dynamic>{},
            'detalhes': profundo,
          },
        ),
      );
      expect(
        () => analisarBackup(json),
        throwsA(isA<BackupInvalidoException>()),
      );
    });

    test('lista com item inválido rejeita backup inteiro', () {
      final json = jsonEncode({
        'aplicativo': aplicativoBackup,
        'versaoBackup': versaoBackup,
        'lancamentos': [
          {'data': '2026-12-27', 'bruto': 100},
          'item corrompido',
        ],
        'corridas': [],
        'fechamentos': [],
      });

      expect(
        () => analisarBackup(json),
        throwsA(isA<BackupInvalidoException>()),
      );
    });
  });
}
