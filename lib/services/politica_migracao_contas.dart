/// Política fail-closed para impedir que dados locais de uma conta
/// sejam migrados ou espelhados automaticamente para outra.
bool podeMigrarDadosLocaisParaConta({
  required bool temDadosLocais,
  required String? uidDonoDados,
  required String uidDestino,
  required String? uidMigrado,
}) {
  if (!temDadosLocais) return true;
  return uidDonoDados == uidDestino &&
      (uidMigrado == null || uidMigrado == uidDestino);
}

/// Resultado da escrita de migração com proteção contra sobrescrita.
enum DecisaoDocumentoMigracao { criar, manter, conflito }

DecisaoDocumentoMigracao decidirDocumentoMigracao({
  required bool existeRemoto,
  required bool conteudoIdentico,
}) {
  if (!existeRemoto) return DecisaoDocumentoMigracao.criar;
  return conteudoIdentico
      ? DecisaoDocumentoMigracao.manter
      : DecisaoDocumentoMigracao.conflito;
}

/// Só permite espelhar mutações depois de a identidade local e a migração
/// inicial estarem confirmadas para a mesma conta.
bool podeEspelharParaConta({
  required String? uidAlvo,
  required String? uidDonoDados,
  required String? uidMigrado,
}) =>
    uidAlvo != null &&
    uidDonoDados == uidAlvo &&
    uidMigrado == uidAlvo;
