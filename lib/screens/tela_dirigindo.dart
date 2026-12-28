import 'package:flutter/material.dart';

import '../services/comandos.dart';
import '../services/orcamento.dart';
import '../services/preferencias.dart';
import '../services/repository.dart';
import '../services/textos.dart';
import '../services/voz.dart';
import '../services/voz_parser.dart';
import '../widgets/polimento.dart';
import '../widgets/formatadores.dart';
import '../widgets/adaptacoes.dart';
import 'telas.dart' show metrica;

/// Modo Dirigindo: voz dentro do app (ponte enquanto o Gemini não
/// controla o app). Botão grande de microfone, confirmação falada e
/// botões grandes de Confirmar/Cancelar; se a voz falhar, digitação
/// manual sem travar.
///
/// Caminho escolhido em runtime por [escolherCaminhoVoz]: Android 16+
/// com AppFunctions disponível → Gemini; senão (Android 15 do Marcus)
/// → este botão interno.
class TelaDirigindo extends StatefulWidget {
  final ControleRepository repo;

  /// Avisado quando um comando altera os dados, para a aba
  /// Lançamentos recarregar.
  final ValueNotifier<int> versaoDados;

  const TelaDirigindo({
    super.key,
    required this.repo,
    required this.versaoDados,
  });

  @override
  State<TelaDirigindo> createState() => _TelaDirigindoState();
}

enum _Estado { parado, ouvindo, aguardandoConfirmacao }

class _TelaDirigindoState extends State<TelaDirigindo> {
  final _voz = VozNativa();
  late final _comandos = ServicoComandos(widget.repo);
  final _valorManual = TextEditingController();

  _Estado _estado = _Estado.parado;
  ComandoVoz? _pendente;
  String _status = 'Toque no microfone e fale, por exemplo: "mais 43 e 18".';
  String _ultimoTexto = '';
  String _mensagem = '';
  ResultadoComando? _resumo;
  CaminhoVoz _caminho = CaminhoVoz.botaoInterno;
  int _sdkInt = 0;

  /// O app repete o comando em voz antes de lançar (desligável: a
  /// pergunta aparece na tela e o "confirma" falado continua valendo).
  bool _confirmacaoFalada = true;
  List<String> _naoEntendidas = [];
  final _prefs = Preferencias();

  Future<void> _falar(String texto) async {
    if (_confirmacaoFalada) await _voz.falar(texto);
  }

  /// Invalida escutas antigas quando o usuário toca num botão.
  int _geracao = 0;

  @override
  void initState() {
    super.initState();
    widget.versaoDados.addListener(_aoMudarDadosExternos);
    _carregar();
  }

  @override
  void dispose() {
    widget.versaoDados.removeListener(_aoMudarDadosExternos);
    _valorManual.dispose();
    super.dispose();
  }

  /// Dados mudaram fora daqui (limpar dados, login): atualiza o resumo.
  void _aoMudarDadosExternos() {
    _comandos.resumoHoje().then((resumo) {
      if (mounted) setState(() => _resumo = resumo);
    });
  }

  Future<void> _carregar() async {
    final sdk = await _voz.sdkInt();
    final appFunctions = await _voz.appFunctionsDisponivel();
    final resumo = await _comandos.resumoHoje();
    final confirmacao = await _prefs.confirmacaoFalada();
    // Adaptação dois canais: confirmação falada sempre ligada
    // (e o texto continua na tela, como já era).
    final canais = Adaptacoes.deJson(
      await _prefs.adaptacoes(),
    ).canaisDuplos;
    final naoEntendidas = await _prefs.frasesNaoEntendidas();
    if (!mounted) return;
    setState(() {
      _sdkInt = sdk;
      _caminho = escolherCaminhoVoz(
        sdkInt: sdk,
        appFunctionsDisponivel: appFunctions,
      );
      _resumo = resumo;
      _confirmacaoFalada = confirmacao || canais;
      _naoEntendidas = naoEntendidas;
    });
  }

  String get _versaoAndroid {
    const mapa = {
      24: 7,
      25: 7,
      26: 8,
      27: 8,
      28: 9,
      29: 10,
      30: 11,
      31: 12,
      32: 12,
      33: 13,
      34: 14,
      35: 15,
      36: 16,
      37: 17,
    };
    final v = mapa[_sdkInt];
    return v == null ? 'SDK $_sdkInt' : 'Android $v (SDK $_sdkInt)';
  }

