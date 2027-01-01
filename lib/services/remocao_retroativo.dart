import '../models/lancamento.dart';
import 'orcamento.dart' show brl;

/// v30: remoção do histórico retroativo importado na v29.
///
/// Decisão do Marcus (24/12): "Apaga o retroativo do app". O
/// total do ano fica fora do app; dentro, só lançamento
/// manual/voz/leitor. Na primeira abertura da v30, tudo que
/// veio da importação sai:
/// - corridas `importada: true`;
/// - dias reconstruídos (`origemImportada` preenchida);
/// - resumos mensais importados (99) e registros de importação.
///
/// Preservação: dia importado que tinha km/despesas (substituía
/// lançamento manual pelo checkbox, ou foi editado depois) fica
/// como dia manual com km/despesas intactos e só a parte
/// importada (bruto das corridas importadas + bônus do PDF)
/// removida. O bônus original de um dia substituído foi
/// sobrescrito na importação e não tem como restaurar com
/// segurança: esses dias são contados e reportados no aviso.
/// Lançamento manual/voz/leitor sem marca de importação nunca
/// é tocado, nem configurações.
class PlanoRemocaoRetroativo {
  final List<Lancamento> lancamentosFinais;
  final List<Corrida> corridasFinais;
  final List<String> datasRemovidas;
  final List<String> datasRestauradas;
  final List<String> idsCorridasRemovidas;
  final int diasBonusNaoRestauravel;
  final double faturamentoRemovido;

  const PlanoRemocaoRetroativo({
    required this.lancamentosFinais,
    required this.corridasFinais,
    required this.datasRemovidas,
    required this.datasRestauradas,
    required this.idsCorridasRemovidas,
    required this.diasBonusNaoRestauravel,
    required this.faturamentoRemovido,
  });

  int get corridasRemovidas => idsCorridasRemovidas.length;
}

PlanoRemocaoRetroativo planejarRemocaoRetroativo(
  List<Lancamento> lancamentos,
  List<Corrida> corridas,
) {
  final importadas = corridas.where((c) => c.importada).toList();
  final brutoImportadoPorDia = <String, double>{};
  for (final c in importadas) {
    brutoImportadoPorDia[c.data] =
        (brutoImportadoPorDia[c.data] ?? 0) + c.valor;
  }
  final diasComCorridaReal = corridas
      .where((c) => !c.importada)
      .map((c) => c.data)
      .toSet();

  final finais = <Lancamento>[];
  final datasRemovidas = <String>[];
  final datasRestauradas = <String>[];
  var diasBonusNaoRestauravel = 0;
  var faturamentoRemovido = 0.0;

  for (final dia in lancamentos) {
    if (!dia.importado) {
      finais.add(dia);
      continue;
    }
    final brutoImportado = brutoImportadoPorDia[dia.data] ?? 0;
    faturamentoRemovido += brutoImportado + dia.bonus;
    // Resíduo de bruto acima do importado = ganho lançado
    // depois (manual/voz/leitor) sobre o dia importado.
    var residual = dia.bruto - brutoImportado;
    if (residual < 0.01) residual = 0;
    final temParteManual = dia.km > 0 ||
        dia.gasto > 0 ||
        residual > 0 ||
        diasComCorridaReal.contains(dia.data);
    if (dia.bonus > 0) diasBonusNaoRestauravel++;
    if (!temParteManual) {
      datasRemovidas.add(dia.data);
      continue;
    }
    // Dia substituído/editado: km e despesas preservados, parte
    // importada fora, marca de importação removida. Bônus do
    // dia era do PDF (ou foi sobrescrito): sai e é reportado.
    datasRestauradas.add(dia.data);
    finais.add(Lancamento(
      data: dia.data,
      bruto: residual,
      km: dia.km,
      combustivel: dia.combustivel,
      alimentacao: dia.alimentacao,
      outros: dia.outros,
      bonus: 0,
      origemImportada: '',
    ));
  }

  return PlanoRemocaoRetroativo(
    lancamentosFinais: finais,
    corridasFinais: corridas.where((c) => !c.importada).toList(),
    datasRemovidas: datasRemovidas,
    datasRestauradas: datasRestauradas,
    idsCorridasRemovidas: importadas.map((c) => c.id).toList(),
    diasBonusNaoRestauravel: diasBonusNaoRestauravel,
    faturamentoRemovido: faturamentoRemovido,
  );
}

/// Resultado da remoção, para o aviso na primeira abertura.
class ResultadoRemocaoRetroativo {
  final int corridasRemovidas;
  final int diasRemovidos;
  final int diasRestaurados;
  final int resumosRemovidos;
  final int registrosRemovidos;
  final int diasBonusNaoRestauravel;
  final double faturamentoRemovido;

  /// Remoção espelhada no Firestore (false = sem login/rede;
  /// tenta de novo nas próximas aberturas, sem repetir o aviso).
  final bool sincronizadoNuvem;

  const ResultadoRemocaoRetroativo({
    this.corridasRemovidas = 0,
    this.diasRemovidos = 0,
    this.diasRestaurados = 0,
    this.resumosRemovidos = 0,
    this.registrosRemovidos = 0,
    this.diasBonusNaoRestauravel = 0,
    this.faturamentoRemovido = 0,
    this.sincronizadoNuvem = true,
  });

  bool get removeuAlgo =>
      corridasRemovidas +
          diasRemovidos +
          diasRestaurados +
          resumosRemovidos +
          registrosRemovidos >
      0;

  String get aviso {
    final partes = <String>[
      if (corridasRemovidas > 0)
        '$corridasRemovidas corridas importadas',
      if (diasRemovidos > 0) '$diasRemovidos dias reconstruídos',
      if (resumosRemovidos > 0)
        '$resumosRemovidos resumos mensais importados (99)',
      if (registrosRemovidos > 0)
        '$registrosRemovidos registros de importação',
    ];
    final buf = StringBuffer(
        'Histórico retroativo removido do app, como você pediu: '
        '${partes.join(', ')}'
        '${faturamentoRemovido > 0 ? ' (${brl(faturamentoRemovido)} de faturamento importado)' : ''}. '
        'Seus lançamentos manuais, de voz e do leitor ficaram '
        'intactos.');
    if (diasRestaurados > 0) {
      buf.write(' $diasRestaurados '
          '${diasRestaurados == 1 ? 'dia tinha' : 'dias tinham'} '
          'km/despesas seus: ficaram como dia manual, só a parte '
          'importada saiu.');
    }
    if (diasBonusNaoRestauravel > 0) {
      buf.write(' Atenção: em $diasBonusNaoRestauravel '
          '${diasBonusNaoRestauravel == 1 ? 'dia' : 'dias'} o bônus '
          'tinha sido sobrescrito pela importação e não deu pra '
          'restaurar o valor original com segurança.');
    }
    if (!sincronizadoNuvem) {
      buf.write(' A limpeza na nuvem ficou pendente e será '
          'tentada de novo ao abrir o app.');
    }
    return buf.toString();
  }
}
