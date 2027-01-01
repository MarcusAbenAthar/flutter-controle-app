import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/lancamento.dart';
import '../services/copiloto.dart';
import '../services/leitura_corrida.dart';
import '../services/orcamento.dart';
import '../services/preferencias.dart';
import '../services/relatorios.dart';
import '../services/repository.dart';
import '../services/textos.dart';
import '../services/pedagios.dart';
import '../services/rota.dart';
import '../services/lugares_orcamento.dart';
import '../services/localizacao.dart';
import '../widgets/mapa_rota.dart';
import '../widgets/polimento.dart';
import '../widgets/formatadores.dart';
import '../widgets/temas.dart';
import '../widgets/adaptacoes.dart';
import '../widgets/graficos.dart';
import '../services/voz.dart';
import 'tela_mapa_bairros.dart';

part 'tela_lancamentos.dart';
part 'tela_relatorios.dart';
part 'tela_orcamento.dart';

/// v53: aviso persistente de que custos/meta ainda são os valores
/// de exemplo de fábrica. Some sozinho quando o motorista salva
/// os próprios valores (a marca é limpa no salvar). Quem já
/// configurou nunca vê. [aoConfigurar] é o atalho pra aba onde
/// os valores são ajustados; sem atalho, o aviso é só texto.
class AvisoConfigExemplo extends StatefulWidget {
  final VoidCallback? aoConfigurar;
  final ValueNotifier<int>? versaoDados;
  const AvisoConfigExemplo({super.key, this.aoConfigurar, this.versaoDados});

  @override
  State<AvisoConfigExemplo> createState() => _AvisoConfigExemploState();
}

class _AvisoConfigExemploState extends State<AvisoConfigExemplo> {
  bool _exemplo = false;

  @override
  void initState() {
    super.initState();
    widget.versaoDados?.addListener(_recarregar);
    _recarregar();
  }

  @override
  void dispose() {
    widget.versaoDados?.removeListener(_recarregar);
    super.dispose();
  }

  Future<void> _recarregar() async {
    final v = await Preferencias().configExemplo() ?? false;
    if (mounted && v != _exemplo) setState(() => _exemplo = v);
  }

  @override
  Widget build(BuildContext context) {
    if (!_exemplo) return const SizedBox.shrink();
    final tema = Theme.of(context);
    return Card(
      color: tema.colorScheme.secondaryContainer,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline,
              color: tema.colorScheme.onSecondaryContainer,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Configuração de exemplo',
                    style: tema.textTheme.titleSmall?.copyWith(
                      color: tema.colorScheme.onSecondaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Os custos e a meta são valores de exemplo — '
                    'ajuste os seus para os cálculos serem os do '
                    'seu carro.',
                    style: tema.textTheme.bodyMedium?.copyWith(
                      color: tema.colorScheme.onSecondaryContainer,
                    ),
                  ),
                  if (widget.aoConfigurar != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: widget.aoConfigurar,
                        child: const Text('Ajustar meus valores'),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String hojeIso() {
  final n = DateTime.now();
  return '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
}

String dataBr(String iso) {
  final p = iso.split('-');
  return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : iso;
}

/// Campo numérico pt-BR: mostra com milhar e vírgula
/// (1.234,56), igual à máscara que digita (v78).
String fmtCampo(double v, {int casas = 2}) =>
    v == 0 ? '' : numeroBr(v, casas: casas);

/// v78: tipo do campo decide a máscara automática — dinheiro
/// monta centavos, km monta uma casa, inteiro monta milhar.
/// Digita só números; ponto e vírgula são do campo.
enum TipoCampo { texto, email, dinheiro, km, inteiro }

Widget campo(
  String label,
  TextEditingController c, {
  String? hint,
  bool texto = false,
  bool email = false,
  TipoCampo? tipo,
  ValueChanged<String>? onChanged,
  bool enabled = true,
}) {
  final t =
      tipo ??
      (email
          ? TipoCampo.email
          : texto
          ? TipoCampo.texto
          : TipoCampo.dinheiro);
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      enabled: enabled,
      controller: c,
      onChanged: onChanged,
      keyboardType: switch (t) {
        TipoCampo.email => TextInputType.emailAddress,
        TipoCampo.texto => TextInputType.text,
        TipoCampo.inteiro => TextInputType.number,
        _ => const TextInputType.numberWithOptions(decimal: true),
      },
      inputFormatters: switch (t) {
        TipoCampo.dinheiro => const [formatadorDinheiro],
        TipoCampo.km => const [formatadorKm],
        TipoCampo.inteiro => const [formatadorInteiro],
        _ => null,
      },
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(labelText: label, hintText: hint),
    ),
  );
}

/// Cabeçalho de seção consistente em todas as telas.
Widget secao(BuildContext context, String titulo, {String? subtitulo}) {
  final tema = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 4,
          height: subtitulo == null ? 22 : 36,
          margin: const EdgeInsets.only(top: 2, right: 10),
          decoration: BoxDecoration(
            color: tema.colorScheme.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: tema.textTheme.titleMedium),
              if (subtitulo != null) ...[
                const SizedBox(height: 2),
                Text(subtitulo, style: tema.textTheme.bodySmall),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

/// Título de bloco dentro de um formulário (ex.: Ganhos/Despesas
/// no lançamento do dia), menor que o cabeçalho de seção.
Widget bloco(BuildContext context, String titulo) {
  final tema = Theme.of(context);
  return Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 8),
    child: Text(
      titulo.toUpperCase(),
      style: tema.textTheme.labelLarge?.copyWith(
        color: tema.colorScheme.primary,
      ),
    ),
  );
}

/// Estado vazio com ícone, em vez de texto solto.
Widget vazio(BuildContext context, IconData icone, String texto) {
  final tema = Theme.of(context);
  return Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: tema.colorScheme.primaryContainer,
            child: Icon(
              icone,
              size: 28,
              color: tema.colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: tema.textTheme.bodyMedium?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );
}

Widget metrica(
  BuildContext context,
  String titulo,
  String valor, {
  String? sub,
  bool destaque = false,
  double? valorAnimado,
  String Function(double)? formatarAnimado,
}) {
  final tema = Theme.of(context);
  return Expanded(
    child: Card(
      color: destaque ? tema.colorScheme.primaryContainer : null,
      shape: destaque
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: tema.colorScheme.primary.withValues(alpha: 0.45),
              ),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tema.textTheme.labelSmall,
            ),
            const SizedBox(height: 6),
            if (valorAnimado != null && formatarAnimado != null)
              NumeroAnimado(
                valor: valorAnimado,
                formatar: formatarAnimado,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: destaque
                      ? tema.colorScheme.onPrimaryContainer
                      : tema.colorScheme.onSurface,
                ),
              )
            else
              Text(
                valor,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: destaque
                      ? tema.colorScheme.onPrimaryContainer
                      : tema.colorScheme.onSurface,
                ),
              ),
            if (sub != null) ...[
              const SizedBox(height: 3),
              Text(
                sub,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: tema.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

void _aviso(BuildContext context, String msg) {
  mostrarAvisoSeguro(context, SnackBar(content: Text(msg)));
}

// ---------------- Lançamentos ----------------
