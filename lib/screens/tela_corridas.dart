import 'dart:async';

import 'package:flutter/material.dart';

import '../models/lancamento.dart';
import '../services/exportacao_csv.dart';
import '../services/orcamento.dart';
import '../services/leitura_corrida.dart';
import '../services/relatorios.dart';
import '../services/repository.dart';
import '../widgets/polimento.dart';
import '../widgets/formatadores.dart';
import 'tela_mapa_bairros.dart';

/// v76 (Marcus 28/12 08:10): filtro de período da aba
/// Corridas. Padrão diário — só o dia corrente; ampliar é
/// escolha do motorista. A semântica de janela é a MESMA
/// dos Relatórios/voz ([janelaRelatorio] sobre
/// [janelaPeriodo]): ciclo é o 6+1 configurado, mês é o
/// corrente. Nenhuma segunda verdade de período.
enum FiltroCorridas { hoje, ciclo, mes, tudo }

/// Corridas dentro do filtro. Data inválida só aparece em
/// [FiltroCorridas.tudo] — nunca some do histórico, mas não
/// finge pertencer a um período.
List<Corrida> filtrarCorridas(
  List<Corrida> corridas,
  FiltroCorridas filtro,
  ConfigMotorista config,
  String hojeIso,
) {
  if (filtro == FiltroCorridas.tudo) return List.of(corridas);
  final tipo = switch (filtro) {
    FiltroCorridas.hoje => PeriodoRelatorio.diario,
    FiltroCorridas.ciclo => PeriodoRelatorio.semanal,
    FiltroCorridas.mes => PeriodoRelatorio.mensal,
    FiltroCorridas.tudo => PeriodoRelatorio.anual,
  };
  final janela = janelaRelatorio(tipo, config, hojeIso);
  return corridas.where((c) {
    final d = parseDataIso(c.data);
    return d != null && janela.contemData(d);
  }).toList();
}

/// Rótulo do período exibido, com datas — o motorista sabe
/// exatamente o que está vendo.
String rotuloFiltroCorridas(
  FiltroCorridas filtro,
  ConfigMotorista config,
  String hojeIso,
) {
  if (filtro == FiltroCorridas.tudo) return 'Todo o histórico';
  final tipo = switch (filtro) {
    FiltroCorridas.hoje => PeriodoRelatorio.diario,
    FiltroCorridas.ciclo => PeriodoRelatorio.semanal,
    FiltroCorridas.mes => PeriodoRelatorio.mensal,
    FiltroCorridas.tudo => PeriodoRelatorio.anual,
  };
  return janelaRelatorio(tipo, config, hojeIso).titulo;
}

/// v75: impacto real de excluir, pra confirmação dizer a
/// verdade do dia — confirmada sai do bruto (particular sai
/// do bônus, que já fica fora do bruto); provisória/agendada/
/// cancelada já estão fora, apagar não muda o dia. Usa a
/// regra existente de valorConfirmado, sem reinventar.
String textoImpactoExclusao(Corrida c, String dataBr) {
  final confirmado = c.valorConfirmado;
  if (confirmado <= 0) {
    return 'Está fora do bruto, apagar não muda o dia.';
  }
  if (c.origem == 'Particular') {
    return 'Sai ${brl(confirmado)} do particular de $dataBr '
        '(fora do bruto).';
  }
  return 'Sai ${brl(confirmado)} do bruto de $dataBr.';
}

/// Rótulo de status da corrida (aba Corridas). Rascunho COM
/// valor do card não está "aguardando valor" — o valor já veio
/// no card (rua 30/12 07:42: 99 R$ 24,90 rotulada aguardando
/// valor); aguarda o FIM pra confirmar. Sem valor, aí sim
/// aguarda valor. "pendente-valor" idem, nunca "fechada".
String rotuloStatusCorrida(Corrida c) => switch (c.status) {
  'agendada' => '◷ agendada',
  'agendada-vencida' => '⚠ agendada vencida — conferir',
  'cancelada' =>
    c.valor > 0 && c.categoria.contains('cancelamento')
        ? '✕ cancelada (taxa)'
        : '✕ cancelada',
  'rascunho' =>
    c.valor > 0
        ? '● em andamento — valor do card, aguardando fim'
        : '⚠ aguardando valor',
  'pendente-valor' => '⚠ aguardando valor',
  'em-andamento' => '● em andamento',
  _ when c.reajusteAConfirmar => '⚠ reajuste a confirmar',
  _ when c.valorLidoDaTela => '⚠ valor lido da tela — conferir',
  _ => '✓ fechada',
};

