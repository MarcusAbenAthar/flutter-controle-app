/// v70 (Marcus 26/12 20:12): "na hora que eu abrir o
/// aplicativo ver uma única vez o change log, para eu saber
/// acompanhar com mais clareza o que foi alterado."
///
/// Histórico embutido, uma entrada por versão. A cada versão
/// nova, acrescentar UMA entrada no fim da lista (código,
/// nome, data, itens em português claro de motorista).
/// Entradas anteriores à v70 são resumos fiéis ao entregue,
/// para o salto de versão mostrar o acumulado etiquetado —
/// cada versão na sua seção, sem misturar.
class EntradaChangelog {
  final int codigo; // versionCode (ex.: 70)
  final String nome; // versionName (ex.: 1.64.0)
  final String data; // dd/MM/aaaa
  final List<String> itens;
  const EntradaChangelog({
    required this.codigo,
    required this.nome,
    required this.data,
    required this.itens,
  });

  String get rotulo => 'v$codigo • $nome';
}

const historicoChangelog = <EntradaChangelog>[
  EntradaChangelog(
    codigo: 56,
    nome: '1.50.0',
    data: '25/12/2026',
    itens: [
      'Leitor: card só com botão Aceitar agora conta como oferta e dispara a leitura do valor.',
      'App inteiro mais rápido ao abrir.',
    ],
  ),
  EntradaChangelog(
    codigo: 57,
    nome: '1.51.0',
    data: '25/12/2026',
    itens: [
      'Conta organizada em seções que abrem e fecham, sem aquela pilha de opções.',
    ],
  ),
  EntradaChangelog(
    codigo: 58,
    nome: '1.52.0',
    data: '25/12/2026',
    itens: [
      'Gráficos nos Relatórios e resumo do período como imagem para compartilhar.',
      'Nada fica escondido atrás da barra inferior.',
    ],
  ),
  EntradaChangelog(
    codigo: 59,
    nome: '1.53.0',
    data: '26/12/2026',
    itens: [
      'Leitor: segunda corrida não é mais engolida pela primeira; leitura do valor do card reforçada.',
    ],
  ),
  EntradaChangelog(
    codigo: 60,
    nome: '1.54.0',
    data: '26/12/2026',
    itens: [
      'Valor de banner/promoção não vira mais valor de corrida.',
      'Registro nasce no card e confirma no aceite, com cronômetro que acorda com a tela.',
    ],
  ),
  EntradaChangelog(
    codigo: 61,
    nome: '1.55.0',
    data: '26/12/2026',
    itens: [
      'Corridas agendadas: aceite vira compromisso visível e o ganho só confirma no embarque.',
      'Nova aba Corridas: agendamentos, conferir e feitas, uma por uma, com ajuste manual.',
    ],
  ),
  EntradaChangelog(
    codigo: 62,
    nome: '1.56.0',
    data: '26/12/2026',
    itens: [
      'Leitor novo: escreve tudo que a tela expõe e guarda os candidatos; o aceite escolhe o certo.',
      'Nome e endereço do passageiro nunca ficam gravados.',
    ],
  ),
  EntradaChangelog(
    codigo: 63,
    nome: '1.57.0',
    data: '26/12/2026',
    itens: [
      'Botão Enviar feedback: um toque manda o pacote de diagnóstico.',
      'Atualização baixa em segundo plano e continua mesmo trocando de app.',
    ],
  ),
  EntradaChangelog(
    codigo: 64,
    nome: '1.58.0',
    data: '26/12/2026',
    itens: [
      'Total do dia não vira mais valor de corrida; km contaminado não entra na conta.',
      'Leitura do card pela posição na tela, sem ler o app debaixo.',
    ],
  ),
  EntradaChangelog(
    codigo: 65,
    nome: '1.59.0',
    data: '26/12/2026',
    itens: [
      'Card que aparece rápido não cai mais no bloqueio de eventos repetidos.',
      'Feedback leva a última imagem coletada, só no seu toque.',
    ],
  ),
  EntradaChangelog(
    codigo: 66,
    nome: '1.60.0',
    data: '26/12/2026',
    itens: [
      'Cabeçalho de ganhos durante a corrida não vira mais card com total do dia.',
    ],
  ),
  EntradaChangelog(
    codigo: 67,
    nome: '1.61.0',
    data: '26/12/2026',
    itens: [
      'Card sem valor não rouba mais o lugar do card lido com valor.',
      'Taxa por minuto não vira corrida.',
    ],
  ),
  EntradaChangelog(
    codigo: 68,
    nome: '1.62.0',
    data: '26/12/2026',
    itens: [
      'Tela de campanha (Ganho Garantido) não fecha mais corrida.',
      'Corrida fecha pelo cronômetro quando a tela final não aparece, marcada para conferir.',
    ],
  ),
  EntradaChangelog(
    codigo: 69,
    nome: '1.63.0',
    data: '26/12/2026',
    itens: [
      'Leitor sem sinal avisa de verdade, com um toque para religar — nada de turno perdido em silêncio.',
      'Confirmar de uma vez todas as corridas com valor que estavam para conferir.',
    ],
  ),
  EntradaChangelog(
    codigo: 70,
    nome: '1.64.0',
    data: '26/12/2026',
    itens: [
      'Leitor reorganizado: cada oferta vira um retrato fechado no instante do card — valor, km e tempo congelados juntos, sem misturar com a tela seguinte.',
      'Um vigia leve só acorda a leitura pesada quando fareja card; o resto do tempo o app fica quieto e leve.',
      'Oferta e corrida em filas separadas: oferta recusada ou vencida não encosta mais na corrida aberta.',
      'Diagnóstico e feedback com marca da versão: cada registro diz em qual versão foi capturado, para feedback de uma versão não misturar com o de outra.',
      'Esta tela: ao atualizar, você vê uma única vez o que mudou. Depois fica em Conta > Atualização do app > O que mudou.',
    ],
  ),
  EntradaChangelog(
    codigo: 71,
    nome: '1.65.0',
    data: '26/12/2026',
    itens: [
      'Só diagnóstico: quando algo do leitor não entra, não casa ou não fecha, o feedback agora diz em qual camada foi, sem mudar nenhuma regra de leitura.',
      'O vigia do leitor guarda a linha do tempo das quedas e voltas, com o tamanho do buraco quando ele fica sem sinal.',
      'Capacidade do feedback triplicada para aguentar turno longo e dias acumulados; se algum teto estourar, o pacote declara o que caiu.',
    ],
  ),
  EntradaChangelog(
    codigo: 72,
    nome: '1.66.0',
    data: '27/12/2026',
    itens: [
      'Nenhuma corrida se perde em silêncio: o que o leitor capturou só sai da fila depois de gravado; se algo falhar no meio, volta para processar sem duplicar.',
      'Voltar ao app várias vezes seguidas não processa a mesma fila duas vezes ao mesmo tempo.',
      'Voz: valor com milhar agora sai certo — "lança 1.250,50" lança mil duzentos e cinquenta e cinquenta, não duzentos e cinquenta.',
      'Lista da 99: a parcela "por deslocamento" não é mais confundida com valor da corrida — o card nasce com o valor certo e o km.',
      'Card novo da lista não é mais pulado como se fosse o mesmo card de antes, principalmente depois de um aceite.',
    ],
  ),
  EntradaChangelog(
    codigo: 73,
    nome: '1.67.0',
    data: '27/12/2026',
    itens: [
      'Auditoria completa do leitor integrada: oferta casa com o aceite certo — mesmo aplicativo, categoria compatível e candidato com valor na frente; oferta já usada não registra segunda corrida.',
      'Card da Uber sem texto exposto é reconhecido pela estrutura e lido por foto; sem preço reconhecido, fica pendente sem inventar valor.',
      'Aceite repetido, evento atrasado e tela final antiga não duplicam nem reescrevem corrida já fechada.',
      'Backup e restauração mais seguros: importação retomável sem duplicar, backup incompleto é recusado e dado local recente não é sobrescrito.',
      'Diagnóstico bruto fora do backup do Android; cada falha do leitor continua classificada por camada no feedback.',
    ],
  ),
  EntradaChangelog(
    codigo: 74,
    nome: '1.68.0',
    data: '27/12/2026',
    itens: [
      'Mapa de bairros e horários: ranking por fluxo, R\$/km e R\$/h, rotas de embarque para destino e comparativo por aplicativo, com trava para amostra pequena e tempo estimado declarado.',
      'Exportar CSV das corridas para copiar ou enviar pelo WhatsApp, com valor confirmado separado do provisório, filtro de somente confirmadas e separador para Excel brasileiro.',
      'Bairro de embarque e destino editáveis no detalhe da corrida quando o leitor não capturou.',
      'Horário da corrida por instante exato em todo o app; telas e leitor reorganizados sem mudar regra de registro.',
      'Distribuição preparada em dois sabores: direta com atualização pelo app e loja sem instalador externo; assinatura de produção exigida em build de distribuição.',
    ],
  ),
  EntradaChangelog(
    codigo: 75,
    nome: '1.69.0',
    data: '28/12/2026',
    itens: [
      'Notificação da corrida mostra o valor e o km do card já coletado no aceite, sem trabalho duplicado e sem "valor ao encerrar"; sem card capturado, ela diz isso com honestidade. Uma notificação por corrida, encerramento silencioso.',
      'Corrida cancelada pelo passageiro não vira concluída: aceite novo no mesmo aplicativo muito antes do embarque cancela a anterior e tira do bruto, reversível. Na aba Corridas dá para excluir qualquer corrida, com o impacto no bruto e Desfazer.',
      'Relatórios por janela de verdade: Diário é hoje, Semanal é o seu ciclo de 6 dias + pagamento, Mensal e Anual são o mês e o ano correntes, com datas, médias e comparação equivalente.',
      'Só corrida fechada e sem conferir entra no dinheiro confirmado em parcial, meta, relatório, fechamento, mapa e CSV; rascunho e pendente ficam fora, como a aba Corridas já dizia.',
      'Bairro de embarque e destino tentam preencher sempre: o endereço completo da tela é usado no processo e descartado em seguida, gravando só bairro, cidade e UF (UF completada pela busca do Orçamento quando o card não traz).',
      'Detalhes: CSV no padrão Excel brasileiro com colunas de confirmado, mapa declarando atribuição integral aos dois bairros, valor fora da tela de bloqueio e edição de corrida manual sem duplicar.',
    ],
  ),
  EntradaChangelog(
    codigo: 76,
    nome: '1.70.0',
    data: '28/12/2026',
    itens: [
      'Aba Corridas com filtro de período: abre só no dia corrente; Ciclo, Mês e Tudo ampliam quando você quiser, com o período escrito na tela.',
      'Aviso de corrida excluída sai da tela sozinho depois de alguns segundos — Desfazer continua valendo enquanto ele está visível.',
      'Nada atrás da barra de navegação do Android: folhas, avisos e botões param acima das teclas voltar/início/visão geral em todas as telas.',
    ],
  ),
  EntradaChangelog(
    codigo: 77,
    nome: '1.71.0',
    data: '28/12/2026',
    itens: [
      'Validação atualizada: corrida fechada com valor do card e duração compatível confirma sozinha, sem precisar tocar em confirmar. Só divergência real continua em Conferir.',
      'Faltando 6 minutos para o fim previsto da corrida, a tela do celular liga uma vez para confirmar o tempo e se ainda está em corrida.',
      'No dia do pagamento, o resumo de horas rotula o ciclo como "Ciclo até ontem" — as corridas de hoje não somem, só não entram no ciclo já fechado.',
    ],
  ),
  EntradaChangelog(
    codigo: 78,
    nome: '1.72.0',
    data: '28/12/2026',
    itens: [
      'Feedback de outros motoristas: quem entra com Google envia de um toque para a caixa central, carimbado com nome, e-mail, versão e aparelho. Nada sai sem o toque de quem manda.',
      'Barra azul do bruto no cartão de hoje, abaixo da barra verde da meta.',
      'Campos de dinheiro e km formatam sozinhos enquanto digita: só números, o campo monta 1.234,56 e 61,6.',
      'Tocar em qualquer notificação do app abre a página inicial, não a configuração.',
    ],
  ),
  EntradaChangelog(
    codigo: 79,
    nome: '1.73.0',
    data: '28/12/2026',
    itens: [
      'Barra de hoje virou uma só: azul do bruto por baixo e verde do líquido sobrepondo, na mesma trilha. O azul que sobra à direita do verde é o gasto do dia.',
      'Revisão de urgência: km lançado à mão nunca mais é revertido pela soma automática das corridas.',
      'Cancelamento cedo fecha o buraco: aceite novo rápido sem card e retorno à espera antes do embarque viram corrida cancelada, fora do bruto e reversível.',
      'Contagem falada pela voz só conta corrida confirmada — cancelada, agendada e rascunho não entram.',
    ],
  ),
  EntradaChangelog(
    codigo: 80,
    nome: '1.74.0',
    data: '28/12/2026',
    itens: [
      'Primeira tela mais simples: você diz como paga o carro — aluguel por semana, financiamento por mês ou carro próprio — e digita só o número que conhece. O app converte sozinho.',
      'Carro próprio não tem custo fixo; manutenção semanal é opcional.',
      'Os números de exemplo já vêm preenchidos e avisados: se não souber, é só começar e mudar depois. Tema saiu da primeira tela e continua em Conta.',
    ],
  ),
  EntradaChangelog(
    codigo: 81,
    nome: '1.75.0',
    data: '28/12/2026',
    itens: [
      'Orçamento: busca de endereço agora pode ordenar pela sua região — toque em "Buscar perto de onde estou". Rua de outra cidade não vem mais na frente.',
      'Conta mais simples para o motorista comum; diagnóstico e depurador só aparecem para quem administra o app.',
      'Salvar não fecha o dia: a tela agora diz isso. Fechar continua separado, com o KM final, e dá pra editar depois.',
      'Monitoramento explicado na tela: se está ligado, se falta algum passo, sem depender da gaveta de notificações.',
      'Feedback enviado agora avisa na hora quem cuida do app.',
    ],
  ),
  EntradaChangelog(
    codigo: 82,
    nome: '1.76.0',
    data: '28/12/2026',
    itens: [
      'Se o Android estiver bloqueando a notificação do leitor, a Conta agora avisa em português claro e mostra o botão "Permitir notificação" — a corrida continua anotada do mesmo jeito, só o aviso na gaveta é que faltava.',
      'Card da Uber sem valor: o leitor agora insiste mais antes de desistir — coleta da 99 não bloqueia mais a da Uber e foto preta ganha segunda chance. Sem valor capturado, continua editável, nunca inventado.',
    ],
  ),
  EntradaChangelog(
    codigo: 83,
    nome: '1.77.0',
    data: '28/12/2026',
    itens: [
      'Se a leitura automática estiver desligada no Android, o app agora percebe e mostra um aviso com o passo a passo — um toque leva direto ao lugar certo nas configurações. Ligada e funcionando, nenhum aviso aparece.',
      'O aviso aparece uma vez ao abrir o app e dá pra dispensar em "Agora não" — ele não fica prendendo você. A tela principal continua mostrando o estado da leitura.',
    ],
  ),
  EntradaChangelog(
    codigo: 84,
    nome: '1.78.0',
    data: '29/12/2026',
    itens: [
      'Bolinha flutuante opcional na Conta: desligada por padrão, quem quer liga. Não bloqueia o toque fora dela.',
      'Semáforo de corridas opcional e configurável, com aviso de risco ao ligar. Desligado por padrão.',
      'O que precisa subir pra nuvem agora espera gravado no aparelho até confirmar — fechar o app no meio não perde a sincronização.',
      'Ícone com respiro e guia para quando o Android bloqueia a configuração de acessibilidade.',
    ],
  ),
  EntradaChangelog(
    codigo: 88,
    nome: '1.82.0',
    data: '30/12/2026',
    itens: [
      'Telas menores: Hoje, Corridas, Orçamento, Relatórios e Conta por último na barra de baixo, sempre visível.',
      'Orçamento com campo de número do local e aviso quando o ponto é aproximado. Custo do carro: aluguel por semana ou financiamento por mês.',
      'Relatórios somam apps e particular com o km do dia inteiro; R\$/km de apps não mistura km do particular.',
      'Leitor: bairro de embarque, paradas e destino melhor coletado, localização precisa opcional só com a leitura ativa guardando só o bairro, e desligar de verdade sem notificação e sem precisar religar a acessibilidade.',
    ],
  ),
  EntradaChangelog(
    codigo: 89,
    nome: '1.83.0',
    data: '30/12/2026',
    itens: [
      'Cores de volta à paleta anterior nas telas novas.',
      'Meta do dia com indicador claro: valor, progresso, quanto falta e botão Alterar meta.',
    ],
  ),
  EntradaChangelog(
    codigo: 90,
    nome: '1.84.0',
    data: '30/12/2026',
    itens: [
      'Leitor: quando a tela mostra parcela e total, vale o total rotulado da corrida.',
      'Enviar feedback agora manda tudo num botão só: diagnóstico, depurador de tela se estiver ligado e última imagem coletada se for recente.',
      'Reajuste maior que o card só confirma com excesso de tempo ou km provado; sem prova, fica para você confirmar.',
    ],
  ),
  EntradaChangelog(
    codigo: 91,
    nome: '1.85.0',
    data: '31/12/2026',
    itens: [
      'Leitor Uber: OCR complementar completa o card quando a árvore não expõe categoria, distâncias, tempos ou bairros, sem misturar capturas.',
      'Total do dia não vira valor da corrida; valor absurdo para o km/tempo fica para conferir, fora do bruto.',
      'Aceite repetido, taxa de cancelamento repetida e histórico não duplicam nem cancelam corrida aberta.',
      'Corrida agendada vira corrida no embarque; andamento em lote separado atualiza o relógio da corrida aberta.',
    ],
  ),
  EntradaChangelog(
    codigo: 92,
    nome: '1.86.0',
    data: '31/12/2026',
    itens: [
      'Leitor: corrida que nasceu só com o trecho de embarque funde com o card confirmado minutos depois, sem duplicar registro.',
      'Valor lido tarde pelo OCR completa a corrida certa pelo captureId, sem sobrescrever valor divergente.',
    ],
  ),
  EntradaChangelog(
    codigo: 93,
    nome: '1.87.0',
    data: '31/12/2026',
    itens: [
      'Motor de leitura novo: Uber e 99 lidos separados, card na tela sempre coletado, aceite repetido não cancela nem duplica, corrida confirmada não volta para confirmação.',
      'Valor do card ancorado: R\$/km e taxa de espera não viram valor da corrida; total do dia também não.',
      'Diagnóstico invisível: um botão só de enviar feedback, coleta de telas sempre ativa no aparelho e logs apagados 10 segundos depois do envio.',
      'Orçamento: favoritos e recentes — salve lugares pelo nome (ex.: Henkel Jundiaí) e ache na busca de início ou destino sem internet.',
    ],
  ),
];