  Future<void> _tocarMicrofone() async {
    if (_estado == _Estado.ouvindo) {
      _geracao++;
      await _voz.pararDeOuvir();
      if (mounted) {
        setState(() {
          _estado = _Estado.parado;
          _status = 'Escuta cancelada.';
        });
      }
      return;
    }
    final gen = ++_geracao;
    setState(() {
      _estado = _Estado.ouvindo;
      _status = 'Ouvindo… fale agora.';
      _mensagem = '';
    });
    final permissao = await _voz.pedirPermissaoMicrofone();
    if (!mounted || gen != _geracao) return;
    if (!permissao) {
      setState(() {
        _estado = _Estado.parado;
        _status =
            'Sem permissão de microfone. Libere o microfone para o app '
            'nas configurações do Android ou digite o valor abaixo.';
      });
      return;
    }
    final String texto;
    try {
      texto = await _voz.ouvir();
    } on VozException catch (e) {
      if (!mounted || gen != _geracao) return;
      setState(() {
        _estado = _Estado.parado;
        _status = switch (e.codigo) {
          'sem_permissao' =>
            'Sem permissão de microfone. Libere nas configurações ou '
                'digite o valor abaixo.',
          'cancelado' => 'Escuta cancelada.',
          'indisponivel' =>
            'Reconhecimento de voz indisponível neste aparelho. '
                'Digite o valor abaixo.',
          _ =>
            'Não entendi. Toque no microfone e tente de novo, '
                'ou digite o valor abaixo.',
        };
      });
      return;
    }
    if (!mounted || gen != _geracao) return;
    setState(() => _ultimoTexto = texto);
    await _tratarComando(interpretarComando(texto), gen);
  }

  Future<void> _tratarComando(ComandoVoz cmd, int gen) async {
    switch (cmd.tipo) {
      case TipoComandoVoz.lancarCorrida:
        final onde = cmd.origem.isEmpty ? '' : ' no ${cmd.origem}';
        await _perguntarConfirmacao(
          cmd,
          'Lançar ${brl(cmd.valor!)}$onde no bruto de hoje?',
          gen,
        );
      case TipoComandoVoz.fecharDia:
        if (cmd.kmFinal == null) {
          setState(() {
            _estado = _Estado.parado;
            _status =
                'Faltou o km final. Fale, por exemplo: '
                '"fechar o dia, km final 377".';
          });
          await _falar(
            'Faltou o km final. '
            'Fale, por exemplo: fechar o dia, km final trezentos e '
            'setenta e sete.',
          );
        } else {
          await _perguntarConfirmacao(
            cmd,
            'Fechar o dia com ${numeroBr(cmd.kmFinal!, casas: 1)} km?',
            gen,
          );
        }
      case TipoComandoVoz.lancarDespesa:
        final rotulo = switch (cmd.categoria) {
          'combustivel' => 'de combustível',
          'alimentacao' => 'de alimentação',
          _ => 'de despesa',
        };
        await _perguntarConfirmacao(
          cmd,
          'Lançar ${brl(cmd.valor!)} $rotulo hoje?',
          gen,
        );
      case TipoComandoVoz.corrigirUltimo:
        await _perguntarConfirmacao(
          cmd,
          'Corrigir a última corrida de hoje para ${brl(cmd.valor!)}?',
          gen,
        );
      case TipoComandoVoz.desfazer:
        await _perguntarConfirmacao(
          cmd,
          'Apagar a última corrida lançada hoje?',
          gen,
        );
      case TipoComandoVoz.consultaMeta:
        final meta = await _comandos.consultaMeta();
        if (!mounted || gen != _geracao) return;
        setState(() {
          _estado = _Estado.parado;
          _resumo = meta;
          _mensagem = meta.mensagem;
          _status = 'Toque no microfone para outro comando.';
        });
        await _voz.falar(meta.mensagem);
      case TipoComandoVoz.resumoHoje:
      case TipoComandoVoz.consultaPeriodo:
        final resumo = await _comandos.resumoPeriodo(
          cmd.periodo,
          metrica: cmd.metrica,
          diaSemana: cmd.diaSemana,
        );
        if (!mounted || gen != _geracao) return;
        setState(() {
          _estado = _Estado.parado;
          _resumo = resumo;
          _mensagem = resumo.mensagem;
          _status = 'Toque no microfone para outro comando.';
        });
        await _voz.falar(resumo.mensagem);
      case TipoComandoVoz.copiloto:
        final copiloto = await _comandos.resumoCopiloto();
        if (!mounted || gen != _geracao) return;
        setState(() {
          _estado = _Estado.parado;
          _resumo = copiloto;
          _mensagem = copiloto.mensagem;
          _status = 'Toque no microfone para outro comando.';
        });
        // Comando explícito de consulta: responde falado mesmo com
        // a confirmação falada desligada (o toggle é sobre repetir
        // o comando antes de lançar, não sobre responder pergunta).
        await _voz.falar(copiloto.mensagem);
      case TipoComandoVoz.confirmar:
      case TipoComandoVoz.cancelar:
        setState(() {
          _estado = _Estado.parado;
          _status =
              'Nada para confirmar agora. '
              'Fale um valor, por exemplo: "mais 43 e 18".';
        });
      case TipoComandoVoz.desconhecido:
        // Registro local (só no aparelho) pra ensinar o app depois.
        await _prefs.registrarFraseNaoEntendida(cmd.textoOriginal);
        final lista = await _prefs.frasesNaoEntendidas();
        if (!mounted || gen != _geracao) return;
        setState(() {
          _naoEntendidas = lista;
          _estado = _Estado.parado;
          _status =
              'Não entendi. Você pode falar, por exemplo: '
              '"mais 43 e 18", "quanto eu fiz ontem?" ou '
              '"gastei 90 de combustível".';
        });
        await _voz.falar(
          'Não entendi. Você pode falar, por exemplo: '
          'mais 43 e 18, quanto eu fiz ontem, ou gastei 90 de '
          'combustível.',
        );
    }
  }

