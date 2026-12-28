import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/lancamento.dart';
import '../widgets/polimento.dart';

const _canalArquivos = MethodChannel('br.com.marcusaben.controle/arquivos');

/// Número com 2 casas e decimal coerente com o separador
/// (`;` pede vírgula decimal no Excel pt-BR). Não-finito vira
/// 0,00 em vez de "NaN" na planilha.
String _numeroCsv(double valor, String separador) {
  final v = valor.isFinite ? valor : 0.0;
  final texto = v.toStringAsFixed(2);
  return separador == ';' ? texto.replaceAll('.', ',') : texto;
}

/// km_total como soma dos componentes JÁ arredondados, para a
/// linha exportada fechar (km_ida + km_destino = km_total).
String _kmTotalCsv(Corrida c, String separador) {
  int cent(double v) => v.isFinite ? (v * 100).round() : 0;
  final total = (cent(c.kmIda) + cent(c.kmDestino)) / 100;
  return _numeroCsv(total, separador);
}

/// Escape RFC 4180 completo + proteção contra formula
/// injection: quoting quando há separador, aspas, CR ou LF
/// (quebra dentro do campo é preservada entre aspas, não
/// apagada); texto não é trimado (dado é dado). Campo que,
/// ignorados espaços iniciais, começa com = + - @ ou tab
/// ganha apóstrofo na frente para a planilha não executar.
String _escaparCsvTexto(String bruto, String separador) {
  var valor = bruto;
  final semEspacos = valor.trimLeft();
  if (semEspacos.isNotEmpty &&
      (semEspacos.startsWith('=') ||
          semEspacos.startsWith('+') ||
          semEspacos.startsWith('-') ||
          semEspacos.startsWith('@') ||
          semEspacos.startsWith('\t'))) {
    valor = "'$valor";
  }
  if (valor.contains(separador) ||
      valor.contains('"') ||
      valor.contains('\r') ||
      valor.contains('\n')) {
    valor = '"${valor.replaceAll('"', '""')}"';
  }
  return valor;
}

/// Gera CSV das corridas ordenadas cronologicamente, linhas
/// CRLF (RFC 4180). Padrão `;` (Excel pt-BR).
///
/// v75: `somenteConfirmadas` filtra pelo ESTADO real
/// ([Corrida.confirmado]: só fechada sem flag de conferir),
/// não por `valorConfirmado > 0` — confirmada de valor zero/
/// negativo entra, rascunho/pendente/em-andamento com valor
/// sai. Colunas `id`, `confirmado`, `km_confirmado` e
/// `tempo_usado_min`/`tempo_origem` permitem reconciliar com
/// relatório/mapa sem somar provisório por acidente: some
/// `valor_confirmado`, `km_confirmado` e `tempo_usado_min`
/// só de `confirmado = sim`.
String gerarCsvCorridas(
  List<Corrida> corridas, {
  bool somenteConfirmadas = false,
  String separador = ';',
}) {
  final filtradas = somenteConfirmadas
      ? corridas.where((c) => c.confirmado).toList()
      : List<Corrida>.from(corridas);

  filtradas.sort((a, b) {
    final cData = a.data.compareTo(b.data);
    if (cData != 0) return cData;
    final cHora = a.hora.compareTo(b.hora);
    if (cHora != 0) return cHora;
    return a.inicioMs.compareTo(b.inicioMs);
  });

  final buf = StringBuffer();
  final cabecalho = [
    'id',
    'data',
    'hora',
    'origem',
    'categoria',
    'status',
    'confirmado',
    'valor',
    'valor_confirmado',
    'km_ida',
    'km_destino',
    'km_total',
    'km_confirmado',
    'tempo_min',
    'tempo_usado_min',
    'tempo_origem',
    'bairro_embarque',
    'cidade_embarque',
    'uf_embarque',
    'bairro_destino',
    'cidade_destino',
    'uf_destino',
    'paradas',
    'automatica',
    'reajuste_a_confirmar',
    'valor_lido_da_tela',
  ];
  buf.write('${cabecalho.join(separador)}\r\n');
  for (final c in filtradas) {
    final tempo = c.tempoUsado;
    final campos = [
      _escaparCsvTexto(c.id, separador),
      _escaparCsvTexto(c.data, separador),
      _escaparCsvTexto(c.hora, separador),
      _escaparCsvTexto(c.origem, separador),
      _escaparCsvTexto(c.categoria, separador),
      _escaparCsvTexto(c.status, separador),
      c.confirmado ? 'sim' : 'nao',
      _numeroCsv(c.valor, separador),
      _numeroCsv(c.valorConfirmado, separador),
      _numeroCsv(c.kmIda, separador),
      _numeroCsv(c.kmDestino, separador),
      _kmTotalCsv(c, separador),
      // km_confirmado fecha com os componentes exibidos.
      c.kmConfirmado > 0 ? _kmTotalCsv(c, separador) : _numeroCsv(0, separador),
      '${c.tempoMin}',
      _numeroCsv(tempo.min, separador),
      tempo.origem,
      _escaparCsvTexto(c.bairroEmbarque, separador),
      _escaparCsvTexto(c.cidadeEmbarque, separador),
      _escaparCsvTexto(c.ufEmbarque, separador),
      _escaparCsvTexto(c.bairroDestino, separador),
      _escaparCsvTexto(c.cidadeDestino, separador),
      _escaparCsvTexto(c.ufDestino, separador),
      '${c.paradas}',
      c.automatica ? 'sim' : 'nao',
      c.reajusteAConfirmar ? 'sim' : 'nao',
      c.valorLidoDaTela ? 'sim' : 'nao',
    ];
    buf.write('${campos.join(separador)}\r\n');
  }
  return buf.toString();
}