/// Decide o que mostrar na abertura.
///
/// - [ultimoVisto] = maior versionCode cujo changelog já foi
///   visto (0/null = nunca). Mostra as entradas em
///   (ultimoVisto, codigoAtual], em ordem, cada uma
///   etiquetada — salto de versão acumula sem misturar.
/// - Instalação nova (sem versão anterior conhecida): não
///   despeja histórico; devolve vazio e quem chama marca a
///   versão atual como vista em silêncio. O onboarding cuida
///   da primeira abertura.
List<EntradaChangelog> changelogParaMostrar({
  required int codigoAtual,
  required int? ultimoVisto,
  required bool instalacaoNova,
}) {
  if (codigoAtual <= 0) return const [];
  if (instalacaoNova || ultimoVisto == null || ultimoVisto <= 0) {
    return const [];
  }
  if (ultimoVisto >= codigoAtual) return const [];
  return historicoChangelog
      .where((e) => e.codigo > ultimoVisto && e.codigo <= codigoAtual)
      .toList();
}

/// Entradas para consulta sob demanda (Conta > O que mudou):
/// da mais nova para a mais antiga, só até a instalada.
List<EntradaChangelog> changelogParaConsulta(int codigoAtual) =>
    historicoChangelog.where((e) => e.codigo <= codigoAtual).toList()
      ..sort((a, b) => b.codigo.compareTo(a.codigo));
