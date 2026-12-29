import 'package:flutter_test/flutter_test.dart';
import 'package:controle_app/services/politica_migracao_contas.dart';

void main() {
  group('migração de dados locais entre contas', () {
    test('permite restaurar quando o aparelho está vazio', () {
      expect(
        podeMigrarDadosLocaisParaConta(
          temDadosLocais: false,
          uidDonoDados: null,
          uidDestino: 'conta-b',
          destinoTemDados: true,
          uidMigrado: null,
        ),
        isTrue,
      );
    });

    test('bloqueia dados cujo proprietário é outra conta', () {
      expect(
        podeMigrarDadosLocaisParaConta(
          temDadosLocais: true,
          uidDonoDados: 'conta-a',
          uidDestino: 'conta-b',
          destinoTemDados: false,
          uidMigrado: 'conta-a',
        ),
        isFalse,
      );
    });

    test('bloqueia dados legados sem proprietário comprovado', () {
      expect(
        podeMigrarDadosLocaisParaConta(
          temDadosLocais: true,
          uidDonoDados: null,
          uidDestino: 'conta-b',
          destinoTemDados: false,
          uidMigrado: null,
        ),
        isFalse,
      );
    });

    test('bloqueia migração inicial sobre conta remota já preenchida', () {
      expect(
        podeMigrarDadosLocaisParaConta(
          temDadosLocais: true,
          uidDonoDados: 'conta-a',
          uidDestino: 'conta-a',
          destinoTemDados: true,
          uidMigrado: null,
        ),
        isFalse,
      );
    });

    test('permite continuação quando a migração da mesma conta já concluiu', () {
      expect(
        podeMigrarDadosLocaisParaConta(
          temDadosLocais: true,
          uidDonoDados: 'conta-a',
          uidDestino: 'conta-a',
          destinoTemDados: true,
          uidMigrado: 'conta-a',
        ),
        isTrue,
      );
    });
  });

  group('espelhamento', () {
    test('exige UID alvo, proprietário e migração iguais', () {
      expect(
        podeEspelharParaConta(
          uidAlvo: 'conta-a',
          uidDonoDados: 'conta-a',
          uidMigrado: 'conta-a',
        ),
        isTrue,
      );
      expect(
        podeEspelharParaConta(
          uidAlvo: 'conta-b',
          uidDonoDados: 'conta-a',
          uidMigrado: 'conta-a',
        ),
        isFalse,
      );
      expect(
        podeEspelharParaConta(
          uidAlvo: 'conta-a',
          uidDonoDados: 'conta-a',
          uidMigrado: null,
        ),
        isFalse,
      );
    });
  });
}
