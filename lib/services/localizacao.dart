import 'package:flutter/services.dart';

/// v81: localização aproximada do motorista, só para viés da
/// busca de endereço do Orçamento (bug Manaus: sem referência
/// dele, homônimo longe vinha na frente). Última posição
/// conhecida, sem rastreio e sem gravar; permissão só com
/// toque dele. Sem permissão/posição: null e a busca vai
/// sem viés nenhum (nunca cidade fixa).
class ServicoLocalizacao {
  static const _canal =
      MethodChannel('br.com.marcusaben.controle/localizacao');

  Future<bool> temPermissao() async {
    try {
      return await _canal.invokeMethod<bool>('temPermissao') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> pedirPermissao() async {
    try {
      return await _canal.invokeMethod<bool>('pedirPermissao') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<({double lat, double lon})?> ultima() async {
    try {
      final r = await _canal
          .invokeMethod<Map<dynamic, dynamic>>('ultimaLocalizacao');
      final lat = (r?['lat'] as num?)?.toDouble();
      final lon = (r?['lon'] as num?)?.toDouble();
      if (lat == null || lon == null) return null;
      return (lat: lat, lon: lon);
    } catch (_) {
      return null;
    }
  }
}

/// Referência da busca (global, Marcus 15:40): outro endereço
/// já selecionado manda; senão a localização do motorista,
/// onde ele estiver; senão NENHUMA referência (busca sem viés,
/// nunca cidade fixa). Pura para teste.
({double? lat, double? lon, bool real}) referenciaBusca({
  ({double lat, double lon})? selecionado,
  ({double lat, double lon})? minhaRegiao,
}) {
  if (selecionado != null) {
    return (lat: selecionado.lat, lon: selecionado.lon, real: true);
  }
  if (minhaRegiao != null) {
    return (lat: minhaRegiao.lat, lon: minhaRegiao.lon, real: true);
  }
  return (lat: null, lon: null, real: false);
}