String statusAcessivelCorrida(Corrida c) => switch (c.status) {
  'agendada' => 'Agendada',
  'agendada-vencida' => 'Agendada vencida. Precisa conferir.',
  'cancelada' =>
    c.valor > 0 && c.categoria.contains('cancelamento')
        ? 'Cancelada com taxa.'
        : 'Cancelada.',
  'rascunho' =>
    c.valor > 0
        ? 'Em andamento, com valor do card. Aguardando o fim '
              'para confirmar.'
        : 'Aguardando valor.',
  'pendente-valor' => 'Aguardando valor.',
  'em-andamento' => 'Em andamento.',
  _ when c.reajusteAConfirmar => 'Reajuste a confirmar.',
  _ when c.valorLidoDaTela => 'Valor lido da tela. Precisa conferir.',
  _ => 'Fechada e confirmada.',
};

/// Área de corridas (v61, pedido do Marcus 26/12 08:34):
/// "Deixe uma área de corridas pra vê um por um e se
/// precisar, o motorista ajusta".
///
/// Aba dedicada, fora da Conta: agendamentos futuros,
/// pendentes/conferir e feitas, uma a uma. Cada corrida abre
/// com valor/km/tempo/categoria/bairros/horário e o motorista
/// ajusta valor, km e tempo na mão; confirmar desmarca
/// conferir/reajuste e o dia é recalculado pela diferença.
/// Agendamento futuro também é ajustável e cancelável aqui.
class TelaCorridas extends StatefulWidget {
  final ControleRepository repo;
  final ValueNotifier<int>? versaoDados;

  /// Só para teste: fixa o "hoje" do filtro. Null = hoje real.
  final String? hojeIso;
  const TelaCorridas({
    super.key,
    required this.repo,
    this.versaoDados,
    this.hojeIso,
  });

  @override
  State<TelaCorridas> createState() => _TelaCorridasState();
}

class _TelaCorridasState extends State<TelaCorridas> {
  List<Corrida> _corridas = [];
  ConfigMotorista _config = const ConfigMotorista();
  bool _carregando = true;

  /// v76: padrão diário (Marcus 28/12) — abre só no dia
  /// corrente; o histórico inteiro é um toque em "Tudo".
  FiltroCorridas _filtro = FiltroCorridas.hoje;

  Timer? _timerAviso;

  String get _hojeIso {
    if (widget.hojeIso != null) return widget.hojeIso!;
    final n = DateTime.now();
    return '${n.year.toString().padLeft(4, '0')}-'
        '${n.month.toString().padLeft(2, '0')}-'
        '${n.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    widget.versaoDados?.addListener(_recarregar);
    _recarregar();
  }

  @override
  void dispose() {
    _timerAviso?.cancel();
    widget.versaoDados?.removeListener(_recarregar);
    super.dispose();
  }

  Future<void> _recarregar() async {
    final todas = await widget.repo.listarTodasCorridas();
    final config = await widget.repo.carregarConfig();
    if (!mounted) return;
    setState(() {
      _corridas = todas;
      _config = config;
      _carregando = false;
    });
  }