  /// Repete o comando em voz e ouve "confirma"/"cancela".
  /// Os botões grandes ficam ativos em paralelo.
  Future<void> _perguntarConfirmacao(
    ComandoVoz cmd,
    String pergunta,
    int gen,
  ) async {
    setState(() {
      _pendente = cmd;
      _estado = _Estado.aguardandoConfirmacao;
      _mensagem = pergunta;
      _status = 'Diga "confirma" ou toque em Confirmar.';
    });
    await _falar(pergunta);
    if (!mounted || gen != _geracao || _pendente == null) return;
    try {
      final texto = await _voz.ouvir();
      if (!mounted || gen != _geracao || _pendente == null) return;
      final resposta = interpretarComando(texto);
      if (resposta.tipo == TipoComandoVoz.confirmar) {
        await _executarPendente();
      } else if (resposta.tipo == TipoComandoVoz.cancelar) {
        await _cancelarPendente();
      } else if (mounted) {
        setState(
          () => _status =
              'Não entendi a confirmação. Toque em Confirmar ou Cancelar.',
        );
      }
    } on VozException {
      if (!mounted || gen != _geracao || _pendente == null) return;
      setState(() => _status = 'Toque em Confirmar ou Cancelar para decidir.');
    }
  }

  Future<void> _executarPendente() async {
    final cmd = _pendente;
    if (cmd == null) return;
    _geracao++;
    await _voz.pararDeOuvir();
    final resultado = switch (cmd.tipo) {
      TipoComandoVoz.fecharDia => await _comandos.fecharDia(
        kmFinal: cmd.kmFinal!,
      ),
      TipoComandoVoz.lancarDespesa => await _comandos.lancarDespesa(
        valor: cmd.valor!,
        categoria: cmd.categoria,
      ),
      TipoComandoVoz.desfazer => await _comandos.desfazerUltima(),
      TipoComandoVoz.corrigirUltimo => await _comandos.corrigirUltimo(
        cmd.valor!,
      ),
      _ => await _comandos.lancarCorrida(valor: cmd.valor!, origem: cmd.origem),
    };
    widget.versaoDados.value++;
    if (!mounted) return;
    setState(() {
      _pendente = null;
      _estado = _Estado.parado;
      _resumo = resultado;
      _mensagem = resultado.mensagem;
      _status = 'Toque no microfone para o próximo comando.';
    });
    await _falar(resultado.mensagem);
  }

  Future<void> _cancelarPendente() async {
    _geracao++;
    await _voz.pararDeOuvir();
    if (!mounted) return;
    setState(() {
      _pendente = null;
      _estado = _Estado.parado;
      _mensagem = '';
      _status = 'Cancelado. Toque no microfone para falar de novo.';
    });
    await _falar('Cancelado.');
  }

