import 'package:flutter/material.dart';

import '../services/changelog.dart';
import 'adaptacoes.dart';

/// v70: "O que mudou" — aparece uma única vez na primeira
/// abertura após atualizar (depois da splash, sem atrasar os
/// números) e fica acessível em Conta > Atualização do app.
/// Respeita tema e Adaptações: fonte segue a escala do app,
/// marca é símbolo+texto (nunca só cor), botão grande quando
/// a adaptação pede, rolagem dentro do diálogo (barra
/// inferior continua limite físico).
Future<void> mostrarChangelog(
  BuildContext context,
  List<EntradaChangelog> entradas,
) async {
  if (entradas.isEmpty) return;
  final adaptacoes = AdaptacoesScope.de(context);
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('O que mudou'),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.6,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final entrada in entradas) ...[
                Text(
                  '◆ ${entrada.rotulo} — ${entrada.data}',
                  style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                for (final item in entrada.itens)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('• '),
                        Expanded(child: Text(item)),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          style: adaptacoes.botoesGrandes
              ? FilledButton.styleFrom(
                  minimumSize: const Size(160, 64),
                  textStyle: const TextStyle(fontSize: 18),
                )
              : null,
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Entendi'),
        ),
      ],
    ),
  );
}
