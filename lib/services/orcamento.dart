import '../models/lancamento.dart';

class ResultadoOrcamento {
  final double preco;
  final double precoKm;
  final double custoKmTotal; // km * custo total por km
  final double custoTempo;
  final double pedagios;

  /// Pedágio da volta, calculado pela rota inversa (nunca o dobro
  /// cego da ida: praça unidirecional não cobra no retorno).
  final double pedagiosVolta;

  /// Opção "pedágio ida e volta" ligada neste orçamento.
  final bool idaVolta;
  final double adicional;
  const ResultadoOrcamento(this.preco, this.precoKm, this.custoKmTotal,
      this.custoTempo,
      {this.pedagios = 0,
      this.pedagiosVolta = 0,
      this.idaVolta = false,
      this.adicional = 0});
}

/// preco = km*(custoCarroKm + precoCombustivel/consumo)
///       + minutos*valorMinuto + pedagios ida + pedagios volta
///       + adicional
/// (mesma fórmula do controle-app web)
ResultadoOrcamento calcularOrcamento({
  required double km,
  required double minutos,
  required double pedagios,
  double pedagiosVolta = 0,
  bool idaVolta = false,
  required double adicional,
  required ConfigMotorista config,
}) {
  final custoKm = km * config.custoTotalKm;
  final custoTempo = minutos * config.valorMinuto;
  final volta = idaVolta ? pedagiosVolta : 0.0;
  final preco = custoKm + custoTempo + pedagios + volta + adicional;
  final precoKm = km > 0 ? preco / km : 0.0;
  return ResultadoOrcamento(preco, precoKm, custoKm, custoTempo,
      pedagios: pedagios,
      pedagiosVolta: volta,
      idaVolta: idaVolta,
      adicional: adicional);
}

/// Formata em BRL pt-BR: R$ 1.234,56
String brl(double v) {
  // v75: arredonda uma vez em centavos (carry: 1,999 vira
  // R$ 2,00, não "R$ 1,100"); não-finito não quebra a tela.
  if (!v.isFinite) return 'R\$ 0,00';
  final totalCentavos = (v.abs() * 100).round();
  final negativo = v < 0 && totalCentavos > 0;
  final inteiro = totalCentavos ~/ 100;
  final centavos = totalCentavos % 100;
  var inteiroFmt = inteiro.toString();
  final buffer = StringBuffer();
  while (inteiroFmt.length > 3) {
    buffer.write('.${inteiroFmt.substring(inteiroFmt.length - 3)}');
    inteiroFmt = inteiroFmt.substring(0, inteiroFmt.length - 3);
  }
  final milhar = '$inteiroFmt$buffer';
  return '${negativo ? '-' : ''}R\$ $milhar,${centavos.toString().padLeft(2, '0')}';
}

/// Número pt-BR com casas decimais: 1.500,0
String numeroBr(double v, {int casas = 1}) {
  if (!v.isFinite) v = 0;
  final s = v.toStringAsFixed(casas);
  final partes = s.split('.');
  var inteiro = partes[0];
  final buffer = StringBuffer();
  final negativo = inteiro.startsWith('-');
  if (negativo) inteiro = inteiro.substring(1);
  while (inteiro.length > 3) {
    buffer.write('.${inteiro.substring(inteiro.length - 3)}');
    inteiro = inteiro.substring(0, inteiro.length - 3);
  }
  final dec = casas > 0 ? ',${partes[1]}' : '';
  return '${negativo ? '-' : ''}$inteiro$buffer$dec';
}

/// Parse pt-BR tolerante: aceita "935", "935,00", "935.00", "0,50",
/// "0.50", "1.500", "1.500,00", "R$ 3,70".
/// Regra: com vírgula e ponto, o último separador é o decimal e o outro
/// é milhar. Só vírgula = decimal. Só ponto = decimal, exceto padrão de
/// milhar (1.500 / 12.345.678), que é inteiro com separador de milhar.
double parseNum(String s) {
  var t = s.trim().replaceAll('R\$', '').replaceAll(' ', '');
  if (t.isEmpty) return 0;
  final negativo = t.startsWith('-');
  if (negativo) t = t.substring(1);
  final temPonto = t.contains('.');
  final temVirgula = t.contains(',');
  String normalizado;
  if (temPonto && temVirgula) {
    if (t.lastIndexOf(',') > t.lastIndexOf('.')) {
      normalizado = t.replaceAll('.', '').replaceAll(',', '.');
    } else {
      normalizado = t.replaceAll(',', '');
    }
  } else if (temVirgula) {
    normalizado = t.replaceAll(',', '.');
  } else if (temPonto) {
    final milhar = RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(t);
    normalizado = milhar ? t.replaceAll('.', '') : t;
  } else {
    normalizado = t;
  }
  final v = double.tryParse(normalizado) ?? 0;
  return negativo ? -v : v;
}

/// Texto direto pro cliente, igual ao do web: sem custos/margem.
String montarTextoCliente({
  required String inicio,
  required String destino,
  required double km,
  required ResultadoOrcamento r,
}) {
  final ini = inicio.trim();
  final des = destino.trim();
  String cabeca;
  if (ini.isNotEmpty && des.isNotEmpty) {
    cabeca = 'Olá! Viagem $ini - $des';
  } else if (des.isNotEmpty) {
    cabeca = 'Olá! Viagem para $des';
  } else if (ini.isNotEmpty) {
    cabeca = 'Olá! Viagem saindo de $ini';
  } else {
    cabeca = 'Olá! Segue o valor da viagem';
  }
  if (km > 0) cabeca += ', ${numeroBr(km)} km';
  cabeca += ', ${brl(r.preco)}.';
  // Pedágio e adicional separados: somar os dois numa frase só
  // fazia parecer cobrança duplicada (print 25/12). Ida e volta
  // também separados, com a volta real da rota inversa.
  final partes = <String>[];
  if (r.idaVolta && r.pedagios > 0 && r.pedagiosVolta > 0) {
    partes.add(
        'pedágios de ida e volta de ${brl(r.pedagios + r.pedagiosVolta)} '
        '(ida ${brl(r.pedagios)} + volta ${brl(r.pedagiosVolta)})');
  } else if (r.idaVolta && r.pedagios > 0) {
    partes.add('pedágios da ida de ${brl(r.pedagios)} (volta sem pedágio)');
  } else if (r.idaVolta && r.pedagiosVolta > 0) {
    partes.add(
      'pedágios da volta de ${brl(r.pedagiosVolta)} (ida sem pedágio)',
    );
  } else if (r.pedagios > 0) {
    partes.add('pedágios de ${brl(r.pedagios)}');
  }
  if (r.adicional > 0) {
    partes.add('valor adicional de ${brl(r.adicional)}');
  }
  if (partes.isNotEmpty) {
    cabeca += ' Já inclui ${partes.join(' e ')}, sem cobrança extra depois.';
  }
  return cabeca;
}