  Future<void> _lancarManual() async {
    final valor = parseNum(_valorManual.text);
    if (valor <= 0) {
      setState(() => _status = 'Digite um valor válido, por exemplo 43,18.');
      return;
    }
    _valorManual.clear();
    final resultado = await _comandos.lancarCorrida(valor: valor);
    widget.versaoDados.value++;
    if (!mounted) return;
    setState(() {
      _resumo = resultado;
      _mensagem = resultado.mensagem;
      _status = 'Lançado manualmente.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final ouvindo = _estado == _Estado.ouvindo;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        if (_caminho == CaminhoVoz.gemini)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Gemini no controle',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$_versaoAndroid com AppFunctions: peça ao Gemini '
                    'para lançar corrida, fechar o dia ou resumir hoje. '
                    'O botão abaixo continua como reserva.',
                  ),
                ],
              ),
            ),
          ),
        if (_caminho == CaminhoVoz.gemini) const SizedBox(height: 16),
        if (_resumo != null)
          Row(
            children: [
              metrica(
                context,
                'Bruto de hoje',
                brl(_resumo!.brutoHoje),
                sub: '${_resumo!.qtdCorridasHoje} corridas',
              ),
              const SizedBox(width: 12),
              metrica(
                context,
                'Líquido de hoje',
                brl(_resumo!.liquidoHoje),
                destaque: true,
              ),
            ],
          ),
        const SizedBox(height: 24),
        Center(
          child: PulsoOuvindo(
            ativo: ouvindo,
            cor: Theme.of(context).colorScheme.error,
            child: Container(
              width: 204,
              height: 204,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:
                    (ouvindo
                            ? Theme.of(context).colorScheme.error
                            : Theme.of(context).colorScheme.primary)
                        .withValues(alpha: 0.14),
                border: Border.all(
                  color:
                      (ouvindo
                              ? Theme.of(context).colorScheme.error
                              : Theme.of(context).colorScheme.primary)
                          .withValues(alpha: 0.45),
                  width: 2,
                ),
              ),
              child: Center(
                child: SizedBox(
                  width: 180,
                  height: 180,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      shape: const CircleBorder(),
                      backgroundColor: ouvindo
                          ? Theme.of(context).colorScheme.error
                          : null,
                      foregroundColor: ouvindo ? Colors.white : null,
                    ),
                    onPressed: _tocarMicrofone,
                    child: Icon(ouvindo ? Icons.stop : Icons.mic, size: 80),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          child: Text(
            _status,
            key: ValueKey(_status),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
        if (_ultimoTexto.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Ouvi: "$_ultimoTexto"',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (_mensagem.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            _mensagem,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
        if (_pendente != null) ...[
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 72,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    ),
                    icon: const Icon(Icons.check, size: 32),
                    label: const Text(
                      'Confirmar',
                      style: TextStyle(fontSize: 20),
                    ),
                    onPressed: _executarPendente,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 72,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.close, size: 32),
                    label: const Text(
                      'Cancelar',
                      style: TextStyle(fontSize: 20),
                    ),
                    onPressed: _cancelarPendente,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 32),
        Text(context.texto('dirigindo.semVoz'), style: TextStyle(fontSize: 13)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _valorManual,
                inputFormatters: const [formatadorDinheiro],
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Valor R\$',
                  hintText: '43,18',
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              height: 56,
              child: FilledButton(
                onPressed: _lancarManual,
                child: const Text('Lançar'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        SwitchListTile(
          title: Text(context.texto('dirigindo.confirmacaoFalada')),
          subtitle: Text(
            _confirmacaoFalada
                ? 'O app repete o comando em voz antes de lançar.'
                : 'Desligada: a pergunta aparece na tela; diga "confirma" '
                      'ou toque em Confirmar.',
          ),
          value: _confirmacaoFalada,
          onChanged: (v) async {
            setState(() => _confirmacaoFalada = v);
            await _prefs.salvarConfirmacaoFalada(v);
          },
        ),
        const SizedBox(height: 8),
        Text(
          'Ex.: "mais 43 e 18" • "como tô?" • "quanto eu fiz hoje?" • '
          '"fechar o dia, km final 377"',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (_naoEntendidas.isNotEmpty) ...[
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Frases que não entendi',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton.icon(
                onPressed: () async {
                  await _prefs.limparFrasesNaoEntendidas();
                  if (mounted) setState(() => _naoEntendidas = []);
                },
                icon: const Icon(Icons.delete_outline),
                label: const Text('Limpar'),
              ),
            ],
          ),
          Text(
            'Guardadas só neste aparelho. Mostre pra quem desenvolve '
            'o app pra ele aprender esses jeitos de falar.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          for (final frase in _naoEntendidas)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text('• "$frase"'),
            ),
        ],
      ],
    );
  }
}