  /// v76 (Marcus 28/12 08:11): "essa notificação de corrida
  /// excluída não está saindo da tela". Aviso com ação não
  /// pode depender só do relógio interno do SnackBar: aqui
  /// a saída é garantida por timer próprio que fecha o
  /// aviso na duração definida, e um aviso novo substitui o
  /// anterior em vez de empilhar na fila.
  void _mostrarAviso(SnackBar aviso) {
    ScaffoldMessenger.of(context).clearSnackBars();
    _timerAviso?.cancel();
    final controle = mostrarAvisoSeguro(context, aviso);
    _timerAviso = Timer(aviso.duration, controle.close);
  }

  bool _conferir(Corrida c) =>
      c.valorPendente ||
      c.reajusteAConfirmar ||
      c.valorLidoDaTela ||
      c.status == 'rascunho' ||
      c.status == 'agendada-vencida';

  String _dataBr(String iso) {
    final p = iso.split('-');
    return p.length == 3 ? '${p[2]}/${p[1]}' : iso;
  }

  @override
  Widget build(BuildContext context) {
    if (_carregando) {
      return const Center(child: CircularProgressIndicator());
    }
    final visiveis = filtrarCorridas(_corridas, _filtro, _config, _hojeIso);
    final agendadas = visiveis.where((c) => c.status == 'agendada').toList()
      ..sort((a, b) => '${a.data} ${a.hora}'.compareTo('${b.data} ${b.hora}'));
    final conferir =
        visiveis.where((c) => c.status != 'agendada' && _conferir(c)).toList()
          ..sort(
            (a, b) => '${b.data} ${b.hora}'.compareTo('${a.data} ${a.hora}'),
          );
    final feitas =
        visiveis.where((c) => c.status != 'agendada' && !_conferir(c)).toList()
          ..sort(
            (a, b) => '${b.data} ${b.hora}'.compareTo('${a.data} ${a.hora}'),
          );

    Widget secao(String titulo, List<Corrida> lista) {
      if (lista.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
            child: Text(
              '$titulo (${lista.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final c in lista) _item(c),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Text(
            'Toque numa corrida pra ver os detalhes e ajustar '
            'valor, km, tempo ou bairros. Confirmar desmarca o '
            'conferir e recalcula o dia.',
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (filtro, rotulo) in const [
                (FiltroCorridas.hoje, 'Hoje'),
                (FiltroCorridas.ciclo, 'Ciclo'),
                (FiltroCorridas.mes, 'Mês'),
                (FiltroCorridas.tudo, 'Tudo'),
              ])
                ChoiceChip(
                  label: Text(rotulo),
                  selected: _filtro == filtro,
                  onSelected: (_) => setState(() => _filtro = filtro),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Text(
            'Mostrando: ${rotuloFiltroCorridas(_filtro, _config, _hojeIso)}'
            ' • ${visiveis.length} de ${_corridas.length} corrida(s)',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        if (_corridas.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Mapa de bairros e horários'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => TelaMapaBairros(
                        repo: widget.repo,
                        versaoDados: widget.versaoDados,
                      ),
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Exportar CSV'),
                  onPressed: () => mostrarExportacaoCsvCorridas(
                    context,
                    visiveis,
                    rotuloEscopo:
                        'Filtro: ${rotuloFiltroCorridas(_filtro, _config, _hojeIso)}',
                  ),
                ),
              ],
            ),
          ),
        if (_corridas.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text('Nenhuma corrida registrada ainda.'),
          )
        else if (visiveis.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              'Nenhuma corrida neste período. '
              'Amplie o filtro acima pra ver o histórico.',
            ),
          ),
        secao('Agendamentos', agendadas),
        if (conferir.isNotEmpty) _cabecalhoConferir(conferir),
        secao('Conferir', conferir),
        secao('Feitas', feitas),
      ],
    );
  }

  /// v69: pendentes em massa. Quem tem valor capturado
  /// confirma como está de uma vez (total mostrado antes);
  /// sem valor não inventa — continua editável uma a uma.
  Widget _cabecalhoConferir(List<Corrida> conferir) {
    final p = contarPendentes(conferir);
    final confirmaveis = confirmaveisEmMassa(conferir);
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${p.total} fora do bruto confirmado'
              '${p.semValor > 0 ? ' • ${p.semValor} sem valor' : ''}'
              '${p.conferirComValor > 0 ? ' • ${p.conferirComValor} com valor (${brl(p.totalConfirmavel)})' : ''}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            const Text(
              'Confirmar em massa vale só pra quem já tem valor '
              'capturado, do jeito que está. Sem valor, ajuste '
              'uma a uma tocando na corrida — valor não é '
              'inventado.',
            ),
            if (confirmaveis.isNotEmpty) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.done_all_outlined),
                label: Text(
                  'Confirmar todas com valor '
                  '(${confirmaveis.length} • '
                  '${brl(p.totalConfirmavel)})',
                ),
                onPressed: () => _confirmarEmMassa(confirmaveis),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _confirmarEmMassa(List<Corrida> confirmaveis) async {
    final total = confirmaveis.fold(0.0, (a, c) => a + c.valor);
    final km = confirmaveis.fold(0.0, (a, c) => a + c.kmTotal);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar em massa?'),
        content: Text(
          '${confirmaveis.length} corrida(s) com valor entram '
          'no bruto como estão: ${brl(total)}'
          '${km > 0 ? ' • ${numeroBr(km)} km' : ''}. '
          'Quem está sem valor continua pendente. '
          'Dá pra ajustar qualquer uma depois, uma a uma.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar todas'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    for (final c in confirmarCorridasEmMassa(confirmaveis)) {
      await widget.repo.registrarCorridaAutomatica(c);
    }
    widget.versaoDados?.value++;
    await _recarregar();
    if (mounted) {
      _mostrarAviso(
        SnackBar(
          content: Text(
            '${confirmaveis.length} corrida(s) confirmada(s) — '
            '${brl(total)} no bruto.',
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  Widget _item(Corrida c) {
    final km = c.kmTotal > 0 ? ' • ${numeroBr(c.kmTotal)} km' : '';
    final tempo = c.tempoMin > 0 ? ' • ${c.tempoMin} min' : '';
    // Bairro + cidade (+UF): só bairro confunde homônimo
    // (Marcus 30/12).
    String local(String bairro, String cidade, String uf) =>
        cidade.isEmpty
        ? bairro
        : uf.isEmpty
        ? '$bairro ($cidade)'
        : '$bairro ($cidade/$uf)';
    final rota = [
      if (c.bairroEmbarque.isNotEmpty)
        local(c.bairroEmbarque, c.cidadeEmbarque, c.ufEmbarque),
      for (final b in c.bairrosParadas) b.trim(),
      if (c.bairroDestino.isNotEmpty)
        local(c.bairroDestino, c.cidadeDestino, c.ufDestino),
    ].join(' → ');
    return ListTile(
      leading: Icon(
        c.status == 'agendada'
            ? Icons.schedule
            : _conferir(c)
            ? Icons.warning_amber_outlined
            : Icons.check_circle_outline,
      ),
      title: Semantics(
        label:
            '${c.origem}${c.categoria.isNotEmpty ? ' ${c.categoria}' : ''}. '
            'Valor ${brl(c.valor)}.',
        excludeSemantics: true,
        child: Text(
          '${c.origem}${c.categoria.isNotEmpty ? ' ${c.categoria}' : ''} • '
          '${brl(c.valor)}',
        ),
      ),
      subtitle: Semantics(
        label:
            '${_dataBr(c.data)} às ${c.hora}. '
            '${km.isEmpty ? '' : 'Distância ${km.substring(3)}. '}'
            '${tempo.isEmpty ? '' : 'Duração ${tempo.substring(3)}. '}'
            'Status: ${statusAcessivelCorrida(c)}'
            '${rota.isNotEmpty ? '. Rota: $rota.' : ''}',
        excludeSemantics: true,
        child: Text(
          '${_dataBr(c.data)} ${c.hora}$km$tempo • ${rotuloStatusCorrida(c)}'
          '${rota.isNotEmpty ? '\n$rota' : ''}',
        ),
      ),
      isThreeLine: rota.isNotEmpty,
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _abrirDetalhe(c),
    );
  }

  Future<void> _abrirDetalhe(Corrida c) async {
    final res =
        await showModalBottomSheet<({String acao, Corrida? atualizada})>(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => _DetalheCorridaSheet(
            corrida: c,
            dataBr: _dataBr(c.data),
            rotuloStatus: rotuloStatusCorrida(c),
          ),
        );
    if (res == null || !mounted) return;
    if (res.acao == 'excluir') {
      await _confirmarExclusao(c);
      return;
    }
    if (res.acao == 'cancelar') {
      await widget.repo.registrarCorridaAutomatica(
        c.copiarCom(status: 'cancelada', valor: 0, reajusteAConfirmar: false),
      );
    } else if (res.atualizada != null) {
      // v75 identidade da manual legada: grava com a
      // identidade original (id ou chaveDedupe de antes da
      // edição), senão o valor editado mudava a chave e a
      // edição duplicava somando de novo.
      final atualizada = res.atualizada!;
      await widget.repo.registrarCorridaAutomatica(
        atualizada.id.isNotEmpty
            ? atualizada
            : corridaComId(atualizada, c.chaveDedupe),
      );
    }
    widget.versaoDados?.value++;
    await _recarregar();
    if (mounted) {
      _mostrarAviso(
        const SnackBar(
          content: Text('Corrida ajustada.'),
          duration: Duration(seconds: 4),
        ),
      );
    }
  }

  /// v75 (Marcus 28/12): excluir em qualquer status, com o
  /// impacto real no dia antes e Desfazer sempre — restaurar
  /// a cópia re-soma o bruto e recria o documento remoto pelo
  /// mesmo caminho de registro.
  Future<void> _confirmarExclusao(Corrida c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir corrida?'),
        content: Text(
          '${c.origem}${c.categoria.isNotEmpty ? ' ${c.categoria}' : ''} • '
          '${_dataBr(c.data)} ${c.hora} • ${brl(c.valor)}'
          '\n${textoImpactoExclusao(c, _dataBr(c.data))}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final copia = c.id.isNotEmpty ? c : corridaComId(c, c.chaveDedupe);
    await widget.repo.excluirCorrida(c);
    widget.versaoDados?.value++;
    await _recarregar();
    if (!mounted) return;
    _mostrarAviso(
      SnackBar(
        content: const Text('Corrida excluída.'),
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: 'Desfazer',
          onPressed: () async {
            await widget.repo.registrarCorridaAutomatica(copia);
            widget.versaoDados?.value++;
            await _recarregar();
          },
        ),
      ),
    );
  }
}

class _DetalheCorridaSheet extends StatefulWidget {
  final Corrida corrida;
  final String dataBr;
  final String rotuloStatus;

  const _DetalheCorridaSheet({
    required this.corrida,
    required this.dataBr,
    required this.rotuloStatus,
  });

  @override
  State<_DetalheCorridaSheet> createState() => _DetalheCorridaSheetState();
}

class _DetalheCorridaSheetState extends State<_DetalheCorridaSheet> {
  late final TextEditingController _valorCtrl;
  late final TextEditingController _kmCtrl;
  late final TextEditingController _tempoCtrl;
  late final TextEditingController _bairroEmbarqueCtrl;
  late final TextEditingController _bairroDestinoCtrl;

  @override
  void initState() {
    super.initState();
    final c = widget.corrida;
    _valorCtrl = TextEditingController(
      text: c.valor.toStringAsFixed(2).replaceAll('.', ','),
    );
    _kmCtrl = TextEditingController(
      text: c.kmDestino > 0
          ? c.kmDestino.toStringAsFixed(1).replaceAll('.', ',')
          : '',
    );
    _tempoCtrl = TextEditingController(
      text: c.tempoMin > 0 ? '${c.tempoMin}' : '',
    );
    _bairroEmbarqueCtrl = TextEditingController(text: c.bairroEmbarque);
    _bairroDestinoCtrl = TextEditingController(text: c.bairroDestino);
  }

  @override
  void dispose() {
    _valorCtrl.dispose();
    _kmCtrl.dispose();
    _tempoCtrl.dispose();
    _bairroEmbarqueCtrl.dispose();
    _bairroDestinoCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.corrida;
    final rota = [
      if (c.bairroEmbarque.isNotEmpty)
        '${c.bairroEmbarque}${c.cidadeEmbarque.isNotEmpty ? ', ${c.cidadeEmbarque}' : ''}',
      if (c.bairroDestino.isNotEmpty)
        '${c.bairroDestino}${c.cidadeDestino.isNotEmpty ? ', ${c.cidadeDestino}' : ''}',
    ].join(' → ');

    return FolhaInferiorSegura(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${c.origem}${c.categoria.isNotEmpty ? ' ${c.categoria}' : ''} • '
              '${widget.dataBr} ${c.hora}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              '${widget.rotuloStatus}'
              '${c.automatica ? ' • leitura automática' : ' • manual'}'
              '${c.paradas > 0 ? ' • ${c.paradas} parada(s)' : ''}',
            ),
            if (rota.isNotEmpty) ...[const SizedBox(height: 4), Text(rota)],
            if (c.kmIda > 0) ...[
              const SizedBox(height: 4),
              Text('Deslocamento até o passageiro: ${numeroBr(c.kmIda)} km'),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _valorCtrl,
              inputFormatters: const [formatadorDinheiro],
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: c.status == 'agendada'
                    ? 'Valor previsto R\$'
                    : 'Valor R\$',
                helperText: c.status == 'agendada'
                    ? 'Agendamento não entra no bruto até embarcar.'
                    : c.status == 'cancelada'
                    ? 'Cancelada está fora do bruto. Salvar com '
                          'valor reverte pra fechada.'
                    : 'Confirmar desmarca conferir/reajuste.',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _kmCtrl,
                    inputFormatters: const [formatadorKm],
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Km da corrida',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _tempoCtrl,
                    inputFormatters: const [formatadorInteiro],
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Tempo (min)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _bairroEmbarqueCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Bairro embarque',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _bairroDestinoCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Bairro destino',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (c.status == 'agendada')
                  TextButton(
                    onPressed: () => Navigator.pop(context, (
                      acao: 'cancelar',
                      atualizada: null,
                    )),
                    child: const Text('Cancelar agendamento'),
                  ),
                // v75: excluir (hard) em todos os status;
                // agendada mantém também o Cancelar (soft).
                TextButton(
                  onPressed: () => Navigator.pop(context, (
                    acao: 'excluir',
                    atualizada: null,
                  )),
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  child: const Text('Excluir'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Fechar'),
                ),
                FilledButton(
                  onPressed: () {
                    final valor = parseNum(_valorCtrl.text);
                    final km = parseNum(_kmCtrl.text);
                    final tempo =
                        int.tryParse(_tempoCtrl.text.trim()) ?? c.tempoMin;
                    final atualizada = c.copiarCom(
                      valor: valor < 0 ? c.valor : valor,
                      kmDestino: km > 0 ? km : c.kmDestino,
                      tempoMin: tempo,
                      bairroEmbarque: _bairroEmbarqueCtrl.text.trim(),
                      bairroDestino: _bairroDestinoCtrl.text.trim(),
                      status: switch (c.status) {
                        'agendada' => 'agendada',
                        // v75: cancelada automática é reversível
                        // aqui — salvar com valor volta a fechada
                        // e entra no bruto; sem valor, segue fora.
                        'cancelada' => valor > 0 ? 'fechada' : 'cancelada',
                        _ => valor > 0 ? 'fechada' : c.status,
                      },
                      reajusteAConfirmar: false,
                      valorLidoDaTela: false,
                      valorAmbiguo: false,
                    );
                    Navigator.pop(context, (
                      acao: 'salvar',
                      atualizada: atualizada,
                    ));
                  },
                  child: const Text('Salvar e confirmar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
