/// Política fail-closed para impedir que dados locais de uma conta
/// sejam migrados ou espelhados automaticamente para outra.
bool podeMigrarDadosLocaisParaConta({
  required bool temDadosLocais,
  required String? uidDonoDados,
  required String uidDestino,
  required bool destinoTemDados,
  required String? uidMigrado,
}) {
  if (!temDadosLocais) return true;
  if (uidDonoDados != uidDestino) return false;
  if (uidMigrado == uidDestino) return true;
  return !destinoTemDados;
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
