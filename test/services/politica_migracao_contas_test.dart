import 'package:flutter_test/flutter_test.dart';
import 'package:controle/services/politica_migracao_contas.dart';

void main() {
  group('migração de dados locais entre contas', () {
    test('permite restaurar quando o aparelho está vazio', () {
      expect(
        podeMigrarDadosLocaisParaConta(
          temDadosLocais: false,
          uidDonoDados: null,
          uidDestino: 'conta-b',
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
          uidMigrado: null,
        ),
        isFalse,
      );
    });

    test('permite retomar migração parcial da mesma conta', () {
      expect(
        podeMigrarDadosLocaisParaConta(
          temDadosLocais: true,
          uidDonoDados: 'conta-a',
          uidDestino: 'conta-a',
          uidMigrado: null,
        ),
        isTrue,
      );
    });
  });

  group('documentos remotos durante migração', () {
    test('cria quando o documento ainda não existe', () {
      expect(
        decidirDocumentoMigracao(
          existeRemoto: false,
          conteudoIdentico: false,
        ),
        DecisaoDocumentoMigracao.criar,
      );
    });

    test('mantém documento existente com conteúdo idêntico', () {
      expect(
        decidirDocumentoMigracao(
          existeRemoto: true,
          conteudoIdentico: true,
        ),
        DecisaoDocumentoMigracao.manter,
      );
    });

    test('bloqueia documento existente com conteúdo divergente', () {
      expect(
        decidirDocumentoMigracao(
          existeRemoto: true,
          conteudoIdentico: false,
        ),
        DecisaoDocumentoMigracao.conflito,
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
