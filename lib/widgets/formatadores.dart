import 'package:flutter/services.dart';

/// v78 (Marcus 28/12): formatação automática em tempo real nos
/// campos de dinheiro e km — digita só números, o campo monta
/// 1.234,56 (dinheiro) e 61,6 (km) sozinho, sem ponto/vírgula
/// manual. Fonte única da máscara; `parseNum` continua lendo o
/// texto formatado sem mudança.

/// Agrupa milhar pt-BR: 1234567 -> 1.234.567.
String agruparMilhar(String digitos) {
  var resto = digitos;
  final partes = <String>[];
  while (resto.length > 3) {
    partes.insert(0, resto.substring(resto.length - 3));
    resto = resto.substring(0, resto.length - 3);
  }
  partes.insert(0, resto);
  return partes.join('.');
}

/// Máscara de valor com [casas] decimais fixas a partir dos
/// dígitos crus: dinheiro casas=2 (123456 -> 1.234,56), km
/// casas=1 (616 -> 61,6). Vazio continua vazio (campo limpo
/// não vira 0,00 sozinho).
String mascararDigitos(String texto, int casas) {
  var digitos = texto.replaceAll(RegExp(r'\D'), '');
  if (digitos.isEmpty) return '';
  digitos = digitos.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  if (casas == 0) return agruparMilhar(digitos);
  final completo = digitos.padLeft(casas + 1, '0');
  final inteiro = completo.substring(0, completo.length - casas);
  final decimal = completo.substring(completo.length - casas);
  return '${agruparMilhar(inteiro)},$decimal';
}

class FormatadorDecimal extends TextInputFormatter {
  final int casas;
  const FormatadorDecimal(this.casas);

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue antigo,
    TextEditingValue novo,
  ) {
    final texto = mascararDigitos(novo.text, casas);
    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: texto.length),
    );
  }
}

/// Dinheiro: centavos automáticos (1.234,56).
const formatadorDinheiro = FormatadorDecimal(2);

/// Km: uma casa automática (61,6).
const formatadorKm = FormatadorDecimal(1);

/// Inteiro com milhar (1.200), sem decimal: minutos, km/semana.
const formatadorInteiro = FormatadorDecimal(0);
