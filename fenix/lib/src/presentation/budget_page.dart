import 'package:flutter/material.dart';

class FenixBudgetPage extends StatelessWidget {
  const FenixBudgetPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Orçamento de corrida particular',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        const Text(
          'O motor de cálculo já está implementado no domínio: custo por '
          'distância, tempo, pedágios de ida e volta e adicional. A próxima '
          'etapa é conectar busca de rota, geocodificação e entrada dos valores.',
        ),
        const SizedBox(height: 16),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Configure os custos do veículo na aba Conta antes de emitir '
              'um orçamento. Nenhum preço será estimado com valores fictícios.',
            ),
          ),
        ),
      ],
    );
  }
}
