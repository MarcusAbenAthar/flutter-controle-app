import 'package:flutter/material.dart';

import '../models/lancamento.dart';
import '../services/orcamento.dart' show parseNum;
import '../services/preferencias.dart';
import '../services/repository.dart';
import '../widgets/polimento.dart';
import 'telas.dart' show campo, TipoCampo;

/// Primeira abertura guiada (v14; simplificada na v80 depois que
/// o primeiro testador travou perguntando "o que eu faço aqui?").
/// Princípio permanente (Marcus 28/12): legível por motorista que
/// nunca calculou custo/km, sem manual, sem perguntar — um passo
/// óbvio, linguagem de motorista, exemplo rotulado (nunca padrão
/// silencioso), multiusuário desde a primeira tela. Tema mora em
/// Conta, não aqui. Quem já usa o app nunca vê esta tela — ver
/// deveMostrarOnboarding em preferencias.dart.
class TelaOnboarding extends StatefulWidget {
  final ControleRepository repo;
  final VoidCallback aoConcluir;
  const TelaOnboarding({
    super.key,
    required this.repo,
    required this.aoConcluir,
  });

  @override
  State<TelaOnboarding> createState() => _TelaOnboardingState();
}

class _TelaOnboardingState extends State<TelaOnboarding> {
  // Campos já vêm com exemplo preenchido e rotulado: quem não
  // sabe, só aperta Começar e muda depois. Exemplo intocado
  // continua marcado como exemplo (aviso na tela inicial).
  TipoCustoCarro tipo = TipoCustoCarro.aluguel;
  final custoCarro = TextEditingController(text: '935');
  final kmSemana = TextEditingController(text: '1.500');
  final consumo = TextEditingController(text: '10');
  final precoComb = TextEditingController(text: '3,70');
  final meta = TextEditingController(text: '600');
  bool mexeu = false;
  bool salvando = false;

  List<TextEditingController> get _campos => [
    custoCarro,
    kmSemana,
    consumo,
    precoComb,
    meta,
  ];
  bool _trocandoTipo = false;

  @override
  void initState() {
    super.initState();
    // Meta sozinha não tira a marca de exemplo dos custos.
    for (final c in [custoCarro, kmSemana, consumo, precoComb]) {
      c.addListener(() {
        if (!_trocandoTipo) mexeu = true;
      });
    }
  }

  @override
  void dispose() {
    for (final c in _campos) {
      c.dispose();
    }
    super.dispose();
  }

  String get _rotuloCusto => switch (tipo) {
    TipoCustoCarro.aluguel => 'Quanto você paga de aluguel por semana? R\$',
    TipoCustoCarro.financiamento =>
      'Quanto você paga de financiamento por mês? R\$',
    TipoCustoCarro.proprio => 'Manutenção por semana (opcional) R\$',
  };

  void _trocarTipo(TipoCustoCarro novo) {
    setState(() {
      tipo = novo;
      _trocandoTipo = true;
      // Exemplo acompanha o tipo, sempre rotulado como exemplo.
      custoCarro.text = switch (novo) {
        TipoCustoCarro.aluguel => '935',
        TipoCustoCarro.financiamento => '1.800',
        TipoCustoCarro.proprio => '',
      };
      _trocandoTipo = false;
    });
  }

