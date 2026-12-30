import 'package:flutter/services.dart';

/// v81: localização aproximada do motorista, só para viés da
/// busca de endereço do Orçamento (bug Manaus: sem referência
/// dele, homônimo longe vinha na frente). Última posição
/// conhecida, sem rastreio e sem gravar; permissão só com
/// toque dele. Sem permissão/posição: null e a busca vai
/// sem viés nenhum (nunca cidade fixa).
class ServicoLocalizacao {
  static const _canal = MethodChannel('br.com.marcusaben.controle/localizacao');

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
      final r = await _canal.invokeMethod<Map<dynamic, dynamic>>(
        'ultimaLocalizacao',
      );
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

/// Localização precisa do leitor (opt-in): métodos separados
/// dos aproximados do Orçamento acima — permissão precisa só é
/// pedida ao ligar a chave na Conta, nunca na abertura nem no
/// Orçamento. Recusar não quebra nada: os bairros seguem vindo
/// só da tela do card, como antes.
extension ServicoLocalizacaoPrecisa on ServicoLocalizacao {
  Future<bool> temPermissaoPrecisa() async {
    try {
      return await ServicoLocalizacao._canal.invokeMethod<bool>(
            'temPermissaoPrecisa',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> pedirPermissaoPrecisa() async {
    try {
      return await ServicoLocalizacao._canal.invokeMethod<bool>(
            'pedirPermissaoPrecisa',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }
}

/// Texto da chave na Conta (padrão Paulo: o motorista entende
/// o quê/quando/para quê na primeira leitura, sem manual).
String textoLocalizacaoPrecisaConta({
  required bool ligada,
  required bool permitida,
}) {
  if (ligada && !permitida) {
    return 'Ligada, mas o Android não liberou a localização '
        'precisa. Toque na chave para liberar — sem isso, os '
        'bairros vêm só da tela do card.';
  }
  if (ligada) {
    return 'Ligada: só com o monitoramento de corridas ativo, '
        'no embarque, nas paradas e no desembarque, o app lê '
        'onde você está naquele momento e guarda só o bairro, '
        'a cidade e a UF. A coordenada nunca é gravada, não há '
        'rastreio nem uso fora da leitura de corrida.';
  }
  return 'Desligada: nenhum uso de localização pelo leitor. '
      'Ligando, só com o monitoramento ativo e só no embarque, '
      'nas paradas e no desembarque, o app guarda só bairro, '
      'cidade e UF — nunca a coordenada, sem rastreio.';
}