/// Envia o arquivo `.csv` via seletor nativo do Android (WhatsApp, Drive etc.).
Future<bool> compartilharCsvCorridas(
  String csv, {
  String nomeArquivo = 'corridas-controle.csv',
}) async {
  try {
    final ok = await _canalArquivos.invokeMethod<bool>('compartilharCsv', {
      'conteudo': csv,
      'nome': nomeArquivo,
    });
    return ok == true;
  } catch (_) {
    return false;
  }
}

/// Exibe opções para copiar o CSV ou enviar o arquivo via WhatsApp/outros apps.
Future<void> mostrarExportacaoCsvCorridas(
  BuildContext context,
  List<Corrida> corridas, {
  String rotuloEscopo = 'Todas as corridas da aba Corridas',
}) async {
  if (corridas.isEmpty) {
    if (context.mounted) {
      mostrarAvisoSeguro(
        context,
        const SnackBar(content: Text('Nenhuma corrida para exportar.')),
      );
    }
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) =>
        _ExportacaoCsvSheet(corridas: corridas, rotuloEscopo: rotuloEscopo),
  );
}

class _ExportacaoCsvSheet extends StatefulWidget {
  final List<Corrida> corridas;

  /// De onde veio a lista (aba Corridas ou filtro do mapa):
  /// exportar pelo mapa não ignora mais o filtro em silêncio.
  final String rotuloEscopo;
  const _ExportacaoCsvSheet({
    required this.corridas,
    required this.rotuloEscopo,
  });

  @override
  State<_ExportacaoCsvSheet> createState() => _ExportacaoCsvSheetState();
}

class _ExportacaoCsvSheetState extends State<_ExportacaoCsvSheet> {
  bool _somenteConfirmadas = false;
  // v75: padrão Excel pt-BR.
  String _separador = ';';

  @override
  Widget build(BuildContext context) {
    final confirmadasCount = widget.corridas.where((c) => c.confirmado).length;
    final qtdExportada = _somenteConfirmadas
        ? confirmadasCount
        : widget.corridas.length;

    return FolhaInferiorSegura(
      respiro: 20,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Exportar corridas (CSV)',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            '${widget.rotuloEscopo}\n'
            '$qtdExportada corrida(s) selecionada(s) • some '
            'valor_confirmado/km_confirmado só de confirmado=sim; '
            'provisório vai separado.',
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Somente corridas confirmadas'),
            subtitle: Text(
              'Só fechada sem conferir: exclui rascunho, pendente, '
              'em andamento, reajuste, agendada e cancelada '
              '($confirmadasCount de ${widget.corridas.length}).',
            ),
            value: _somenteConfirmadas,
            onChanged: (v) => setState(() => _somenteConfirmadas = v),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Text('Separador:'),
              const SizedBox(width: 12),
              Expanded(
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: ';',
                      label: Text('Ponto e vírgula (;)'),
                    ),
                    ButtonSegment(value: ',', label: Text('Vírgula (,)')),
                  ],
                  selected: {_separador},
                  onSelectionChanged: (s) =>
                      setState(() => _separador = s.first),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            icon: const Icon(Icons.share_outlined),
            label: const Text('Enviar via WhatsApp / App'),
            onPressed: qtdExportada == 0
                ? null
                : () async {
                    final csv = gerarCsvCorridas(
                      widget.corridas,
                      somenteConfirmadas: _somenteConfirmadas,
                      separador: _separador,
                    );
                    final messenger = ScaffoldMessenger.of(context);
                    final inset = MediaQuery.of(context).viewPadding.bottom;
                    Navigator.pop(context);
                    final ok = await compartilharCsvCorridas('\uFEFF$csv');
                    if (!ok) {
                      mostrarAvisoSeguroCom(
                        messenger,
                        inset,
                        const SnackBar(
                          content: Text(
                            'Não consegui abrir o compartilhamento. Use Copiar CSV.',
                          ),
                        ),
                      );
                    }
                  },
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: const Icon(Icons.copy),
            label: const Text('Copiar CSV'),
            onPressed: qtdExportada == 0
                ? null
                : () async {
                    final csv = gerarCsvCorridas(
                      widget.corridas,
                      somenteConfirmadas: _somenteConfirmadas,
                      separador: _separador,
                    );
                    final messenger = ScaffoldMessenger.of(context);
                    final inset = MediaQuery.of(context).viewPadding.bottom;
                    await Clipboard.setData(ClipboardData(text: '\uFEFF$csv'));
                    if (context.mounted) Navigator.pop(context);
                    mostrarAvisoSeguroCom(
                      messenger,
                      inset,
                      const SnackBar(
                        content: Text('CSV das corridas copiado.'),
                      ),
                    );
                  },
          ),
        ],
      ),
    );
  }
}