  Future<void> _concluir({required bool salvar}) async {
    if (salvando) return;
    setState(() => salvando = true);
    try {
      // Só sai da marca de exemplo quem digitou número próprio;
      // exemplo intocado (mesmo trocando o tipo) e pular mantêm
      // a marca e o aviso.
      await Preferencias().salvarConfigExemplo(!(salvar && mexeu));
      if (salvar) {
        final atual = await widget.repo.carregarConfig();
        double ouAtual(String texto, double atualValor) {
          final v = parseNum(texto);
          return v > 0 ? v : atualValor;
        }

        final informado = parseNum(custoCarro.text);
        await widget.repo.salvarConfig(
          atual.copyWith(
            tipoCustoCarro: tipo,
            valorCustoInformado: informado,
            custoCarroSemana: custoSemanalDe(tipo, informado),
            kmSemana: ouAtual(kmSemana.text, atual.kmSemana),
            consumoKmL: ouAtual(consumo.text, atual.consumoKmL),
            precoCombustivel: ouAtual(precoComb.text, atual.precoCombustivel),
          ),
        );
        // Meta é opcional: apagou, não salva nada.
        final metaValor = parseNum(meta.text);
        if (metaValor > 0) {
          await Preferencias().salvarMetaDia(metaValor);
        }
      }
      await Preferencias().salvarOnboardingConcluido();
    } catch (_) {
      // Onboarding nunca trava a entrada no app.
    }
    if (mounted) widget.aoConcluir();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          children: [
            EntradaSuave(
              indice: 0,
              child: Center(
                child: Container(
                  width: 112,
                  height: 112,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F1115),
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(
                      color: tema.colorScheme.primary.withValues(alpha: 0.35),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: tema.colorScheme.primary.withValues(alpha: 0.20),
                        blurRadius: 28,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: const LogoMarca(tamanho: 80),
                ),
              ),
            ),
            const SizedBox(height: 22),
            EntradaSuave(
              indice: 1,
              child: Column(
                children: [
                  Text(
                    'Quanto custa o seu km?',
                    textAlign: TextAlign.center,
                    style: tema.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Configure uma vez só, com os SEUS números. '
                    'Serve pra saber quanto cada km custa e quanto '
                    'precisa entrar por corrida. O dia a dia fica '
                    'na aba Lançamentos.',
                    textAlign: TextAlign.center,
                    style: tema.textTheme.bodyMedium?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Separação visual (feedback do Paulo, 28/12):
                  // configurar uma vez ≠ lançar todo dia. Ele leu
                  // esta tela como fechamento de caixa diário.
                  Row(
                    children: [
                      Expanded(
                        child: _BlocoPeriodo(
                          icone: Icons.tune,
                          titulo: 'Configurar uma vez',
                          texto: 'Esta tela. Fica salvo até você trocar.',
                          destaque: true,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _BlocoPeriodo(
                          icone: Icons.today_outlined,
                          titulo: 'Lançar todo dia',
                          texto: 'Na aba Lançamentos, depois de entrar.',
                          destaque: false,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Não precisa preencher agora: pode depois ou '
                    'nunca, o app funciona com o exemplo. Nada é '
                    'fixo, e a meta é só referência.',
                    textAlign: TextAlign.center,
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Os números já preenchidos são exemplo — não são '
              'seus. Troque pelos seus ou deixe e mude depois.',
              style: tema.textTheme.bodySmall?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Text('Como você paga o carro?', style: tema.textTheme.titleMedium),
            const SizedBox(height: 10),
            SegmentedButton<TipoCustoCarro>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: TipoCustoCarro.aluguel,
                  label: Text('Aluguel'),
                ),
                ButtonSegment(
                  value: TipoCustoCarro.financiamento,
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Financiamento', maxLines: 1),
                  ),
                ),
                ButtonSegment(
                  value: TipoCustoCarro.proprio,
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Carro próprio', maxLines: 1),
                  ),
                ),
              ],
              selected: {tipo},
              onSelectionChanged: (s) => _trocarTipo(s.first),
            ),
            const SizedBox(height: 16),
            campo(_rotuloCusto, custoCarro, hint: 'Exemplo'),
            if (tipo == TipoCustoCarro.proprio)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Carro próprio não tem custo fixo. Se quiser, '
                  'some uma manutenção estimada por semana.',
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: campo(
                    'Quantos km você roda por semana?',
                    kmSemana,
                    hint: 'Exemplo',
                    tipo: TipoCampo.inteiro,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: campo(
                    'Seu carro faz quantos km por litro?',
                    consumo,
                    hint: 'Exemplo',
                    tipo: TipoCampo.km,
                  ),
                ),
              ],
            ),
            campo(
              // Período no rótulo (Paulo misturou): é preço do
              // litro, não o gasto de combustível do dia — esse
              // mora no lançamento diário.
              'Preço do litro do combustível (não é o gasto do dia) R\$',
              precoComb,
              hint: 'Exemplo',
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 8),
              title: const Text('Definir meta diária (opcional)'),
              subtitle: const Text('Você pode configurar isso depois.'),
              children: [
                campo(
                  'Meta por dia — só referência (opcional)',
                  meta,
                  hint: 'Exemplo',
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: salvando ? null : () => _concluir(salvar: true),
              child: const Text('Começar'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: salvando ? null : () => _concluir(salvar: false),
              child: const Text('Configurar depois'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bloco visual de período do onboarding: "configurar uma vez"
/// (destaque) contra "lançar todo dia" (apagado). Sem manual:
/// dois blocos, duas frases.
class _BlocoPeriodo extends StatelessWidget {
  final IconData icone;
  final String titulo;
  final String texto;
  final bool destaque;
  const _BlocoPeriodo({
    required this.icone,
    required this.titulo,
    required this.texto,
    required this.destaque,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cor = destaque
        ? tema.colorScheme.primary
        : tema.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: destaque
            ? tema.colorScheme.primaryContainer.withValues(alpha: 0.45)
            : tema.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: 20, color: cor),
          const SizedBox(height: 6),
          Text(
            titulo,
            style: tema.textTheme.titleSmall?.copyWith(color: cor),
          ),
          const SizedBox(height: 2),
          Text(texto, style: tema.textTheme.bodySmall),
        ],
      ),
    );
  }
}
,
                  meta,
                  hint: 'Exemplo',
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: salvando ? null : () => _concluir(salvar: true),
              child: const Text('Começar'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: salvando ? null : () => _concluir(salvar: false),
              child: const Text('Configurar depois'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bloco visual de período do onboarding: "configurar uma vez"
/// (destaque) contra "lançar todo dia" (apagado). Sem manual:
/// dois blocos, duas frases.
class _BlocoPeriodo extends StatelessWidget {
  final IconData icone;
  final String titulo;
  final String texto;
  final bool destaque;
  const _BlocoPeriodo({
    required this.icone,
    required this.titulo,
    required this.texto,
    required this.destaque,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cor = destaque
        ? tema.colorScheme.primary
        : tema.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: destaque
            ? tema.colorScheme.primaryContainer.withValues(alpha: 0.45)
            : tema.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: 20, color: cor),
          const SizedBox(height: 6),
          Text(
            titulo,
            style: tema.textTheme.titleSmall?.copyWith(color: cor),
          ),
          const SizedBox(height: 2),
          Text(texto, style: tema.textTheme.bodySmall),
        ],
      ),
    );
  }
}
