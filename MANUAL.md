# Controle — Manual único

**Última revisão:** 31 de dezembro de 2026
**Versão de referência:** v84 (1.78.0, versionCode 84, em preparação — não publicada; publicada segue a v82), bolinha flutuante e semáforo opcionais desligados por padrão (semáforo com aviso de risco de banimento, módulo removível), outbox durável de sincronização, migração de contas com dono local (A-02), comparador Golden tolerante, ícone na zona segura, guia de configurações restritas; auditoria fresca 29/12 com 6 Imediatos corrigidos antes da publicação (depurador opt-in desligado, hints no formato final, paridade Dart/Java do semáforo, documentação, botão Liberar no Android da bolinha, limiares travados sem custo configurado). Anterior: v83 (1.77.0, versionCode 83), detecção + guia da acessibilidade (Marcus 28/12 17:57–17:58, Paulo com dificuldade de ligar): sem botão grande permanente — acessibilidade desativada ou ligada sem sinal abre popup uma vez por abertura, dispensável ("Agora não"), linguagem de motorista (o que desligado, pra que serve, passo a passo com o nome exato "Controle Diário — registro de corrida"), um toque ("Ligar agora"/"Religar agora") abre o lugar certo no Android via cadeia nativa com dono único (detalhes do serviço se o aparelho tiver → lista com destaque → lista simples; mesma rota na ação Religar da notificação); ligado e conectado não vê nada; monitoramento desligado por escolha não gera popup; indicador da tela principal ganha botão Ligar/Religar só no estado que pede ação e recarrega ao voltar das configurações. Guia antigo só-pós-atualização substituído pela detecção. Limitação: deep link varia por fabricante/Android — prova é o aparelho do Paulo. Anterior: v82 (1.76.0, versionCode 82), notificação bloqueada deixa de ser silêncio (pode-postar real: grant + notificações do app + canal leitor_ativo; Conta avisa em linguagem de motorista com botão "Permitir notificação" que pede e, se negada de vez, abre as configurações de notificação; alerta da seção Leitura acende; recarga ao voltar das configurações), card Uber sem valor: `maiorValor` nativo alinhado ao parser Dart ("ganhos do dia/total do dia/última viagem…" não bloqueiam mais o OCR) + log dos portões pré-OCR (fase/farejo) pra provar a próxima; feedback id2 (17:32) provou a camada: valor na árvore 0, OCR Uber 1× (captura-preta 16:55) contra 127 disparos/93 com valor no total, ENT Uber throttle-sem-sinal-forte 112, teto-coletas 34, arvore-vazia 18 — correção pré-OCR: teto de coletas e rechecagem por pacote (99 não consome a vaga da Uber), farejo "aceitar …" genérico (menos dinheiro) e valor+categoria furam throttle, arvore-vazia de evento real recheca em 450 ms sem loop, captura-preta ganha segunda foto em 700 ms, revisão de Imediato da auditoria v81 (Imediatos já corrigidos na v81; Próximo ciclo: teto de 200 MB no stream do download do updater nos dois caminhos; Fila: senha limpa após ação de conta; resto listado com motivo no relatório da v82). Anterior: v81 (1.75.0, versionCode 81), níveis de acesso 3/2/1 (debug só Marcus, promoção no console, trava anti-autopromoção), aviso leve de feedback no Firestore pra vigia de 30 min, orçamento global pela localização do motorista (sem viés fixo de cidade — bug Manaus), Conta enxuta por nível, monitoramento em linguagem de motorista, salvar-não-fecha explícito, auditoria completa segurança/conta/feedback. Anterior: v80 (1.74.0, versionCode 80), onboarding simplificado após o primeiro testador (Paulo) travar na primeira tela — tipo de custo do carro (aluguel/semana, financiamento/mês convertido por 52/12, carro próprio sem custo fixo), exemplo preenchido e rotulado, balão de uma linha, tema fora da primeira tela; princípio permanente de primeira tela legível registrado no checklist operacional (28/12 13:01); conferência 13:19 contra a leitura completa do Paulo: separação visual "Configurar uma vez" × "Lançar todo dia" (diário na aba Lançamentos), período no nome de cada campo (preço do litro ≠ gasto do dia), padrão Paulo registrado no checklist §7. Sobre barra única e revisão de Imediato da v79. A v72 (1.66.0) foi construída e segurada, nunca publicada; a v73 a sucede com a auditoria completa integrada.
**Responsável pelo produto:** Marcus
**Regra de manutenção:** este é o **único documento mestre** do projeto. Ele é revisado a cada versão publicada — o que entrou, saiu ou mudou entra no histórico e nas seções afetadas, na mesma rodada da publicação. README.md é só a porta de entrada; os antigos DOCUMENTACAO.md, AUDITORIA_LEITOR_V72.md, PLANO_MESTRE_AUDITORIA_V72.md, REGRAS-DESENVOLVIMENTO.md e LOGS-RESUMO.md viraram ponteiros para cá. Não crie manual paralelo: atualize este.

> **Motores de leitura (V1/V2/V3) e histórico de feedback:** índice, comparação e tabela versão→motor em [docs/motores/README.md](docs/motores/README.md) — recorte do manual para agentes identificarem o motor em uso e compararem feedback × motor; não é manual paralelo.

> Convenção de leitura: fato confirmado, decisão do Marcus e plano ainda não construído são coisas diferentes e estão marcados como tal. Número sem fonte não entra como fato. Concluído, parcial e pendente são distinguidos; nada é marcado 100% com limitação relevante aberta.

> **v93 (1.87.0, versionCode 93, 31/12/2026; prova de rua pendente declarada) — motor novo + favoritos:** desenho aprovado pelo Marcus com prova visual do pacote feedback 13 aberto (OCR não rodava na janela do card; imagem guardada era de outra corrida) e feedback 14 (confirmada voltando pra confirmação). Dois olhos (Uber/99 vocabulário e estado separados) + cérebro único de dinheiro; captureId desde o nascimento amarrando árvore/OCR/imagem/aceite; coleta obrigatória com card na tela, sem sniff bloqueando; OCR ancorado (R$/km e espera nunca valor, total do dia nunca valor, formatos R$36,18 sem espaço e 21.12 km com ponto); aceite confirma nunca cria, toast puro repetido não cancela, radar não envenena exclusiva, reserva cancelada mata a única agendada, confirmada é estado final; OCR sem discriminador vira candidato conferir em vez de descarte; gates reagendam recaptura, estado por pacote, foto revalida a tela. Diagnóstico invisível (decisões 13:06–13:11): sem tela verbosa/botões de log/toggle, coleta de telas obrigatória sempre ativa local, um pacote automático no envio, logs zerados 10 s depois (falha não zera), Conta com estado em 1 linha + botão. Orçamento: favoritos nome+endereço encontráveis na busca início/destino sem rede + recentes (últimos 10), por motorista, local no aparelho. IA descartada pelo Marcus (13:49). Google busca profunda fora (decisão futura). Limitações: CI não prova rua; instalação Marcus/Harley/testers e prova ≥30 corridas/≥3 dias/≥95%/zero duplicadas/nomes abertas.
>
> **v92 (1.86.0, versionCode 92, publicada em 31/12/2026; prova de rua pendente declarada) — correção feedback 13:** fragmento só-embarque sem valor funde com card confirmado minutos depois (mesmo app, bairro de embarque igual, kmIda igual ±0,2, sem conflito categoria/destino, janela ≤10 min, guardas anti-encadeada), retrato aplicado no fragmento mantendo `inicioMs`; OCR tardio do mesmo `captureId` completa valor 0 e fecha pendente-valor sem duplicar/sobrescrever divergente; encerrada com valor prefere registro com destino/km de viagem ao fragmento; andamento sem card completa kmDestino/destino do fragmento sob guardas estreitas (categoria igual, única aberta, ≤45 min, nunca valor). Regressões T13-1..5 em entrada bruta. Limitações: pacote do feedback não aberto, OCR real/rua não provados, card sem par de embarque (kmIda ausente) não funde. Favoritos+recentes do Orçamento seguem na fila, fora desta correção.
>
> **v91 (1.85.0, versionCode 91, publicada em 31/12/2026; prova de rua pendente declarada):** fusão das frentes `fix/v90-integridade-casamento-20261230` (reauditoria 2: exclusiva por conjunção selo+CTA+valor+tempo/km, andamento sem identidade não confirma dinheiro, promoção agendada sem tempo-como-identidade, tombstones vivos nunca podados pelo teto, notificação só consome decisão Dart, cards segmentados, retroativo exige ≥2 evidências, plausibilidade valor×km/tempo em toda fonte — caso Harley R$ 370,51) e `fix/uber-card-captura-aceite-20261230` (OCR complementar Uber mesma captura, OCR tardio completa corrida pelo captureId, 11 furos da auditoria Claude com regressões: aviso de aceite, agendada, andamento entre lotes, total do dia, card recusado, aceite repetido, histórico, taxa duplicada, valor absurdo, milhar pt-BR). Reconciliação do maestro: andamento sem identidade com uma única corrida aberta do app atualiza só o relógio (`atualizadaMs`), nunca dinheiro/card; com card pendente interveniente, não toca. Limitações: CI/suíte não provam aparelho/rua; OCR real Uber/99, notificação com app fechado e card real seguem sem prova de rua (critério ≥30 corridas/≥3 dias/≥95%/zero duplicadas/nomes continua aberto).
>
> **v90 (1.84.0, versionCode 90, publicada em 30/12/2026; prova Android real/rua pendente declarada):** feedback id 5 (total rotulado vence parcela no card e na seção final; tempo final `20min40s` lido; excesso de km/tempo provado contra o card confirma reajuste, seção forte sozinha não confirma — Marcus 30/12 12:06); bairro destino não aceita palavra temporal ("Hoje, mais tarde"); **feedback num botão só** (Marcus 30/12 13:43): Enviar feedback manda diagnóstico mascarado + log do depurador quando ligado + última imagem OCR recente reduzida em base64 para a caixa central, dentro do limite de texto de 200.000 da RLS (pacote mira 195.000; depurador truncado pela cauda com declaração, imagem que não couber é declarada fora, nunca cortada; imagem local apaga só após envio confirmado). v89 publicada em 30/12: paleta anterior, meta com indicador, Conta por último na barra inferior.
>
> **v89 (1.83.0, versionCode 89):** paleta anterior restaurada nas 5 telas e meta do dia com indicador (valor, progresso, quanto falta, Alterar meta). v88 publicada em 30/12 com: 5 abas Hoje/Corridas/Orçamento/Relatórios/Conta, orçamento com número, custo aluguel/semana ou financiamento/mês sem carro próprio, relatórios apps+particular, bairro/localização precisa opt-in, desligar total sem notificação. Base main v85; aparelho do Marcus em v87 sem fonte no repo — versão final maior para não colidir.

## Índice

1. [O produto](#1-o-produto)
2. [O leitor de corridas](#2-o-leitor-de-corridas)
3. [Estado atual e prova de rua](#3-estado-atual-e-prova-de-rua)
4. [Orçamento (viagem particular)](#4-orçamento-viagem-particular)
5. [Visual, temas, Adaptações, voz e atualização](#5-visual-temas-adaptações-voz-e-atualização)
6. [Comercial (plano, ainda não construído)](#6-comercial-plano-fechado-em-24122026--ainda-não-construído)
7. [Google Play Store (preparação)](#7-google-play-store-preparação)
8. [Pendências e decisões abertas](#8-pendências-e-decisões-abertas)
9. [Build, publicação, backup e rollback](#9-build-publicação-backup-e-rollback)
10. [Histórico de versões (v1–v83)](#10-histórico-de-versões-v1v83)
11. [Regras oficiais de desenvolvimento](#11-regras-oficiais-de-desenvolvimento)
12. [Apêndice A — Auditoria do leitor v72 (histórico completo)](#apêndice-a--auditoria-do-leitor-v72-histórico-completo)
13. [Apêndice B — Plano mestre da auditoria v72 (histórico)](#apêndice-b--plano-mestre-da-auditoria-v72-histórico)
14. [Apêndice C — Resumo sanitizado de logs](#apêndice-c--resumo-sanitizado-de-logs)
15. [Apêndice D — Notas detalhadas de versões antigas (README histórico)](#apêndice-d--notas-detalhadas-de-versões-antigas-readme-histórico)
16. [Fontes](#fontes)

---


## 1. O produto

### 1.1 O que é

O **Controle** é um aplicativo Android de controle financeiro para motoristas de aplicativo (Uber, 99 e particular). Ele registra ganhos, despesas, km e corridas; calcula líquido, R$/km, meta do dia e ponto de equilíbrio da semana; orça viagem particular com rota, pedágio e preço rotulado; e lê automaticamente as corridas aceitas na tela da Uber/99, sem o motorista digitar nada durante o turno.

Começou como controle financeiro web (PWA) em dezembro de 2026 e virou app Flutter nativo (`~/workspace/controle-app-flutter/`, pacote atual `br.com.marcusaben.controle`), local-first com espelho no Firestore (projeto `controle-app-base`). A intenção desde o início é produto multiusuário, não ferramenta pessoal: nas palavras do Marcus, "não será só eu a usar então ele precisa conseguir fazer os cálculos para diversos motoristas".

### 1.2 Para quem

Motorista de aplicativo brasileiro que trabalha com carro próprio ou locado, em um ou mais apps, e hoje controla o dinheiro de cabeça, em planilha ou não controla. O usuário de referência é o próprio Marcus: Uber/99 na região de Campinas, carro locado com pagamento semanal, meta diária, corridas particulares ocasionais.

### 1.3 A tese

Nas palavras do Marcus (24/12/2026): *"O motorista precisa usar e ver a comodidade. Controle é necessário e uma ferramenta assim pra facilitar, vai se tornar vital."* O período de teste existe para o motorista sentir a comodidade — corrida anotada sozinha, número fechando sem digitar — a ponto de o app virar parte do turno. Ele também vê o projeto como possível plano de aposentadoria ("Vai que estamos construindo meu plano de aposentadoria"), o que coloca o padrão de qualidade em nível de produto vendável, não de protótipo.

### 1.4 Adaptável por motorista (regra de desenho)

Nenhum cálculo pode fechar só com os números do Marcus. Cada motorista configura os próprios valores, e os números que vêm de fábrica são exemplos rotulados como exemplo (desde a v53, pular o onboarding sem preencher mostra aviso "Configuração de exemplo" até salvar valores próprios):

- custo do carro por semana e km por semana (derivam o custo/km do carro);
- consumo (km/l) e preço do combustível (derivam o custo/km de combustível);
- valor ideal por minuto (usado no Orçamento);
- dia de pagamento semanal e ciclo de equilíbrio (6 dias de trabalho + 1 de pagamento; para o Marcus, terça é o dia 1 e segunda é o pagamento do carro locado);
- meta líquida diária;
- tema visual, Adaptações (§5.2) e interruptores (monitoramento, leitura do card pela tela, atualização automática, lembrete, voz).

Exemplo de derivação, com os valores de exemplo: R$ 935/semana ÷ 1.500 km = R$ 0,62/km de carro; R$ 3,70/l ÷ 10 km/l = R$ 0,37/km de combustível; custo total configurado R$ 0,99/km. É conta dos valores configurados, não número fixo no código.

Vazamentos conhecidos de adaptabilidade (registrados, ainda não corrigidos): a busca de endereços tem viés geográfico para Campinas e a base de pedágios é regional (§4.4); o nome do pacote carrega o nome do Marcus (§7.4).

### 1.5 O que o app faz hoje (resumo)

- **Lançamentos:** dia com km rodado, ganhos (Apps Uber/99; Particular/bônus), despesas (combustível, alimentação, outras), histórico editável, exportação em texto.
- **Relatórios:** por período (dia/semana/mês/ano), líquido, R$/km (só apps e com particular, rotulados), comparação de semanas, melhor dia da semana, gráficos (§5.3) e compartilhamento em imagem ou texto.
- **Equilíbrio semanal:** quanto falta no ciclo de 6 dias para cobrir carro + combustível, com período e contagem para o dia de pagamento.
- **Orçamento:** preço de viagem particular com rota, pedágio ida e volta e composição rotulada (§4).
- **Leitor de corridas:** registro automático a partir do card da oferta (§2).
- **Dirigindo/voz:** lançamento e consulta por voz local em pt-BR, copiloto financeiro local (§5.4).
- **Conta:** login opcional (anônimo por instalação, vinculável a e-mail/senha ou Google sem perder dados), backup exportar/importar, atualização do app, seções expansíveis (v57).

Métricas honestas são regra: margem, custo/km e R$/km só sobre dias completos com km; dia sem km fica separado, nunca vira R$ 0,00/km; projeção de sobra só com pelo menos 3 dias do ciclo. Histórico retroativo importado foi removido a pedido do Marcus (v30/v31) e não volta: o total verificado jul–dez/2026 (R$ 39.298,99) fica fora do app.

---

## 2. O leitor de corridas

O leitor é a peça central do produto e também a de maior risco (técnico e de loja). Esta seção registra o desenho vigente, fechado com o Marcus em 24–26/12/2026.

### 2.1 Princípio: o registro nasce no card

Valor, km e tempo de uma corrida vêm **no primeiro card** da oferta (correção do Marcus, 24/12: "Sabe que o valor e todas as informações vem no primeiro card, né?"). O desenho vigente, fechado em 26/12:

1. O card da oferta — **exclusiva** (Uber azul / 99 individual), **Radar de Viagens** da Uber (card cinza, botão "Selecionar") ou **lista** da 99 (botão "Escolher") — é capturado como **candidato**: valor, km (ida ao passageiro + destino), tempo estimado total e categoria.
2. **Só o aceite confirma.** Card sozinho nunca vira corrida. Oferta recusada ou expirada é descartada. "Selecionar" no Radar e "Escolher" na lista **não são aceite** — só viram corrida quando o aceite/fase seguinte chega.
3. No aceite, a corrida nasce registrada com os dados do card, marcada para conferência quando o valor veio de leitura de tela. **Uma única notificação** "Corrida anotada" por corrida, visível por cima da Uber/99 (heads-up, corpo em cor oposta ao tema, some sozinha).
4. O andamento é só confirmação silenciosa — não é fonte principal de dados, não renotifica e não exige tela ligada o turno inteiro (§2.2).
5. A tela final ("Você ganhou" / "Última viagem") confirma o valor real quando aparece e vence qualquer valor provisório divergente. Nunca são capturados como ganho "Dinheiro recebido" ou "Pago pelo passageiro" (são valores do passageiro, não do motorista), nem tendências de preço dinâmico (+R$ 1/+R$ 2), nem total do dia, nem banner de promoção (o "R$ 96 garantidos" da 99 já contaminou leitura e foi excluído na v60).

### 2.2 Cronômetro + acorda com a tela (desenho de 26/12)

O Marcus recusou o modelo de vigiar o andamento o tempo todo com a tela ligada. O desenho fechado por ele em 26/12 ("Fecha assim: cronômetro + acorda com a tela"):

- **Cronômetro da ida:** tempo estimado até o passageiro menos ~30 segundos; aí o leitor observa a tela para pegar o embarque/início da corrida.
- **Cronômetro da corrida:** tempo estimado até o destino; a observação reabre numa **janela de 10–12 minutos antes do fim previsto**, porque Uber/99 mandam oferta encadeada faltando ~5 minutos para o desembarque — e às vezes faltando 10, por isso a janela é larga, não fixa em 7.
- **Acorda com a tela:** fora das janelas, o leitor não processa andamento nem notifica; quando a tela liga (o motorista ligou para ver uma oferta), ele volta a observar junto.
- **Deslogar no fim:** o Marcus se desloga da Uber perto do fim da corrida para não receber oferta encadeada e proteger a taxa de aceitação (na 99 isso não é problema). O leitor convive com ele offline no fim: fecha pelo cronômetro e pelo valor final quando aparecer, sem exigir oferta encadeada.
- **Limite honesto:** serviço de acessibilidade não "dorme" de verdade no Android. A economia real é não processar nem notificar fora das janelas; não se promete hibernação total.

### 2.3 Como o card é lido (árvore primeiro, OCR com travas)

- **Leitura passiva, somente leitura.** O serviço de acessibilidade nunca toca, clica, aceita, recusa ou rola a tela da Uber/99. Aceite automático é proibido pelo desenho (e pelos termos das plataformas).
- **Arquitetura de escrita contínua (Marcus, 26/12 09:29):** *"Mais leve do que fotografar, é escrever tudo que está ali e a que for aceita é só pegar os dados úteis."* O leitor registra/escreve continuamente tudo que a árvore expõe das telas Uber/99, sem máscara no processo e **sem portão de fase** (tela com valor + tempo/km é candidato guardado mesmo sem botão/palavra conhecida; escrita amostrada para continuar leve). Quando uma é aceita, extraem-se os dados úteis dela e descarta-se o sensível; candidato não aceito expira sem virar corrida.
- **Screenshot + OCR só onde a árvore vem vazia de dados do card** (lista/exclusiva 99 desenhadas, Radar desenhado). Árvore com valor nunca fotografa. A lista da 99 e o card do Radar são desenhados na tela sem texto exposto (provado em dump: janela com 18 nós e 0 textos), então o valor só existe como imagem. A captura usa `AccessibilityService.takeScreenshot()` (Android 11+), com as travas aprovadas pelo Marcus em 24/12 ("Então manda vê."):
  - variantes de contraste/ampliação descartadas após a leitura; **última imagem coletada** fica só local e temporária (até 30 min) para o botão de feedback do motorista (v65, decisão dele em 26/12 11:33, confirmada sabendo do sensível): anexada ao pacote ao apertar o botão, sem prévia, apagada após montar o envio ou ao expirar — nunca nuvem/banco sem o toque dele;
  - **nunca salva, nunca enviada, nunca registrada em log** — o que sai da captura é só o texto reconhecido, e o log guarda apenas a *forma* mascarada do que foi lido (nº de blocos, parcial monetário sim/não), sem texto da tela;
  - OCR no aparelho (ML Kit embutido, offline); nenhum dado do card sai do celular;
  - divulgação em português claro na tela Conta e interruptor "Ler valor do card pela tela" (ligado por padrão, desligável);
  - plausibilidade antes de aceitar: valor, R$/km, km e tempo fora de faixa plausível viram pendente editável — **o app nunca inventa valor**.
- **Mapa de cards (v62, referência visual do Instagram em `hidden_files/referencia-cards-instagram-2026-12-26.md`):** o card é folha ancorada no rodapé, ~metade inferior da tela. Uber exclusiva: selo de categoria + selo "Exclusivo", valor enorme à esquerda ("R$ 38,50"), "R$4,28/km aprox." embaixo, tempo/km com **ponto decimal** ("6 min (2.5 km)"), botão **"Aceitar"** de largura total (recusa é o X). Radar: mesmo desenho sem selo Exclusivo, botão **"Selecionar"**. 99 exclusiva: card escuro, valor gigante branco no centro **sem espaço** ("R$54,89"), "R$2,20 **por km**", tempo/km colado ("5Min (2,5km)") e **sem botão Aceitar** — tocar em qualquer lugar do cartão aceita (oficial 99), recusar é o X; exigir botão aqui repete o erro histórico do "Aceitar+Recusar". Lista 99: itens com "Escolher", desenhada sem texto de acessibilidade. Reserva Uber: "Aceitar • R$ X" no rodapé; notificação real de agendamento (rua 26/12 08:31) é "nova solicitação de agendamento" com valor + data/hora + "Ver viagem" — candidato agendada, "Ver viagem" não é aceite. **Botão classifica o tipo** (Aceitar = exclusiva, Selecionar = Radar, Escolher = lista, sem botão + "por km" = exclusiva 99); cor sozinha não classifica. Contagem regressiva (preenchimento do botão Uber / barra amarela 99) fica fora da assinatura de aparição.
- **Foto pelo mapa (v62):** captura da **metade inferior inteira** (valor no topo do card + botão discriminador no rodapé; bounds tela-cheia não é recorte, bounds de container entra em união com a metade inferior), depois **faixa do valor ampliada** (Uber à esquerda, 99 no centro) sem inverter e invertida com contraste — duas polaridades nos dois apps, tema claro e escuro. Decimal solto com parcial monetário ou R$/km vizinho não precisa ser a maior fonte da foto. Lista com vários valores: cada um é candidato, o primeiro é provisório conferir. Log de forma registra recorte usado (% da tela) e variante vencedora/perdedora, sem texto da tela.
- Valor lido da tela nasce marcado **"valor lido da tela — conferir"** e fica fora do bruto confirmado até confirmação (aceite do valor final, tela de encerramento ou confirmação manual do motorista).
- **Interruptor de monitoramento desligado = zero leitura**: nenhuma tela é lida, capturada ou anotada.

### 2.4 Sem máscara no processo, descarte depois (Marcus, 26/12 09:22)

Desenho fechado pelo Marcus: *"sem máscara no processo, descarta o sensível depois"*. O pipeline interno enxerga a **tela inteira sem mascarar antes de classificar/extrair** — máscara antes da leitura já comeu linha composta e valor real mais de uma vez (filtro anti-endereço no card de 07:53, valor degradado do OCR, "hoje" na Última viagem). Extrai-se só o útil: valor, km, tempo, categoria, bairro/cidade/UF e fase. **Nome do passageiro e endereço completo são descartados logo após o uso e nunca gravados** — nem em registro, nem em log compartilhado, nem em banco, nem em nuvem. A **máscara vira regra de armazenamento/saída** (fila, log, registro, compartilhamento), não de leitura. **Nota e selos do passageiro** (★, quantidade de viagens, Verificado) são só **chave de comparação candidato × aceite** (junto com tempo/distância/categoria/valor), para o sistema saber qual corrida foi escolhida — não identificam, não são exibidos nem guardados: descartados após o casamento, fora de registro/log/banco/nuvem (Marcus, 26/12 09:32). Assinatura de aparição é hash, para texto bruto não ficar retido em memória do serviço.

- **Nome do passageiro: nunca gravado.** Pode aparecer na tela lida em memória; morre na extração.
- **Endereço completo: nunca gravado.** Só bairro/cidade/UF extraídos e validados.
- O registro permanente guarda: app (Uber/99), categoria, valor, km, tempo, R$/km, paradas, início/fim/duração, bairro/cidade/UF de destino quando validado.
- **Depurador de tela temporário:** dump completo de telas, só local no aparelho, nunca banco/nuvem/backup, com expiração (48h) e teto; autorizado pelo Marcus para diagnóstico e **removido quando o leitor estiver provado** (e obrigatoriamente fora da versão de loja, §7.3). Desde a v59: 300 telas úteis, repetição colapsada com contador, prioridade garantida para oferta/aceite/embarque/fim, resumo de cobertura por fase.

### 2.5 Casos que o desenho trata explicitamente

- **Corrida encadeada:** aceitar a próxima ainda com passageiro não funde registros — a anterior fecha (marcada pendente/reajuste se o valor final não foi visto) e a nova nasce separada. Vale para Uber e 99, com ou sem toast de aceite visível.
- **Reajuste:** corrida que dura muito mais (ou menos) que o estimado, ou encadeada sem valor final visto, fica marcada **"reajuste a confirmar"**, provisória e fora do bruto/km confirmado, editável. Confirmar — mesmo com o mesmo valor — desmarca e inclui.
- **Área de corridas (Marcus, 26/12 08:34 — "Deixe uma área de corridas pra vê um por um e se precisar, o motorista ajusta"):** aba dedicada **Corridas**, fora da Conta, com **Agendamentos**, **Conferir** e **Feitas**, uma a uma. Cada corrida abre com valor/km/tempo/categoria/bairros/horário; o motorista ajusta valor, km e tempo na mão e **Salvar e confirmar** desmarca conferir/reajuste e recalcula o dia pela diferença. Agendamento futuro é ajustável e cancelável ali também. Desde a v69, a seção **Conferir** abre com o total fora do bruto e o botão **Confirmar todas com valor** (confirma em massa, como estão, só as que já têm valor capturado, com total/km mostrados antes; sem valor continua pendente editável uma a uma — valor nunca é inventado).
- **Valor pendente é estado normal**, não erro: aparece no dia como pendente aguardando valor, nunca some da consolidação e nunca entra no bruto como se fosse confirmado.
- **Uber e 99 online ao mesmo tempo:** fases separadas por app; um não fecha, funde nem duplica o registro do outro.
- **Valor anunciado é o esperado (Marcus, 26/12 08:33):** "O valor anunciado geralmente é o mesmo valor que recebe. Só aumenta se tempo ou km exceder o anunciado e nem sempre o ajuste acontece." Final igual ao card confirma sem desconfiança; final **maior** que o anunciado sem excedente comprovado de tempo/km é **reajuste a confirmar** (fora do bruto até confirmar); com excedente comprovado, o aumento se explica e confirma. Valor do card não é chute fraco. Exceção: valor lido por OCR pode ser leitura parcial — final maior aí confirma a leitura.
- **Plausibilidade cruzada na hora do card:** valor de OCR que produz R$/km absurdo, ou o mesmo valor repetido entre apps, não consolida sem confirmação (v60, após leitura parcial real de R$ 6,39 contra valor real de R$ 13,39 em 26/12).

### 2.6 Critério de prova de rua (o leitor só está "pronto" quando...)

Registrado em 24/12 e vigente: **pelo menos 30 corridas em pelo menos 3 dias, pelo menos 95% com início/fim/valor, zero duplicadas, zero nomes de passageiro, serviço vivo após reinício/atualização.** Teste local, fixture ou tela simulada não prova o leitor — só o aparelho do Marcus em turno real. Até esse critério fechar, toda comunicação sobre o leitor diz "não provado" e a cobrança/códigos da fase comercial não começam (§6.1).

Estado em 26/12: aceite, embarque, andamento e encerramento da Uber fecham na sequência certa; segunda corrida da 99 separada após a v59; a v60 atacou valor parcial/falso, banner de promoção e consolidação do dia; o dump das 08:25 mostrou card real em nó único ("R$ 37,08, 16.6 km Comfort") comido pelo filtro anti-endereço, "Encontro com [nome]" fora do vocabulário e valor final não aplicado — a v61 corrige os três, a assinatura da lista 99 e a amostragem do depurador; a v62, norteada pelo mapa de cards do Instagram e pelo dump das 09:14, trata o agendamento real, a 99 exclusiva sem botão e a foto pela metade inferior/faixa do valor. **Leitor ainda não provado pelo critério acima.**

### 2.7 Risco de termos das plataformas

Leitura passiva sem clicar/aceitar/manipular não é aceite automático e não é nomeada nos termos da Uber Brasil (seções 2.2/3.2, leitura do Marcus registrada em 23/12), mas a cláusula genérica de desativação mantém o risco **baixo, não zero**. Apps semelhantes leem o card do mesmo jeito (pesquisa de 24/12 em `hidden_files/como-outros-apps-leem-card-99-2026-12-24.md`: captura via acessibilidade + OCR no aparelho é o caminho declarado por GigU/DSW). O desenho nunca cruza para manipulação: sem toque, sem aceite/recusa automática, sem sobrecarga.


---

### 2.8 Separação oferta × ciclo (v70, Marcus 26/12 20:10)

Desenho aprovado após estudo de mercado: separar com rigor **o instante da oferta** do **ciclo da corrida**, onde os defeitos de classificação/entrega/casamento nasciam misturados.

1. **Retrato fechado da oferta** — quando o card aparece, valor, km por pernas, tempo, categoria, nota/selos (só chave de casamento, descartada depois), tipo (exclusiva/radar/lista/agendada), app, hora e proveniência (árvore/OCR) congelam num pacote imutável e efêmero. Campo de tela posterior não altera o retrato; leitura nova é retrato novo coexistindo. O casamento escolhe **um retrato inteiro** — nunca mistura campos de telas diferentes.
2. **Detector barato e isolado** — vigia leve e testável (Dart e Java, mesmo vocabulário) que só fareja: oferta provável ou ciclo forte acorda a leitura pesada (árvore completa/foto+OCR); sem farejo, ela dorme. Sinal forte (aceite/embarque/fechamento) sempre fura throttle — as lições da v65/v66 valem. Valor solto (total do dia) não acorda sozinho; tempo+distância juntos acordam o ciclo e o parser decide.
3. **Duas filas, dois relógios** — oferta vive segundos e é descartável (expira em 30 min sem tocar corrida aberta; agendada tem relógio próprio); ciclo vive minutos/horas. Contador de ofertas conta **retratos** (aparições), fonte única. Drenagem na ordem global: separação nunca reordena a ponto de aceite passar na frente do retrato.

Invariantes mantidos: somente leitura, sem overlay sobre o card, sem permissão nova, nome/endereço nunca persistem, Radar "Selecionar" e 99 "Escolher" nunca registram sozinhos, registro nasce no card e confirma no aceite, regra do valor anunciado, agendada só confirma ganho no embarque, cronômetro + acorda com a tela, uma notificação por corrida, app leve sem roubar toque.

### 2.9 Marca d'água de versão nos diagnósticos (v70, Marcus 26/12 20:12)

Cada evento/contador/snapshot carrega a versão (versionName+versionCode) vigente **no momento da captura**, não só a do envio. Buffer que atravessa atualização sai separado/etiquetado por versão de origem, com seção própria por versão no pacote de feedback; linha/snapshot sem marca é anterior à v70 e diz isso. Pacote: nome do arquivo com versão atual + data/hora (`feedback-v70-1.64.0-AAAAMMDD-HHMMSS.zip`), cabeçalho visível no topo de cada arquivo de texto, `manifesto.json` com campo de versão. Contadores acumulados ganham base congelada na troca de versão e delta etiquetado. Imagem coletada: faixa de versão **abaixo** da imagem (não cobre o card nem prejudica leitura), nome de arquivo etiquetado com a versão de origem e manifesto; regras da imagem inalteradas (só local ≤30 min, só sai no toque, origem apagada após empacotar). Depurador: snapshot etiquetado por versão e índice por versão no zip. Limite honesto: feedback antigo já gerado (v68 e anteriores) não ganha carimbo retroativo — a separação vale da v70 em diante; pacotes antigos se distinguem pela data/hora do nome.

### 2.10 Observabilidade por camada e capacidade do feedback (v71, Marcus 26/12 22:02–22:05)

Versão estritamente de observabilidade: nenhuma regra de leitura, classificação, casamento, fila, fechamento, OCR, ritmo de coleta ou notificação muda de comportamento. A v71 só etiqueta e registra o que já acontecia, para a prova de rua sair fatiada por camada sem viés de interpretação.

- **Taxonomia de falha** no log mascarado e no feedback: `[FALHA] ts=HH:MM:SS sigla=CLS|ENT|CAS|FCH pkg=uber|99 ocr=0|1 motivo=<lista fechada> sig=<hash curto> v=vNN`. CLS é descarte por contexto/sanidade; ENT é evento/captura que não chegou; CAS é conflito de candidatos/campos no aceite; FCH é fechamento sem âncora inequívoca. Motivo é lista fechada por sigla, sem texto livre; `sig` é hash curto da assinatura, sem guardar a assinatura; `v` é a versão da captura. Zero dado pessoal: sem nome de passageiro, placa, endereço ou texto livre da tela.
- **Linha do tempo do vigia:** anel persistido das últimas 90 transições do serviço de acessibilidade, com queda, volta, tamanho do buraco e causa fechada quando conhecida. Episódio ainda aberto sai como volta pendente e buraco parcial marcado — nunca inventa hora de volta no registro. Total de episódios e maior buraco têm contadores persistidos à parte e não truncam com o anel.
- **Placar por versão de captura** no resumo do feedback: falhas por sigla desde a troca para a versão vigente, separadas de resíduo de versão anterior, vindas de contador persistido por versão/sigla — o placar não depende do anel do log e não trunca com ele.
- **Capacidade triplicada** sobre a base auditada, para turno longo e dias acumulados: log mascarado de 12.000 para 36.000 caracteres; depurador de telas de 300 para 900 snapshots, de 6 MiB para 18 MiB e retenção de 48h para 144h (cotas por fase também triplicadas); anel do vigia de 30 para 90 episódios. Sob pressão, linha comum antiga cai primeiro; linhas de falha/vigia têm prioridade, e placar/resumo do vigia nunca truncam. A imagem coletada continua sendo só a última, local por até 30 min e só sai no toque do motorista.
- **Truncamento nunca silencioso:** se algum teto estourar, o pacote declara quantas linhas/snapshots/episódios antigos caíram e o período afetado. Sem estouro, o pacote diz que nenhum teto foi atingido.
- Custo honesto: no máximo cerca de 18 MiB de dump local temporário do depurador mais 36 mil caracteres de log mascarado; a escrita continua no mesmo mecanismo assíncrono de antes, sem escrita pesada nova por evento. O depurador continua temporário e local, para sair quando o leitor provar na rua.

### 2.11 Confiabilidade do processamento (v72, análise estática 27/12 — segurada)

Correção dos itens 1–3 da análise estática de 27/12/2026, cada um reproduzido por teste antes da correção. Nenhuma regra de leitura, classificação, casamento, fila de oferta, fechamento, OCR, ritmo de coleta ou notificação muda.

- **Fila sem perda silenciosa:** o Dart espia a fila nativa sem apagar, grava corridas e depois cards pendentes, e só então confirma o lote — a confirmação remove da fila só os eventos daquele lote, e evento chegado durante o processamento fica para a próxima drenagem. Falha no meio deixa o lote intacto para reprocessar, sem duplicar (identificador determinístico por evento e ajuste por diferença no repositório). Erro de processamento entra no diagnóstico com sigla ENT e motivo fechado, sem dado pessoal.
- **Processamento único:** abertura, voltar ao app e Conta reaproveitam um único processamento em andamento; chamadas simultâneas esperam o mesmo resultado. As escritas do repositório local são serializadas numa fila única, para duas gravações simultâneas não se sobrescreverem nem somarem o bruto duas vezes.
- **Voz com milhar:** "lança 1.250,50" lança 1250,50 e "2.000,00" lança 2000; decimal com ponto ("52.15") continua valendo.
- **Lista 99 (log 27/12):** parcela "por deslocamento" sai dos candidatos a valor (sigla CLS, motivo fechado `taxa-deslocamento`) — o caso das 15:46 (R$ 12,90 + R$ 3,34 de deslocamento) nasce confirmado com km, sem cair em "a confirmar" com km zerado. E a mesma-aparicao não engole card novo: a foto só é pulada quando é o mesmo card contínuo e a captura anterior já rendeu valor; depois de aceite/fase forte, ou se a foto anterior não rendeu valor, fotografa de novo (respeitado o intervalo mínimo entre capturas). Pulo por mesma aparição aparece no placar como ENT `mesma-aparicao`.
- **Estado:** construída e auditada (615 testes), **não publicada** — segurada por ordem do Marcus em 27/12/2026 até liberação dele. Itens restantes das análises (conta/dados, fechamento, particular, encerramento sobre corrida anterior, oferta encadeada, teto da fila nativa, data sem ano na virada e médios) ficam aguardando decisão, sem correção nesta versão.

### 2.12 Auditoria completa do leitor integrada (v73, 27/12)

Auditoria externa encerrada em 27/12/2026 (branch `audit/leitor-ofertas-v72`, ~278 commits sobre a v72, documento `AUDITORIA_LEITOR_V72.md` no projeto) e integrada na v73 por ordem do Marcus ("A auditoria terminou. Pode fazer o que é necessário."). A v72 segurada não é publicada; a v73 a sucede, acumulando o changelog das duas para quem atualizar da v71.

- **Associação oferta×aceite:** candidato escolhido por compatibilidade, não só recência — mesmo aplicativo sempre (Uber nunca casa com 99), categoria coincidente soma e conflito penaliza, candidato com valor vence placeholder vazio, oferta consumida não registra segunda corrida, OCR atrasado casa com o aceite temporalmente mais próximo dentro da janela. Janela de associação do aceite é de 10 min; em andamento/encerrada vale a retenção de 30 min da fila, para card antigo ainda confirmar no fechamento.
- **Identidade e deduplicação:** campos conflitantes separam ofertas distintas com mesmo valor/km; campo ausente permite enriquecimento por OCR sem duplicar; placeholder totalmente vazio deduplica em 10 s, tem teto de 3 por aplicativo e não casa identidade com retrato identificado; tempo estimado divergente não separa a mesma aparição.
- **Card estrutural Uber:** card sem texto exposto é reconhecido por combinação estrutural estreita, lido por foto/OCR com geometria isolada por captura; sem preço reconhecido fica pendente sem inventar valor e expira com motivo fechado CLS `card-estrutural-expirado-sem-aceite`.
- **Ciclo e eventos fora de ordem:** evento de fase anterior ao último sinal persistido é descartado com motivo CAS; tela final anterior ao fechamento não reescreve corrida encerrada; aceite repetido dentro do intervalo de vida de corrida fechada não duplica, e aceite depois do fim continua podendo ser corrida nova (encadeada preservada).
- **Dados, backup e sincronização:** fila de eventos durável com confirmação por lote, escrita atômica local, restauração insert-if-absent idempotente e retomável, backup estruturalmente incompleto recusado, snapshot remoto não sobrescreve dado local recente, operações Firebase serializadas com UID capturado por operação e IDs determinísticos de sincronização. Semântica do retroativo preservada: resumo/registro de importação não ressuscitam por backup antigo.
- **Privacidade:** diagnóstico bruto e dumps sensíveis fora do backup do sistema e da transferência Android; taxonomia de falha sincronizada entre nativo e Dart, motivos fechados, sem nome de passageiro nem endereço completo em log ou registro.
- **CI:** workflow Flutter quality (analyze com warnings fatais + test) verde localmente na integração: analyze sem erro/warning e suíte completa passando. Correções de CI incluíram previews tolerantes a fonte/PNG ausentes no servidor e mocks alinhados à escrita atômica.
- **Limites honestos:** leitor segue **não provado na rua** pelo critério vigente (≥30 corridas em ≥3 dias, ≥95% com início/fim/valor, zero duplicada, zero nome persistido). Riscos residuais registrados pela auditoria: sem outbox Firebase durável (falha remota após encerramento do processo não tem replay garantido), sem política de conflito multi-dispositivo, `firestore.rules` não versionada no projeto, evento nativo malformado pode travar drenagens, importação de backup retomável mas não transacional por inteiro.

## 3. Estado atual e prova de rua

- **Concluído:** v73/1.67.0 publicada e conferida em 27/12/2026 (APK no bucket público `atualizacoes` do Supabase; Firestore `configuracao/atualizacao` relido com versionCode 73, versionName 1.67.0, URL e SHA-256 do build). Auditoria v72 integrada, CI verde localmente na integração (analyze sem erro/warning, suíte completa passando), repositório temporário unificado na `main`.
- **Evidência de rua inicial (27/12, v73):** duas corridas 99 nasceram do card com valor/km/tempo (17:58 R$ 13,90 — valor do card igual ao pago, confirmado pelo Marcus — e 18:32 R$ 15,36), fecharam por cronômetro/espera sem tela final capturada (corridas encadeadas trocam a tela), sem duplicada e sem nome persistido. Feedback de um toque lido: placar CLS=6, ENT=178 (majoritariamente throttle intencional), CAS=5, FCH=3, watchdog sem episódio.
- **Pendente:** prova de rua pelo critério da §2.6 (≥30 corridas em ≥3 dias, ≥95% com início/fim/valor, zero duplicada, zero nome, serviço vivo após reinício/atualização). Leitor **não provado** até esse critério fechar; cobrança/códigos comerciais não começam antes.
- **Bloqueios/riscos abertos:** `firestore.rules` não versionada no projeto e conteúdo do console não verificado; sem outbox Firebase durável; sem política de conflito multi-dispositivo; evento nativo malformado pode travar drenagens; importação de backup retomável mas não transacional por inteiro; assinatura release ainda é a chave histórica que instala por cima (trocar exige plano próprio antes da Play Store).

---

## 4. Orçamento (viagem particular)

### 4.1 Rota 100% gratuita

Decisão do Marcus em 24/12: caminho gratuito, sem Google, sem chave, sem cartão, sem cobrança (a configuração do Google Cloud "maps" ficou superada e não se reabre). Implementado na v34:

- **Busca de endereço:** Photon/OpenStreetMap, com variações de consulta, deduplicação e ordenação por texto e proximidade (referência é o outro endereço selecionado; sem permissão de localização).
- **Rota:** OSRM público — km, tempo e alternativas.
- **Mapa:** tiles OpenStreetMap desenhados no app, com a rota selecionada, origem/destino e só as praças de pedágio daquela rota; atribuição visível; fundo neutro se estiver offline.
- Aprovado pelo Marcus no aparelho em 25/12: "Deu certo e ficou lindo" / "Agora tá funcionando."

### 4.2 Rota mais rápida pré-selecionada, troca manual

Regra fechada pelo Marcus em 25/12: "O controle escolhe a mais rápida por padrão mas EU tenho a opção de trocar a rota. Assim como é no Waze, Maps e etc." As alternativas aparecem como cartões tocáveis (km, tempo, pedágios e nomes das praças de cada uma), a mais rápida pré-selecionada; trocar recalcula preço e pedágios **só da rota escolhida**. O defeito histórico de somar pedágio de duas rotas alternativas (Paulínia A + B) morreu na v51 e não volta.

### 4.3 Pedágio ida e volta e composição rotulada

- Detecção automática de praças cruzando a geometria da rota com base local curada + checagem OpenStreetMap (Overpass) para praça desconhecida, que gera aviso em vez de valor inventado. Valor manual nunca é sobrescrito.
- **"Pedágio ida e volta" ligado por padrão:** a volta é detectada pela **rota inversa real**, não dobrando o valor cegamente; ida e volta aparecem separadas na composição e no texto do cliente. Correção de rua do Marcus (25/12): Paulínia A cobra nos dois sentidos ("Paga sim. Eu já fiz o trajeto.") — a base segue o que ele paga na rua, mesmo divergindo de tabela antiga da ARTESP; Paulínia B é sentido único. A e B são caminhos alternativos (grupo exclusivo), nunca somados.
- **Composição do preço rotulada parcela a parcela:** km × custo/km configurado (com a abertura carro + combustível), tempo × valor/min configurado, pedágios ida/volta, adicional manual (começa zerado, rotulado manual, limpa a cada orçamento novo). Preço final e R$/km sempre visíveis.
- **Texto para o cliente** direto e copiável, sem expor custo nem margem.

### 4.4 Limites honestos do Orçamento

- **Cobertura do mapa gratuito:** empresa/condomínio fora do OpenStreetMap não aparece pelo nome (caso real: Portal Azaléias do Campo, Hortolândia, ausente do OSM — Photon/Nominatim/Overpass/ArcGIS sem chave não acharam). O app avisa e sugere rua/bairro/endereço completo; nunca finge um resultado.
- **Viés regional:** busca com viés para Campinas e base de pedágios regional (~29 praças da região de Campinas/corredores, tabela de julho/2026 exibida na tela). Para vender em escala: região configurável e base de pedágios nacional/atualizável remotamente (§8).
- **Fair-use:** Photon/OSRM/Overpass públicos são serviços gratuitos com limites de uso justo e capacidade de demonstração. Antes de cobrar de muitos motoristas, é preciso instância própria ou provedor comercial (§8) — o desenho gratuito é a fase atual, não a infraestrutura final de escala.
- Tarifas de pedágio mudam (reajuste anual em julho): a base precisa de revisão periódica registrada.

---

## 5. Visual, temas, Adaptações, voz e atualização

### 5.1 Visual e temas

- Entrada em quatro tempos (v35) aprovada pelo Marcus ("QUE ENTRADA LINDA!!!"), logo grande; números críticos da tela inicial aparecem na hora, sem esperar animação. Animações perceptíveis (ele reclamou quando eram rápidas demais para notar).
- **Seis temas**, cada um claro/escuro, com troca automática por horário (claro 06h–18h): Padrão, Azul noite, Âmbar, Grafite, **Daltonismo** (azul/laranja, lucro/prejuízo por símbolo ▲▼, nunca só por cor) e **Alto contraste**.
- Conta em **8 seções expansíveis fechadas por padrão** (v57, pedido dele: "É muita coisa"), estado importante visível no cabeçalho fechado com símbolo além de cor; interruptor de monitoramento no cabeçalho da Leitura.
- **Bolinha flutuante + semáforo (opcionais, desligados por padrão; decisão Marcus 29/12):** seção "Bolinha e semáforo" na Conta. Bolinha = botão redondo sobre os outros apps (`SYSTEM_ALERT_WINDOW`, permissão pedida só ao ligar; arrastável, toque abre o app, nunca bloqueia toque fora dela; sem foreground service — morre com o processo e volta ao abrir o app). Semáforo = módulo isolado/removível (`SemaforoBolinha.java` + chamada de uma linha no snapshot do card; somente leitura, nunca toca nos apps): ao ligar, aviso claro de risco de banimento da conta antes de ativar; sinal verde/amarelo/vermelho (cor + símbolo ✓/!/✕) na bolinha ou em notificação silenciosa só com o sinal, calculado com custo/km e limiares do próprio motorista (editáveis na Conta, padrão sobra ≥ R$ 2,00/km verde, ≥ R$ 1,40 amarelo); sem valor/km/custo configurado, nenhum sinal. Marcus odeia a bolinha — quem quer, liga.
- **Barra inferior é limite físico** (v58): conteúdo nunca rola por trás dela nem da barra do sistema; último item sempre inteiro e alcançável. Preferência geral dele: "Odeio as opções atrás."
- Notificação persistente limpa ("● Monitoramento ligado" / "○ Monitoramento desligado", uma ação) — a versão poluída foi recusada e a limpa aprovada ("Muuuuito melhor!").
- **Heartbeat honesto e vigia do leitor (v69, rua 26/12 19:43):** habilitado nas configurações de acessibilidade **não** é serviço vinculado — atualização fora da Play/HyperOS pode deixar o interruptor ligado com o serviço morto, e heartbeat recente de processo já morto não prova vida. Conectado = vínculo real da instância neste processo; a persistente só diz "ligado" com vínculo, senão vira aviso **"○ Leitor sem sinal"** com um toque pra tela de acessibilidade (o Android não religa serviço de acessibilidade de terceiros por código — quem religa é o motorista, desligando/ligando uma vez; a home também ganha botão **Religar**). Um vigia (JobScheduler, conferência a cada ~15 min + verificação 2 min após atualização/boot/queda) acorda a instância viva (heartbeat novo) ou avisa se morreu — corrida não some mais em silêncio durante o turno. Limite honesto: o HyperOS pode atrasar o job em segundo plano; o aviso sai na primeira janela que o sistema der.

### 5.2 Adaptações (diferencial)

Área "Adaptações" criada a pedido do Marcus ("Capriche muito nessa área. É um grande diferencial."), tudo opt-in e desligado por padrão: fonte maior (110–160%), sem piscar, informação importante centrada, botões grandes e espaçados, ação ao alcance do polegar, fonte limpa espaçada, desfazer exclusão por 8 segundos, texto + voz sempre. Vale também nos cabeçalhos das seções e nos gráficos. Além de diferencial de produto, é material concreto para a declaração de acessibilidade da Play Store (§7.2).

### 5.3 Gráficos e compartilhamento

Relatórios com gráficos desenhados no app, sem dependência pesada: líquido por período (barras com ▲/▼ e valor sobre cada barra), R$/km por período (linha com ponto e valor), bruto × gasto empilhado com parcelas rotuladas. Número sempre junto da barra/ponto; lucro/prejuízo nunca só por cor. Compartilhar resumo como **imagem 1080×1350** no tema vigente, com prévia antes de enviar; compartilhar em texto continua existindo como alternativa.

### 5.4 Voz local e copiloto financeiro

- **Voz dentro do app** (aba Dirigindo): botão grande de microfone, lançamento e consulta em pt-BR ("mais 43 e 18", "quanto eu fiz ontem?", "fechar o dia, km final 377"), confirmação falada. Testada e aprovada pelo Marcus no aparelho em 25/12 ("Voz eu testei e está ótimo."). Tudo local e gratuito — sem IA em nuvem, sem custo por uso.
- **Copiloto financeiro local:** estatísticas no aparelho (tendência, projeção honesta, comparação), sem IA generativa em nuvem. Escopo delegado ao Piloto como dev ("Você é o dev.").
- **Gemini controlando o app:** sonho estacionado em 24/12 ("Vamos deixar isso nos sonhos por enquanto"). Não implementado nem para Android 16 (AppFunctions exige Android 16+; o Redmi 12 do Marcus fica no Android 15). A voz interna é a ponte vigente. Não reabrir sem ele pedir.

### 5.5 Atualização automática (fase atual, fora da loja)

Fora da Play Store, o app se atualiza sozinho: verifica ao abrir/voltar (com trava de 30 min) e periodicamente em segundo plano, baixa o APK do bucket público `atualizacoes` do Supabase, confere SHA-256/pacote/versionCode contra o documento `configuracao/atualizacao` do Firestore, mostra progresso em notificação discreta e avisa "pronta para instalar" só sem corrida aberta. Instalação exige um toque de confirmação do motorista (limite do Android fora da loja). Botão manual "Verificar atualização" visível na Conta (v48). Versões prontas e auditadas publicam direto; segurar só quando o Marcus pedir ("Não precisa segurar. Somente quando eu pedir pra segurar.").
**Na versão de loja esse mecanismo sai** (§7.3): quem atualiza é a Play Store.

### 5.6 Desempenho: requisito permanente de produto

**O app tem que ser leve e fluido e nunca travar o telefone do motorista.** Desempenho é critério de produto, não enfeite — o telefone é a ferramenta de trabalho dele, rodando Uber/99, navegação e o Controle ao mesmo tempo.

- **Requisito registrado (Marcus, 26/12):** leveza e fluidez são diferenciais declarados do Controle: nada de engasgo no turno, nada de notificação que rouba o toque ou cobre o botão de aceitar.
- Passada de desempenho da v56 (pedido dele: "Precisa ser mais rápido e focado", referindo-se à velocidade do app inteiro): o maior gargalo era invisível — toda abertura reenviava o histórico inteiro ao Firestore em fila; virou migração única por conta. Junto: leituras em paralelo na abertura, abas montando sob demanda, fim do engasgo periódico do relógio de tema, digitar sem reconstruir a tela inteira, copiloto/relatórios memoizados. Visual aprovado intacto (splash fica; o que não pode é travar depois dela).
- Pendências de desempenho conhecidas e registradas: inicialização ainda aguarda Firebase/login anônimo (pior caso sem rede tem timeout); listas com slivers; cache em memória do repositório. Tempo real de abertura/frame no aparelho dele é a prova — número de bancada não substitui o Redmi 12 em turno.

### 5.7 Notificação "Corrida anotada": visível agora, discreta depois

Evolução decidida pelo Marcus em 26/12:

- **Agora, de propósito bem visível:** heads-up por cima da Uber/99, corpo em cor oposta ao tema, some sozinha em ~8s. Ele precisa enxergar cada anotação para analisar e dar feedback enquanto o leitor não está provado.
- **No futuro, com o leitor tinindo:** mais discreta, mas ainda chamativa — confirma sem atrapalhar. **Nunca pode atrapalhar o toque** nem cobrir botão de aceitar/embarque.
- Uma notificação por corrida, no nascimento do registro (§2.1); silêncio durante o andamento. Modo não perturbe/foco do sistema pode suprimir o heads-up — o app não tenta furar configuração do sistema.

---

### 5.8 "O que mudou" ao atualizar (v70, Marcus 26/12 20:12)

Na primeira abertura após instalar versão nova, depois da splash e sem atrasar os números, o app mostra uma única vez o changelog da versão (ex.: v70 • 1.64.0) em português claro de motorista; fecha no "Entendi" e nunca mais aparece para aquela versão (persiste a última versão vista; só grava ao fechar). Salto de versão mostra o acumulado das puladas em ordem, cada uma etiquetada, sem misturar. Instalação nova não despeja histórico: onboarding cuida da estreia e a versão atual é marcada em silêncio. Histórico embutido a partir da v70, com resumos fiéis das anteriores para o salto funcionar. Consulta sob demanda em Conta > Atualização do app > "O que mudou". Respeita temas/Adaptações (símbolo+texto, botão grande quando pedido) e a barra inferior como limite físico.

## 6. Comercial (plano fechado em 24/12/2026 — ainda não construído)

> Tudo nesta seção é **plano aprovado, não código existente**. A fase comercial (contas multiusuário com níveis, cobrança e códigos) só começa depois do veredito do leitor (§2.6) e do "vai" do Marcus.

### 6.1 Fases

1. **Fase 1 — provar:** leitor provado na rua pelo critério do §2.6 e Orçamento gratuito funcionando. É onde o projeto está.
2. **Fase 2 — produto cobrável:** contas multiusuário isoladas, níveis, cobrança pela Play Store, códigos (promoção/indicação/vitalício), painel admin.
3. **Fase 3 — loja:** publicação na Play Store com lançamento por promoção/código vitalício (§7).

### 6.2 Preço: R$ 1 por 24 horas corridas de uso

- **R$ 1 por 24 horas corridas** (não dia de calendário): pagou, desbloqueia 24h de uso. **Sem pacote e sem assinatura** — decisão do Marcus: "Pacote não. Nós, motorista de app, vemos custo como corrida extra então precisa ser diário e barato." E: "Todo motorista tem 1 real."
- **Teste grátis de 7 dias** para conta nova — o motorista precisa usar e ver a comodidade (§1.3).
- **Carência de 2 horas** depois que o tempo pago vence, para não cortar no meio do turno.
- **Sem pagamento:** corridas novas registram **só no aparelho** e nunca vão ao banco de dados; o histórico continua visível (nada é sequestrado). Ao pagar, os registros sincronizam e as 24h desbloqueiam.
- **Cobrança pelas regras do Google:** Play Billing dentro do app, aceitando a taxa de 15% — líquido aproximado de **R$ 0,85 por dia pago**. Decisão do Marcus: "Sobre o Google. Vamos ajustar às regras deles." Sem atalho de Pix dentro do app.
- O direito de uso é decidido **pelo servidor**, nunca por relógio ou marca no aparelho.

Conta de referência discutida em 24/12 (hipótese de planejamento, não promessa): a 20 dias pagos/mês por motorista, 100 pagantes ≈ R$ 2.000/mês brutos, 500 ≈ R$ 10.000, 1.000 ≈ R$ 20.000, antes de imposto e taxa da loja. Riscos nomeados: carga de suporte e atrito de pagar todo dia (saldo pré-pago/débito automático preservando "R$ 1 só no dia trabalhado" é hipótese a testar, não decisão).

### 6.3 Códigos e níveis de conta

- **Códigos entram já na fase 2**, porque os dois testadores do Marcus não vão pagar. Validação sempre no servidor.
  - **Promoção:** validade e duração do benefício definidas pelo admin.
  - **Indicação:** quem indica e quem entra ganham dias (desenho anti-fraude pendente).
  - **Vitalício:** único por pessoa, rastreável e revogável (ex.: influenciadores de motoristas no lançamento).
  - Um único mecanismo de direito de uso por baixo dos três tipos; dias grátis valem mais que desconto sobre R$ 1.
- **Nível 1 (padrão):** motorista; pode resgatar qualquer código, inclusive vitalício, sem virar admin.
- **Nível 2 (admin):** só o Marcus; sem cobrança; painel para gerar código vitalício, criar promoção, ver/revogar códigos e acompanhar entradas. Nível é permissão no servidor, nunca campo editável no documento do usuário.
- Testes automatizados obrigatórios: conta A não lê conta B (inclusive configuração de atualização); recuperação/exportação/exclusão de conta antes de cobrar de estranhos.

### 6.4 Referência de mercado: GigU (ex-StopClub)

Verificado por busca em **26/12/2026**:

| Item | Valor | Fonte |
|---|---|---|
| Usuários | "Mais de 1 milhão de motoristas e entregadores já usam" | Ficha oficial no Google Play (atualizada em 1/12/2026) — https://play.google.com/store/apps/details?id=co.gigu.app&hl=pt_BR |
| Preço Brasil | R$ 12,90/mês, 7 dias grátis (trimestral R$ 36,99; anual R$ 114,90) | Mesma ficha do Google Play; App Store BR confirma os mesmos valores |
| Pagantes | **140 mil+ — NÃO CONFIRMADO** | Número citado na conversa de 26/12; nenhuma fonte pública localizada confirma. Não usar como fato até aparecer fonte. |
| Empresa | StopClub Tecnologia Soluções e Serviços LTDA | Ficha do Google Play/App Store |

Leitura para o Controle:

- O mercado existe e paga: um concorrente direto cobra R$ 12,90/mês com 7 dias grátis — o mesmo tamanho de teste que o Marcus escolheu.
- **A conta comparada:** R$ 1 por dia trabalhado, a ~26 dias/mês, ≈ **R$ 26/mês** — o dobro do mensal do GigU. O argumento do Controle não é ser mais barato no mês; é **não cobrar no dia em que o motorista não trabalha** e o custo caber numa corrida extra. Essa tensão fica registrada para a decisão de preço ser consciente, não acidental.
- **Diferenciais declarados do Controle (Marcus, 26/12):** leveza, fluidez e notificação que não rouba o toque (§5.6, §5.7).

---

## 7. Google Play Store (preparação)

### 7.1 Regras que moldam o produto

- Cobrança digital dentro do app passa pelo **Play Billing** (taxa de 15% no patamar inicial) — já assumido no preço (§6.2).
- Conta pessoal nova de desenvolvedor passa por **teste fechado com pelo menos 12 testadores por 14 dias** antes de publicar para o público (regra registrada na revisão de 24/12; reconfirmar na documentação oficial na época da submissão). O Marcus vai recrutar testadores além dos dois iniciais.
- Política de dados, segurança de dados (Data Safety) e declaração de permissões precisam refletir a verdade do app: leitura de tela passiva, OCR no aparelho, nenhum nome/endereço de passageiro guardado.

### 7.2 Declaração de acessibilidade (o maior risco de loja)

O leitor usa serviço de acessibilidade para ler o card da Uber/99 — uso que o Google examina com lupa. A justificativa central, verdadeira e documentada aqui:

- o serviço é **somente leitura**: não clica, não aceita, não recusa, não manipula outro app;
- a captura de tela só acontece quando a árvore não expõe o valor, é lida **no aparelho, em memória, e descartada na hora** — nunca salva, enviada ou registrada;
- **nenhum dado de passageiro** (nome/endereço) é guardado; o registro é financeiro do próprio motorista;
- há interruptor de monitoramento (desligado = zero leitura), interruptor específico da leitura pela tela e divulgação em linguagem clara dentro do app;
- a área **Adaptações** (§5.2) é acessibilidade de verdade para o próprio usuário do app e entra na declaração como tal.

### 7.3 O que sai / muda na versão de loja

- **Depurador de tela removido** (dump temporário é ferramenta de diagnóstico, não vai para a loja).
- **Flavor sem auto-update:** a versão da loja não baixa APK por fora; atualização é pela Play Store. O mecanismo atual (§5.5) fica só na distribuição direta.
- **Chave de assinatura** com backup fora da máquina de build; perda da chave = impossibilidade de atualizar o app na loja. (Assinatura atual das versões diretas: certificado SHA-256 `7339fb79…f363534`.)
- Interruptor remoto de emergência (kill-switch) do leitor e contadores de saúde, para reagir se Uber/99 mudarem as telas.

### 7.4 Package name — decisão pendente do Marcus

O pacote atual, `br.com.marcusaben.controle`, carrega o nome dele e, uma vez publicado na Play Store, **é permanente** (não dá para trocar depois sem republicar como outro app). Decidir antes da submissão: manter ou adotar nome de produto. Registrado como pendência dele desde a auditoria de adaptabilidade de 25/12.

---

## 8. Pendências e decisões abertas

**Prova e produto**
- [ ] Leitor provado na rua pelo critério do §2.6 (30+ corridas, 3+ dias, ≥95% início/fim/valor, zero duplicada, zero nome) — **a pendência central**. v61 em validação.
- [ ] Corrida agendada provada na rua: desenho implementado na v61 a partir da pesquisa de 26/12 (`hidden_files/referencia-agendadas-2026-12-26.md`) — candidato tipo `agendada` separado, aceite grava **agendamento visível** (data/hora, valor previsto, km, categoria, bairros) fora de bruto/km/meta, ganho só confirma no horário **com embarque real** (chegar a hora sem embarque não confirma), várias coexistem, cancelamento sem valor salvo taxa inequívoca marcada, contador próprio. Layout exato da 99 agendada não confirmado; primeiro card real vira fixture.
- [ ] Remover o depurador temporário quando o leitor estiver provado.
- [ ] Desempenho: inicialização sem aguardar Firebase; listas com slivers; cache do repositório (§5.6).
- [ ] Orçamento em escala: região configurável, base de pedágios nacional/remota, instância própria ou provedor comercial de rotas antes de cobrar em volume (§4.4).
- [ ] Notificação "Corrida anotada" mais discreta quando o leitor estiver provado (§5.7).

**Comercial (fase 2, só após veredito do leitor e "vai" do Marcus)**
- [ ] Contas multiusuário isoladas + testes conta A × conta B.
- [ ] Níveis 1/2 no servidor e painel admin.
- [ ] Play Billing R$ 1/24h + trial 7 dias + carência 2h; direito de uso no servidor.
- [ ] Códigos promoção/indicação/vitalício com validação no servidor e anti-fraude da indicação.
- [ ] Recuperação/exportação/exclusão de conta; kill-switch e contadores de saúde do leitor.
- [ ] Confirmar ou descartar o número de pagantes do GigU (§6.4) antes de usá-lo em qualquer conta.

**Loja (fase 3)**
- [ ] Decidir package name definitivo (§7.4) — **decisão do Marcus, permanente**.
- [ ] Flavor de loja sem auto-update e sem depurador; backup da chave de assinatura fora da máquina de build.
- [ ] Declaração de acessibilidade, Data Safety e política de privacidade (§7.2).
- [ ] Recrutar 12+ testadores e rodar o teste fechado de 14 dias.
- [ ] Reconfirmar regras vigentes da Play (billing, teste fechado, acessibilidade) na documentação oficial na época da submissão.

**Decisões fechadas que não se reabrem sem o Marcus**
- Sem pacote/assinatura; R$ 1 por 24h corridas; cobrança pelas regras do Google.
- Orçamento gratuito sem Google/chave/cartão (fase atual).
- Sem histórico retroativo dentro do app; sem IA em nuvem; Gemini controlando o app estacionado.
- Leitor somente leitura: nunca tocar/aceitar/recusar; nome e endereço de passageiro nunca guardados.

---

## 9. Build, publicação, backup e rollback

### 9.1 Build

Flutter + JDK 17 + Android SDK 35. Neste ambiente o Gradle oficial não fecha, então o APK release é montado por script manual auditado (`manual_build_release_vNN.sh`): bundle de assets, AOT, aapt2, kotlinc/javac, d8 multidex, zipalign `-P 16`, apksigner v1+v2+v3 com a chave histórica do projeto (a mesma que instala por cima das versões anteriores; trocar a chave exige plano próprio antes da Play Store). `google-services.json` e chave de assinatura são requisitos **locais** do build e nunca são versionados nem sobem para repositório público. Antes de buildar: `flutter analyze --no-fatal-infos --fatal-warnings` e `flutter test` completos verdes.

### 9.2 Publicação (caminho vigente)

Autorização permanente do Marcus: versão construída e auditada publica direto; segurar só quando ele pedir.

1. Backup da versão publicada anterior montado e verificado (§9.3) — sem isso, não publica.
2. Gerar o APK, calcular o SHA-256 e conferir tamanho, versionCode/versionName e assinatura.
3. Upload do APK para o bucket público `atualizacoes` do projeto Supabase do Controle.
4. No Firestore (projeto `controle-app-base`), documento `configuracao/atualizacao`: `versionCode` (número), `versionName` (texto), `url` (URL pública HTTPS do APK) e `sha256` (minúsculas).
5. Recarregar e reler os quatro campos para conferir que persistiram exatamente assim. Só então anunciar publicado.
6. Atualizar este manual e o changelog interno ("O que mudou") na mesma rodada.

O app lê `configuracao/atualizacao` ao abrir e em segundo plano, baixa com progresso, confere SHA-256/pacote/versão antes de instalar e nunca instala sem o toque do motorista. Para retirar uma atualização: apagar o documento ou baixar o `versionCode`.

### 9.3 Backup de versão e rollback

Regra do Marcus (27/12/2026): a cada versão, montar backup da anterior; se algo der errado, restaurar e refazer. Antes de publicar a versão N, o backup da versão publicada N−1 precisa estar montado e verificado: fonte zip (sem build/caches/segredos de configuração local além do necessário privado), APK publicado e manifesto com tamanhos e SHA-256, guardados fora de repositório público. A chave de assinatura tem cópia privada no backup autorizado, nunca em Drive/repositório.

Rollback: o Android não instala APK com versionCode menor por cima. O caminho é extrair a fonte da versão anterior, subir o versionCode acima da versão quebrada, rebuildar com a mesma chave, testar e publicar pelo caminho normal (§9.2), conferindo os campos depois. Desinstalar para voltar apaga dados locais e não é o caminho.

### 9.4 Firebase e regras

Local é a fonte primária; Firestore espelha por usuário em `usuarios/{uid}/...`, com login anônimo por instalação vinculável a e-mail/senha ou Google sem perder dados. `firestore.rules` está versionado na raiz do projeto (27/12/2026): negação por padrão, cada UID só acessa o próprio `usuarios/{uid}` e subcoleções, `configuracao/textos` e `configuracao/atualizacao` somente `get` autenticado, sem listagem nem escrita pelo cliente, nenhuma regra permissiva temporária. **Estado honesto:** as regras versionadas ainda não foram aplicadas no console nem testadas no emulador; o conteúdo atual do console não foi conferido. Aplicar só com autorização expressa, após comparar com o console e testar autorização (proprietário permitido, outro UID negado, sem autenticação negado, escrita em configuração negada).

**A-03 outbox durável (fiado em 29/12/2026, ainda não publicado nem validado em aparelho):** escrita espelhada vira operação persistida no aparelho (`lib/services/outbox_nuvem.dart` + fiação no `FirestoreRepository`) depois do commit local e só sai da caixa com confirmação do Firestore; drenagem em ordem, só para o uid dono enquanto ele é o logado, retry com espera crescente, recuperação na abertura e na troca de usuário, compactação por documento (payload é o documento inteiro), expurgo no limpar dados e na remoção do retroativo para pendência não ressuscitar dado apagado. Limites declarados: janela entre commit local e persistir a operação (morte do processo ali perde o espelho, não o dado local); migração inicial e limpezas em massa seguem escrita direta aguardada (re-deriváveis do local, marca de migrado só após confirmação); sem política de conflito multi-dispositivo. As menções históricas a "sem outbox" neste manual valem para as versões nelas citadas.

Auditoria estática que originou as regras (migrada de documento paralelo na fusão de 27/12/2026):

## Escopo e evidências

Auditoria feita sobre a branch `main` no commit-base `9b62a0536c7bb73225786ea9174ab9b3f32c2a40`, sem acesso ao Firebase Console nem ao projeto remoto.

Arquivo principal inspecionado: `lib/services/firebase_repository.dart`.

O app inicializa Firebase e tenta autenticação anônima em `criarRepository()`. O UID autenticado é usado como documento raiz em `usuarios/{uid}`. Quando não há UID, o espelhamento remoto não é executado.

## Caminhos identificados

### Dados isolados por motorista

Todos os caminhos abaixo são relativos a `usuarios/{uid}`:

| Caminho | Operações encontradas |
|---|---|
| `lancamentos/{data}` | leitura de coleção; criação/atualização e exclusão |
| `corridas/{id}` | leitura de coleção; criação/atualização e exclusão |
| `fechamentos/{data}` | leitura de coleção; criação/atualização |
| `config/motorista` | leitura e criação/atualização |
| `config/remocaoRetroativo` | criação/atualização do marcador de remoção |
| `resumosImportados/{id}` | leitura e exclusão em limpeza |
| `registrosImportacao/{id}` | leitura e exclusão em limpeza |

A implementação também apaga documentos das coleções de usuário ao executar `limparTodosDados()`. O wildcard recursivo sob `usuarios/{uid}` cobre todos esses caminhos sem abrir acesso entre UIDs.

O documento raiz `usuarios/{uid}` não aparece como objeto de leitura/escrita explícita no repositório; a regra o protege por consistência e o wildcard protege suas subcoleções.

### Configuração global

| Caminho | Operação encontrada | Regra |
|---|---|---|
| `configuracao/textos` | `get()` | leitura de documento por usuário autenticado |
| `configuracao/atualizacao` | `get()` | leitura de documento por usuário autenticado |

Ambos são somente leitura pelo cliente. Não há operação de listagem nem escrita no app.

## Decisões de segurança

- `request.auth != null` é obrigatório em todos os caminhos liberados.
- Em `usuarios/{uid}`, o UID do token precisa ser idêntico ao UID do caminho.
- A autenticação anônima do Firebase continua autorizada apenas dentro do próprio `usuarios/{uid}` e para obter os dois documentos globais de configuração. Isso é necessário porque o app cria uma sessão anônima automaticamente e consulta a atualização remota durante o uso normal.
- Não há acesso público/sem autenticação.
- Não há permissões temporárias ou regras `allow read, write: if true`.
- Nenhum outro caminho é liberado; o Firestore nega por padrão o que não corresponder a uma regra permissiva.

## Limitações de validação

- As regras foram derivadas estaticamente do código versionado. Não foi possível consultar o conteúdo atualmente publicado no Firebase Console nem confirmar se ele corresponde a estas regras.
- Não foi possível executar testes no Firestore Emulator nesta execução; portanto, não há alegação de teste dinâmico aprovado.
- A análise não confirma a existência dos documentos globais, o estado do provedor de autenticação anônima, dados já armazenados, nem permissões de Admin SDK/Cloud Functions. Essas condições dependem do projeto Firebase real.
- As regras não foram publicadas nem aplicadas no Console.

## Verificações pendentes antes da publicação

1. Comparar o conteúdo atual de Firestore Rules no Console com este arquivo.
2. Confirmar que o provedor de autenticação anônima está habilitado no Firebase Authentication.
3. Executar testes com Firebase Emulator para: UID proprietário permitido; UID diferente negado; usuário não autenticado negado; leitura autenticada dos dois documentos globais permitida; escrita/listagem em configuração negada; caminhos não declarados negados.
4. Publicar somente após revisão e aprovação explícita.

### 9.5 Distribuição Android: flavors direta e loja
O projeto mantém dois flavors com o mesmo `applicationId` (`br.com.marcusaben.controle`):

- `direta`: distribuição por APK fora da loja. O atualizador externo permanece habilitado.
- `loja`: distribuição futura pela Google Play. O atualizador/instalador externo fica desabilitado e a permissão `REQUEST_INSTALL_PACKAGES` é removida pelo Manifest do flavor.

## Atualização externa

A flag `BuildConfig.AUTO_UPDATE_ENABLED` é a fonte de verdade por flavor. Ela precisa ser respeitada pela Activity, Receiver, JobService, MethodChannel e por todos os pontos de entrada de `AtualizacaoAutomatica`.

Na distribuição direta, o motorista pode receber, baixar e validar o APK em segundo plano; a instalação continua exigindo confirmação do Android. Na distribuição loja, nenhum desses fluxos externos deve iniciar. Ao abrir ou reiniciar a versão loja, jobs persistidos da distribuição direta são cancelados.

A preferência do usuário para verificações automáticas não deve bloquear a atualização manual iniciada pelo próprio usuário na distribuição direta. Desativar as verificações automáticas cancela apenas os jobs periódicos; não deve cancelar o job de um download manual já solicitado.

## Identidade do aplicativo e assinatura

Os dois flavors compartilham o mesmo `applicationId` intencionalmente. Isso significa que Android os trata como o mesmo aplicativo: não é possível manter os dois instalados lado a lado.

Para uma atualização direta → loja sem desinstalação, os APKs precisam ser assinados por certificados compatíveis. Se a Google Play App Signing for usada com uma chave de assinatura diferente da chave usada nos APKs diretos, a atualização poderá ser rejeitada pelo Android. Antes da primeira publicação, decidir e documentar a estratégia de chave de assinatura da Play e a compatibilidade com a distribuição direta.

Não alterar o `applicationId` nem trocar a chave de assinatura depois de distribuir versões sem um plano explícito de migração. Se for necessário manter instalações paralelas ou aceitar assinaturas diferentes, isso exige uma decisão de produto sobre identidade e migração de dados; não deve ser resolvido automaticamente nesta branch.

## Assinatura Release

Builds `Debug` podem ser gerados sem credenciais de distribuição. Builds `Release` devem falhar quando o keystore de distribuição não estiver configurado ou não existir. Nunca assinar um artefato Release com a chave debug.

Configurar `android/key.properties` localmente ou as variáveis `CONTROLE_KEYSTORE_PATH`, `CONTROLE_KEYSTORE_PASSWORD`, `CONTROLE_KEY_ALIAS` e `CONTROLE_KEY_PASSWORD` no ambiente seguro de build. Não commitar keystore ou senhas.

---

## 10. Histórico de versões (v1–v83)

Resumo honesto: onde o registro é fino (primeiras versões), diz-se o que se sabe. Datas de dezembro de 2026. "Publicada" = Supabase `atualizacoes` + Firestore `configuracao/atualizacao`, conferida após recarregar.

| Versão | Data | O que entrou / saiu / mudou |
|---|---|---|
| base–v4 | 19/12 | Base Flutter construída (armazenamento local, lançamento acumulado por voz, fechar dia com km final, Orçamento). Builds manuais porque o Gradle oficial não fechava no ambiente; v2/v3 quebravam ao abrir (biblioteca ausente), v4 abria mas quebrava em uso (classe de recurso ausente). |
| v5 | 19/12 | Primeira que instalou, abriu e funcionou no aparelho ("Deu certo"). Defeito: Orçamento lia valores ×100 (30 km virando R$ 4.981). |
| v6 (1.1.0) | 19/12 | Transplante do controle-app web para o Flutter: Lançamentos com histórico, Relatórios, Orçamento Photon/OSRM, pedágio manual. Correção da leitura de números pt-BR. Firebase preparado atrás de flag desligada. |
| v7 (1.2.0) | 20/12 | Firebase conectado: login anônimo automático, local como fonte primária, espelho no Firestore por usuário, migração/restauração inicial, abre local se a nuvem falhar. |
| v8 | 20/12 | Correção do crash de abertura (meta-data perdida na fusão manual do manifesto; registradores do Firestore recuperados). |
| v9 | 20/12 | Aba Dirigindo: voz pt-BR (lançar, consultar, fechar dia), confirmação falada, IF por versão do Android para futuro Gemini. Testada e aprovada ("Está ótimo"). |
| v10 | 20/12 | Conta opcional e-mail/senha vinculando o anônimo sem perder dados; Orçamento Google preparado via Supabase com fallback gratuito (depois superado, v34); limpar dados; interruptor da confirmação falada. |
| v11 (1.5.0) | 21/12 | Importação manual do app antigo, login Google, polimento visual. |
| v12 (1.6.0) | 21/12 | Firebase completo no console (Firestore SP, regras por usuário, provedores, SHA-1); login Google funcionando com sincronização. Importação do antigo descartada (conta estava limpa lá). |
| v13 (1.7.0) | 21/12 | Logo/ícone oficiais, temas claro/escuro, tipo de gráfico, meta diária configurável, resumo do dia, comparação de semanas, equilíbrio semanal, melhor dia, lembrete de encerramento. Visual aprovado ("Está lindo!"). Relatório só em texto; sem PDF/planilha. |
| v14 (1.8.0) | 21/12 | Onboarding guiado, backup exportar/importar sem duplicar, **primeiro leitor de corridas** (acessibilidade, só corrida aceita, sem nome/endereço). Testado só em telas simuladas. |
| v15 (1.9.0) | 21/12 | Rótulos refeitos: KM rodado no topo, blocos Ganhos/Despesas; R$/km contando só apps (particular/bônus no líquido e na meta). |
| v16 (1.10.0) | 21/12 | Equilíbrio no ciclo 6+1 com dia de pagamento editável; textos/rótulos vindos do Firebase com padrão embutido e fallback total. |
| v17 (1.11.0) | 22/12 | Copiloto financeiro local (estatísticas no aparelho, sem IA em nuvem) e voz "como tô?". |
| v18 (1.12.0) | 22/12 | Voz muito ampliada: consultas de histórico (ontem, semana, ciclo, mês, comparações, projeção), correções por voz, lista local de frases não entendidas. Grátis e local, por decisão dele. |
| v19 (1.13.0) | 23/12 | Alerta visual "Corrida anotada", notificação persistente, início/fim/duração. Rua expôs: registro lixo R$ 0,00 (título do Spotify), corridas perdidas, nome de passageiro vazando no log. |
| v20 (1.14.0) | 23/12 | Filtro endurecido: só a janela do próprio app de corrida, nunca R$ 0,00, destino validado bairro/cidade/UF, Uber/99 separados. |
| v21 (1.15.0) | 23/12 | Fases reais da Uber reconhecidas, categoria e início/fim/duração, valor não capturado pendente fora do bruto, nome mascarado na coleta, registro lixo removido. |
| v22 (1.16.0) | 23/12 | Depurador temporário de telas (só local, autorizado, sai quando o leitor provar). |
| v23 (1.17.0) | 23/12 | Interruptor "Monitoramento de corridas" (desligado = zero leitura; economiza bateria). |
| v24 (1.18.0) | 23/12 | Serviço endurecido contra morte silenciosa, contadores de saúde, verificação de atualização no app. |
| v25 (1.19.0) | 23/12 | Correção da causa de a 99 nunca ser lida: pacote certo é `com.app99.driver`. Leitor reviveu no aparelho. Bucket/documento de atualização criados. |
| v26 (1.20.0) | 23/12 | Filtro de pacotes restaurado, processamento com trava de ritmo, guia de liberação de bateria (HyperOS). **Primeira publicação autônoma** via Supabase+Firestore; regra de leitura autenticada de `configuracao` publicada. |
| v27 (1.21.0) | 23/12 | "Corrida aceita" vira fase forte que cria o registro; km/h é sinal fraco que nunca cria nem vira km da corrida; promoção/tendência nunca vira valor; compartilhamento do log em zip. |
| v28 (1.22.0) | 24/12 | Retorno ao menu de espera da 99 fecha fim/duração; endereços mascarados no log; só "Bairro, Cidade - UF" validado é guardado. |
| v29 (1.23.0) | 24/12 | Importador de histórico retroativo Uber/99 (extratos reais validados). Revertido logo depois (v30/v31). |
| v30 (1.24.0) | 24/12 | Retroativo apagado a pedido dele (1.432 corridas importadas removidas, lançamentos manuais intactos); métricas honestas só sobre dias completos com km. |
| v31 (1.25.0) | 24/12 | Importador removido do app, com trava anti-ressurreição. Total jul–dez/2026 (R$ 39.298,99) fica fora do app. |
| v32–v33 | 24/12 | Polimento visual ("está muito cru") e animações ~1,8× mais lentas para serem percebidas; splash ~2,2s com toque para pular. |
| v34 (1.28.0) | 24/12 | **Orçamento 100% gratuito:** Photon/OSM + OSRM; Google Places/Routes removidos, sem chave/cartão/cobrança. |
| v35 (1.29.0) | 24/12 | Splash em quatro tempos aprovada ("QUE ENTRADA LINDA!!!"); números críticos instantâneos. |
| v36 (1.30.0) | 24/12 | Logo maior, ícone próprio nas notificações, **seis temas** claro/escuro com automático, Daltonismo por símbolo, notificação oposta ao tema, área **Adaptações** opt-in. |
| v37 (1.31.0) | 24/12 | Detecção automática gratuita de pedágio (base regional + checagem OSM); praça desconhecida avisa; valor manual nunca sobrescrito. |
| v38 (1.32.0) | 24/12 | Alternativas de rota selecionáveis, mais rápida primeiro, pedágio por direção; free-flow consolidado em aviso. |
| v39 (1.33.0) | 24/12 | Leitor lê todas as janelas separadamente (overlay da 99 escondia a principal); contadores de saúde; rascunho preso expira em 60 min como pendente editável. |
| v40 (1.34.0) | 24/12 | **Primeiro card vira candidato** confirmado só no aceite; recusada/Radar/lista nunca registram sozinhos; pós-corrida confirma tempo final e "Você ganhou"; encadeada/longe do estimado marcada "reajuste a confirmar". |
| v41 (1.35.0) | 24/12 | Auto-update em segundo plano: baixa, confere hash, avisa pronta só sem corrida aberta; instalação em um toque. |
| v42 (1.36.0) | 24/12 | Lista de opções da 99 vira card com candidatos em ordem de tela, primeiro provisório marcado; fechamento ao voltar à espera garantido. Rua provou: lista não expõe texto à acessibilidade. |
| v43 (1.37.0) | 24/12 | Lista sem texto vira card pendente editável; aceite encadeado fecha a anterior marcada e abre registro separado; "Cheguei" é fase de embarque. |
| v44 (1.38.0) | 25/12 | **Screenshot + OCR com travas** (§2.3): árvore primeiro, captura em memória descartada, plausibilidade, "valor lido da tela — conferir", interruptor com divulgação. Publicada e conferida. |
| v45 (1.39.0) | 25/12 | Busca do Orçamento mais rápida, sem duplicados, por proximidade; lugar fora do mapa gratuito gera aviso honesto. |
| v46 (1.40.0) | 25/12 | Notificação de download da atualização com progresso, virando "pronta" no mesmo lugar. |
| v47 (1.41.0) | 25/12 | "Corrida anotada" heads-up por cima da Uber/99, 8s, cor oposta ao tema, sem permissão de overlay. |
| v48 (1.42.0) | 25/12 | Botão manual "Verificar atualização" visível no topo da Conta, com estados claros. |
| v49 (1.43.0) | 25/12 | Notificação persistente limpa de volta ("Muuuuito melhor!"); texto da anotada encurtado. |
| v50 (1.44.0) | 25/12 | Linha da última corrida com valor e km ("valor a conferir" quando pendente; sem inventar 0,0 km). |
| v51 (1.45.0) | 25/12 | Pedágio só da rota escolhida (critério estrito de cruzamento, A/B exclusivas), alternativas tocáveis com mais rápida pré-selecionada, **mapa OSM desenhado** com a rota e suas praças. Aprovado no aparelho. |
| v52 (1.46.0) | 25/12 | Composição do preço rotulada com as bases; base corrigida pela rua (Paulínia A dois sentidos, B um sentido); **pedágio ida e volta** pela rota inversa, ligado por padrão. |
| v53 (1.47.0) | 25/12 | Aviso "Configuração de exemplo" para quem pula o onboarding sem preencher os próprios números. |
| v54 (1.48.0) | 25/12 | Bloco único de atualização na Conta (fim do botão de instalar duplicado). |
| v55 (1.49.0) | 25/12 | Encadeada Uber sem card: novo embarque fecha a anterior como pendente editável; total do dia nunca vira valor; "Última viagem/Você ganhou" vence o bloco de tendências. Publicada e conferida. |
| v56 (1.50.0) | 25/12 | Portão do card aberto: "Aceitar" sozinho + valor/tempo-km/categoria é card (Uber azul e 99 individual); OCR também sem valor na árvore; captura 180 ms/intervalo 3,5 s; tipos exclusiva/Radar/lista com contadores; **passada de desempenho do app inteiro** (§5.6). Publicada e conferida. |
| v57 (1.51.0) | 25/12 | Conta em 8 seções expansíveis fechadas por padrão; monitoramento no cabeçalho; estado visível fechado com símbolo. Publicada e conferida. |
| v58 (1.52.0) | 25/12 | Barra inferior como limite físico em todas as telas; gráficos em Relatórios; compartilhar resumo como imagem 1080×1350 com prévia, texto mantido. Publicada e conferida. |
| v59 (1.53.0) | 26/12 | Fim da 99 e segunda corrida separada (andamento fraco não bloqueia mais o card); OCR aceita valor degradado ("RS 18,50"), segunda foto com card assentado, variante invertida/ampliada e reconstrução por blocos; log de forma mascarada; depurador redesenhado (300 telas, repetição colapsada, prioridade, cobertura por fase). Publicada e conferida. |
| v60 (1.54.0) | 26/12 | Valor parcial/falso: banner de promoção fora da leitura, valor final vence provisório divergente, plausibilidade cruzada e valor repetido entre apps não consolida, pendente visível na consolidação do dia, trecho de embarque não vira km da corrida; **cronômetro + acorda com a tela** (§2.2) e uma notificação por corrida. Publicada. |
| v61 (1.55.0) | 26/12 | Dump 08:25: linha monetária composta isenta do filtro anti-endereço (nó real "R$ 37,08, 16.6 km Comfort" vira oferta exclusiva; endereço composto é sanitizado, sinal fica); "Encontro com [nome]" é embarque/aceita com nome mascarado na origem; encerrada-forte não some (fila FIFO pra tarefa forte, drenagem em laço, log mascarado do desfecho); lista 99 com assinatura idêntica recaptura após silêncio curto/bounds novos; andamento forte amostrado 1/min no depurador; **agendada** (candidato separado, aceite grava agendamento visível fora de bruto/km/meta, ganho só no embarque real, cancelamento/taxa, contador próprio), regra do valor anunciado (final maior sem excedente = reajuste a confirmar, igual confirma) e **aba Corridas** (agendamentos/conferir/feitas uma a uma, ajuste manual de valor/km/tempo). Construída; validação de rua pendente. |
| v62 (1.56.0) | 26/12 | Norteada pelo mapa de cards (Instagram) + dump 09:14: agendamento real ("solicitação de agendamento"/"nova solicitação de agendamento" nos padrões Java e Dart; fixture da notificação 08:31 valor+data/hora+"Ver viagem" ≠ aceite; aceite posterior grava agendamento, nunca corrida imediata); arquitetura de escrita contínua da árvore sem portão de fase (candidato guardado, aceite extrai o útil; foto/OCR só onde a árvore vem vazia de dados do card), OCR pelo mapa (metade inferior inteira, faixa do valor ampliada Uber esquerda/99 centro, variante sem inverter e invertida, bounds tela-cheia não é recorte, formatos por app — Uber "/km aprox." + km com ponto, 99 "por km" + "NMin (M,km)" colado —, decimal com parcial/R$/km vizinho sem exigir maior fonte, múltiplos valores da lista como candidatos com primeiro provisório); 99 exclusiva sem botão Aceitar classificada por valor+"por km"+tempo/km, aceite confirmado pela fase seguinte; botão classifica tipo, cor sozinha não, contagem regressiva fora da assinatura, duas polaridades; log de forma com recorte (% tela) e variante vencedora/perdedora; **sem máscara no processo** (Marcus 09:22: tela inteira bruta para classificar/extrair, sensível descartado logo após o uso, máscara só na saída — fila/log/registro —, divulgação de privacidade reescrita em português claro). Construída; validação de rua pendente. |
| v63 (1.57.0) | 26/12 | Publicada após feedback de rua. Atualização um estado por vez: erro residual (manual/último status) some quando pronta/baixando, pronta inválida/fantasma limpa prefs/arquivo/notificação, "sem-pronta" não fala internet; download em segundo plano de verdade (job único persistido com rede/bateria, backoff exponencial, teto de 5 tentativas, retoma `.part` com Range, trocar de app não cancela, notificação progresso/pronta); ganhos/última viagem revisitado não cria registro nem renotifica (valor final só fecha pendente existente; aviso de encerrada exige aceite prévio, estado persistido; valor da última viagem é o do rótulo, não o total do dia); botão **Enviar feedback** de um toque (diagnóstico mascarado + contadores/cobertura + corridas recentes, compartilhamento do Android, sem nome/endereço). Publicada e conferida (Supabase + Firestore relidos). |

| v64 (1.58.0) | 26/12 | Feedback 10:47 + dump: total do dia (R$ 25,61 = 12,22 + 13,39) não vira valor de corrida — encerrada-forte só aceita valor da seção última viagem/você ganhou (procedência por seção, rótulo longe do valor no layout real), divergência em faixas (pequena: final vence e registra; grande > R$ 1 e > 10%: não aplica sem confirmar, fora do bruto; categoria do alvo conferida); km contaminado (103,5 km/9 min) cai pela plausibilidade km×tempo (> 120 km/h) sem derrubar o valor, km só do candidato casado; contador de oferta com fonte única (mesmo ponto do log, por tipo, deduplicado árvore→OCR); OCR só com Uber/99 em primeiro plano ou recorte exato da janela overlay do alvo — geometria Marcus 10:52 (99 sobrepõe a tela inteira, Uber metade inferior), oferta em segundo plano sobre outro app sem ler o app de baixo, discriminador pós-OCR (por km/min-km/botão/categoria) descarta texto alheio; aceite com resíduo do card casa com candidato OCR e OCR atrasado casa retroativo (contadores refletem); escrita contínua de todas as janelas do alvo com pacote/bounds; **desenho Lens** (Marcus 10:54): tela inteira com posição de cada texto/número, linhas ordenadas como na tela, seleção cirúrgica dos campos do card — Uber começa no valor e termina no botão Aceitar (fronteira inferior, categoria logo acima entra), 99 ao primeiro plano sem contaminação, nas outras fases só a informação da fase; **proporções medidas** (Redmi 12 1080×2460, útil até y0,947; Radar folha topo 0,379–0,416, altura 0,545–0,568): busca segura Uber exclusiva y0,38→base, Radar y0,30→base, 99 exclusiva y0,32→base, lista/agendada 99 y0,10→base, agendada Uber y0,35→base, largura total, dinâmica por fração da altura física menos inset real, máxima Uber 0,68/99 0,90, mínima metade inferior; faixa do valor Uber y0,42–0,68 esquerda, 99 y0,46–0,64 centro nas duas polaridades; overlay usa a região do app dono, descartando o app de baixo por posição/pacote. Publicada e conferida; prova de rua no feedback 11:30. |
| v65 (1.59.0) | 26/12 | Feedback 11:30 + dump 11:31 provaram a causa do card Uber sem valor no aceite (11:18): nenhuma tela de oferta Uber entre espera 11:17:35 e embarque 11:18:03, com oferta 99 no meio — card transitório caía no throttle cego de 1 s da mesma janela (bottom sheet é contentChanged) e evento de um app só lia janelas dele. Correção na causa: sinal forte na subárvore do evento fura throttle/teto, evento de um alvo varre janelas dos dois alvos (fase forte do outro app entra, espera/andamento em segundo plano não), rechecagem curta de 450 ms após evento alvo (teto 1 pendente/2 s); contador de oferta sai do depurador amostrado (fase oferta 8 × cards vistos 1) e conta no enfileirar, mesmo ponto do log, por tipo, árvore→OCR da mesma aparição sem dobrar; km do OCR 99 rotulado por pernas (embarque + viagem = total, ex. 1,7 + 4,3 = 6,0 km) no aviso e no feedback; reparo do histórico contaminado na abertura (103,5 km/9 min e gêmeo R$ 25,61 viram conferir fora de bruto/km, sem apagar, editáveis na aba Corridas; manual não é tocado); encerrada-forte R$ 10,54 mantida; botão **Enviar feedback** manda até a última imagem coletada pelo OCR, direto sem prévia (Marcus 11:33): imagem só local/temporária até 30 min, anexada no pacote ao toque, origem apagada após montar o envio e pacote expira curto, nunca nuvem/banco sem o toque; divulgação no app e na descrição do serviço atualizadas. Construída/auditada; prova de rua pendente. |

| v66 (1.60.0) | 26/12 | Feedback 13:58 (v65 na rua): o topo das telas Uber de embarque/andamento mostra o **total do dia** (R$ 53,28) junto de min/km da navegação — "Encontro com", "Aguardando o usuário", "Destino de" e "Solicitações pausadas" viravam card exclusiva com o total como valor, aplicado a três registros (11:18, 13:15, 13:26). Correção na causa, Java e Dart: aceite/embarque/andamento nunca é oferta (prefixos casam o nome real, "aguardando o usuário" com "o"); candidato sem botão exige **discriminador de card** (botão, selo Exclusivo/Radar, R$/km, agendada/lista ou padrão colado "N min (M km)") — valor+min+km soltos são cabeçalho de ganhos + navegação; R$ solto em aceita/andamento é total do dia e não entra no registro nem no casamento (valor rotulado da corrida, ex. "Ganho estimado", continua valendo; valor mora no card candidato ou na tela final). Última viagem atrás do total (R$ 82,23 total × R$ 28,95 última viagem): valor é o primeiro depois do rótulo, também no log nativo da encerrada-forte. 99 12:54: OCR leu o card (R$ 11,40) mas quem fechou foi a espera 31 min depois e o candidato era apagado no retorno à espera — com corrida aberta o candidato sobrevive e casa no fechamento por espera (mesmo app, nascido junto do início); sem corrida aberta, card recusado continua descartado e nunca registra. Reparo do histórico: gêmeo de registro implausível vira conferir mesmo marcado valor do card (a contaminação vinha do "card" falso do cabeçalho). Feedback sem imagem anexada neste pacote (só texto mascarado). Construída/auditada (547 testes); prova de rua pendente — leitor segue não provado pelo critério vigente. |

| v67 (1.61.0) | 26/12 | Feedback 15:13 (v66 na rua, pacote só com texto mascarado, sem imagem): 99 14:24 — lista sem texto gerou candidato placeholder sem valor e o OCR da mesma aparição leu R$ 25,30 (embarque 1,8 + viagem 17,7 km), mas o andamento-fraco casava o placeholder no empate de pontuação e a corrida nasceu pendente-valor, com contador de valor lido zerado. Correção: placeholder sem valor não coexiste com candidato com valor do mesmo app na janela da aparição, pontuação do casamento pesa valor/km/tempo/OCR, e OCR que conclui depois do aceite casa retroativo mesmo se o registro nasceu do placeholder. Lista nova da 99 (14:55, 15:06) caía em "mesma aparição já capturada" sem OCR: o registro da oferta zerava o intervalo antes da captura — o intervalo agora é medido antes do registro, aparição nova após silêncio fotografa de novo. Taxa "Ganhos de R$0,69/min" virou corrida de R$ 0,69: R$/min e R$/hora fora do valor em Java e Dart, reparo marca registro automático abaixo de R$ 2 como conferir. Log da encerrada-forte sem contradição ("sem valor" + "valor final"): sem valor novo na tela, o log diz "mantido". Candidato recusado/expirado continua sem registrar. Construída/auditada (552 testes); prova de rua pendente — leitor segue não provado pelo critério vigente. |

| v68 (1.62.0) | 26/12 | Feedback real 16:39 (v67 na rua, campanha 99, pacote só com texto mascarado, sem imagem): **valor do card no aceite provado 1/1 pós-v67** — 99 16:19 lista sem texto + OCR R$ 7,60 (embarque 1,4 + viagem 3,0 km, 7 min) + "Corrida aceita" 5 s depois, registro nasceu com valor/km do card, contador valor capturado/lido = 1; candidatos recusados 16:17 (R$ 17,30 e R$ 22,00) não registraram. Defeitos corrigidos na causa, Java e Dart: tela **Ganho Garantido** da campanha ("Detalhes da corrida" + "finalizou N corridas" + valores das fases) era classificada encerrada — campanha não é fase de corrida, encerrada-forte ("você ganhou"/"última viagem") continua vencendo; endereço OCR com ", s/n - bairro" escapava da máscara de saída e vazava no log do feedback (sem prefixo de rua e "parada" no logradouro casava palavra de interesse) — s/n após vírgula é endereço e não sai; corrida 16:19 sem tela final ficou rascunho às 16:39 (andamento-fraco até 16:33, retorno sem-fase 16:33/16:35) porque o cronômetro pedia 15 min de silêncio — agora fecha com fim previsto (ida+viagem) passado + 5 min sem sinal, marcada conferir/reajuste (valor do card provisório, fora do bruto até tela final ou confirmação manual). Corridas anteriores à v67 seguem pendente-valor editáveis, sem valor inventado. Construída/auditada (558 testes); leitor segue **não provado** pelo critério vigente (≥30 corridas/≥3 dias, ≥95% início/fim/valor, zero duplicada, zero nome). |

| v69 (1.63.0) | 26/12 | Screenshot 19:43 (v67 na rua): **"Leitor sem sinal"** — acessibilidade habilitada, serviço não vinculado, nenhuma tela lida; 6 aguardando valor/fim + 8 reajuste a confirmar fora do bruto; dia do app R$ 41,72 contra R$ 336,44/179,7 km na rua. Causa: habilitado nas configurações era tratado como conectado (a persistente dizia "Monitoramento ligado" com o serviço morto, heartbeat recente de processo morto provava vida, o guia de religar só rodava na primeira abertura após atualizar e podia passar com o heartbeat ainda recente) e nenhum vigia avisava durante o turno — corrida nem nasceu, além dos pendentes fora do bruto por desenho (sem valor capturado; reajuste/OCR provisório). Correção na causa: **vínculo real manda** (`servicoVinculado`, instância viva neste processo; heartbeat é só último sinal), persistente honesta, **vigia do leitor** (JobScheduler ~15 min + verificação 2 min pós-atualização/boot/queda; instância viva é acordada, morta gera aviso "○ Leitor sem sinal" de um toque pra acessibilidade, um alerta por episódio), botão **Religar** na home, pendentes contados sem duplicar (rascunho+reajuste conta uma vez) e **confirmação em massa** na aba Corridas (só com valor, total/km antes, sem inventar valor). Limite honesto: Android não religa acessibilidade de terceiros por código e o HyperOS pode atrasar o job. Construída/auditada (565 testes) e **publicada e conferida** em 26/12/2026 (Supabase + Firestore relidos); leitor segue **não provado** pelo critério vigente. |

| v70 (1.64.0) | 26/12 | Marcus 20:10–20:12 (voz): **separação do leitor** (§2.8) — retrato fechado imutável da oferta (candidato = retrato, casamento escolhe um inteiro sem misturar campos, mesma aparição relida não substitui nem conta de novo), detector barato isolado Dart+Java (sem farejo a leitura pesada dorme; ciclo forte sempre acorda/fura throttle; foto+OCR só com farejo de oferta), duas filas/dois relógios (oferta expira sem tocar o ciclo, contador conta retratos, drenagem em ordem global); **marca d'água de versão** (§2.9) em log, contadores (base+delta), snapshots do depurador, pacote de feedback (nome/cabeçalho/manifesto/seções por versão) e faixa abaixo da imagem coletada; **changelog uma única vez** ao atualizar (§5.8), salto acumulado etiquetado, instalação nova sem histórico, consulta em Conta > Atualização do app. Sem overlay, sem permissão nova, sem histórico com endereço, sem print automático salvo. Construída/auditada (586 testes, 21 novos); leitor segue **não provado** pelo critério vigente (≥30 corridas/≥3 dias, ≥95% início/fim/valor, zero duplicada, zero nome) — só o aparelho na rua prova. |

| v71 (1.65.0) | 26/12 | Marcus 22:02–22:05: **observabilidade estrita** (§2.10) — taxonomia de falha CLS/ENT/CAS/FCH com motivo fechado, hash curto e versão da captura, emitida nos pontos de descarte/divergência já existentes sem mudar nenhuma regra de leitura; linha do tempo do vigia (anel de 90 episódios, buraco parcial marcado, total/maior buraco em contadores que não truncam); placar por sigla separado por versão de captura; **capacidade do feedback triplicada** (log mascarado 12.000→36.000 caracteres, depurador 300→900 snapshots, 6→18 MiB, retenção 48h→144h, cotas por fase triplicadas) com retenção prioritária e **truncamento declarado** quando algum teto estoura. Changelog em linguagem de motorista deixando claro que nenhuma regra de leitura mudou. Construída/auditada; leitor segue **não provado** pelo critério vigente (≥30 corridas/≥3 dias, ≥95% início/fim/valor, zero duplicada, zero nome) — só o aparelho na rua prova. |
| v72 (1.66.0) | 27/12 | Análise estática 27/12, itens 1–3 reproduzidos por teste e corrigidos (§2.11): voz com separador de milhar; fila nativa espiar+confirmar (lote só sai depois de gravar corridas e cards, falha reprocessa sem duplicar, erro registrado com sigla ENT); processamento único reaproveitado pelos chamadores e escritas do repositório serializadas. Nenhuma regra de leitura muda. 615 testes. **Segurada por ordem do Marcus ("Não sobe ainda") — não publicada**, aguardando liberação. Leitor segue **não provado** pelo critério vigente. |

| v73 (1.67.0) | 27/12 | Auditoria completa do leitor encerrada e integrada (§2.12): associação por compatibilidade com isolamento Uber×99 e consumo único, identidade/deduplicação por campos, card estrutural Uber com OCR por captura, guardas contra evento atrasado/aceite repetido/tela final antiga, backup/restauração idempotente e retomável, sincronização serializada por UID, diagnóstico fora do backup Android, CI verde local (analyze sem erro/warning, suíte completa). Sucede a v72 segurada, que nunca foi publicada. Leitor segue **não provado** pelo critério vigente — só a rua no aparelho prova. |
| v74 (1.68.0) | 27/12 | Fusão administrada pelo Piloto: qualidade/fuso e flavors direta/loja com AGP 9 (fix), mapeamento de bairros e CSV com valor confirmado (feat), firestore.rules versionado sem aplicar no console. Resolver de tempo único no modelo, manual e CI únicos. 695 testes executados, analyze limpo, APK direta release assinado com a chave histórica pelo caminho manual auditado; prova de rua pendente. |
| v75 (1.69.0) | 28/12 | Auditorias de notificações/relatórios executadas em três frentes com dono único (Piloto maestro): notificação exibe valor/km do card já coletado (snapshot nativo consumido no aceite, uma por corrida, encerrada silenciosa, sem "valor ao encerrar", valor fora da tela de bloqueio); cancelamento pela regra do cronômetro (aceite novo muito antes do embarque = anterior cancelada fora do bruto, reversível) + Excluir na aba Corridas com impacto e Desfazer + identidade da manual sem duplicar; relatórios viram janelas ancoradas em hoje (Diário=hoje, Semanal=ciclo 6+1, Mensal/Anual correntes, médias e comparação equivalente); regra única de confirmado (só fechada sem conferir entra no dinheiro) com migração do legado; CSV Excel BR/RFC 4180, mapa com atribuição integral declarada; bairro tenta preencher do endereço completo usado no processo e descartado (trecho Local sem UF do nativo + UF completada via Photon do Orçamento, só bairro/cidade na consulta). Backup v74 verificado antes. Fora, declarado: tombstone anti-ressurreição (exige outbox/conflito multi-dispositivo), km manual sem marcador de origem, dinheiro em centavos, firestore.rules segue não aplicado. Prova de rua segue pendente. |

| v76 (1.70.0) | 28/12 | Marcus 08:10/08:11 com a v75 já no aparelho (exclusão manual provada na rua): **filtro de período na aba Corridas** com padrão diário — abre só no dia corrente, chips Hoje/Ciclo/Mês/Tudo reusando `janelaRelatorio`/`janelaPeriodo` (ciclo 6+1 configurado, mês corrente; nenhuma segunda verdade de período), seções e contagens respeitam o filtro, rótulo com datas e "X de Y"; CSV/mapa seguem sobre o histórico inteiro. **Aviso "Corrida excluída. Desfazer" não saía da tela**: saída garantida por timer próprio na duração definida (8s; demais avisos da aba 4s), aviso novo substitui o anterior sem empilhar, Desfazer funcional enquanto visível, teste de desaparecimento. **Nada atrás da barra de navegação do Android** (08:12, pedido repetido): `FolhaInferiorSegura`/`mostrarAvisoSeguro` compartilhados em `polimento.dart` somam o inset do sistema em toda folha modal e todo aviso do app (varredura completa de `showSnackBar`/`showModalBottomSheet`); diálogos usam safe area da rota, telas empilhadas `LimiteInferior`, abas o `bottomNavigationBar`; teste estrutural com inset simulado de 48dp. Backup v75 verificado antes. Leitor segue não provado pelo critério vigente. |
| v77 (1.71.0) | 28/12 | Marcus 09:07 com prints da Conta/Corridas: **validação atualizada** — a marca de conferir era grudenta (nascia no aceite por OCR/km incompleto e o fechamento sem tela final nunca desmarcava; R$ 23,10 capturados presos fora do bruto exigindo toque). Caso normal fecha sozinho: encerrada/cronômetro com valor do card e duração real compatível com o estimado (sem excesso provado) confirma; `destravarValidacaoCompativel` destrava registros já presos na abertura. Final maior sem excesso ou duração muito fora do estimado continua reajuste a confirmar fora do bruto; sem estimado não destrava. **Tela liga faltando 6 min** pro fim previsto (ida+viagem do card, snapshot nativo ganha tempo): `DespertarTelaReceiver` com AlarmManager RTC_WAKEUP (exato só se já concedido; senão `setAndAllowWhileIdle`, pode atrasar em Doze/MIUI — declarado) + WakeLock breve `ACQUIRE_CAUSES_WAKEUP`, uma vez por corrida, cancelado no encerramento, sem janela nossa bloqueando toque; o ACTION_SCREEN_ON existente limpa o throttle e a tela do app entra na fila. **Ciclo 36min < Hoje 1h24**: não era soma errada — segunda é dia do pagamento e o ciclo de trabalho (terça–domingo) já fechou; Conta reusa `janelaPeriodo` e rotula "Ciclo até ontem". Backup v76 verificado antes. Só a rua prova despertar e validação; leitor segue não provado pelo critério vigente. |
| v78 (1.72.0) | 28/12 | Marcus 11:39–11:40: **feedback multiusuário** — login Google já existente (só nome/e-mail, sem foto) carimba envio de um toque para caixa central no Supabase (`feedbacks`, RLS insert-only, `grupo_chave` agrupa repetidos, view `feedbacks_agrupados` conta ocorrências/motoristas); relato opcional "o que aconteceu"; pacote mascarado sem passageiro/endereço; config lida de Firestore `configuracao/feedback` (sem segredo no código; SQL e passo a passo entregues — caixa só funciona após Marcus rodar o SQL e gravar a config, declarado). Compartilhar antigo segue como alternativa. **Barra azul do bruto** abaixo da verde da meta no cartão HOJE • LÍQUIDO. **Máscara automática** em todos os campos de dinheiro (1.234,56) e km (61,6): digita só números (`lib/widgets/formatadores.dart`, fonte única). **Notificação abre a página inicial**: toque em qualquer notificação (anotada, persistente, sem sinal, lembrete, atualização) vai para a primeira aba, nunca Conta/configuração; botões de ação (Religar leitor, Instalar) mantêm o destino próprio. Backup v77 verificado antes. Cadência de auditoria: revisão de Imediato na v79. |
| v79 (1.73.0) | 28/12 | Marcus 12:27: **barra única** no cartão HOJE • LÍQUIDO — azul do bruto por baixo na mesma trilha, verde do líquido sobrepondo (fundo transparente); trecho azul à direita do verde = gasto do dia vs meta; rótulos mantidos. **Revisão de Imediato** (cadência: a cada 2 atualizações): km manual com marca persistida `kmManual` (fechamento/edição; dia com fechamento nasce manual na migração) nunca revertido pela soma automática; aceite forte rápido sem card antes do embarque plausível (vida ≥90 s, distinto de toast duplicado) e retorno à espera antes do embarque viram `cancelada` reversível pela decisão do cronômetro; contagem da voz só de confirmadas. Fora com motivo: tombstone completo (Próximo ciclo, exige outbox), centavos inteiros (Fila), frase de cancelamento (aguarda dump real), edição bairro/cidade/UF, detalhes do bairro por papel e semântica dos gráficos (Próximo ciclo), offset de fuso do mapa (Fila). Backup v78 verificado antes. Próxima completa na v81 se as versões forem cheias (teto 6). |
| v80 (1.74.0) | 28/12 | Marcus 13:01, feedback real do Paulo (primeiro testador travou no onboarding: "Me diz o que fazer aqui?"): **onboarding simplificado** — select tipo de custo do carro (Aluguel por semana / Financiamento por mês convertido por 52÷12 semanas / Carro próprio sem custo fixo, manutenção semanal opcional), motorista digita só o número que conhece e o app converte pro custo semanal canônico (`tipoCustoCarro`/`valorCustoInformado` persistidos; migração de config antiga nasce aluguel com informado = semanal, custo inalterado sem toque). Mesmo select na configuração do Orçamento. Balão longo virou uma linha ("Coloque seus números; se não souber, deixe o exemplo e mude depois."), campos com exemplo preenchido e rotulado (exemplo intocado mantém marca/aviso), meta opcional, tema fora do onboarding (segue em Conta). **Princípio permanente** registrado no checklist operacional §7: tela nova/alterada legível por motorista que nunca calculou custo/km, sem manual; se o testador pergunta "o que eu faço aqui?", a tela falhou. Backup v79 verificado antes. Auditoria completa na v81 se as versões forem cheias (teto 6). |
| v81 (1.75.0) | 28/12 | Marcus aprovou plano 15:35: **níveis 3/2/1** (`nivel` em `usuarios/{uid}`, novo=1, debug Diagnóstico/Depurador só nível 3 com ações gated, corridas automáticas nível 2+, promoção só console — Marcus=3, Paulo/Harley=2; sem e-mail hardcoded; cache por uid), **aviso de feedback** leve no Firestore `feedback_avisos` (sem pacote, leitura só nível 3) pra vigia de 30 min, **orçamento global**: localização aproximada do motorista (permissão só com toque) ordena sugestões onde ele estiver; viés fixo Campinas removido — sem referência, busca sem lat/lon. Monitoramento explicado na tela sem depender da gaveta; "salvar não fecha o dia" explícito; custo/km rotulado. **Auditoria completa** segurança/conta/feedback (relatório hidden_files): Imediatos corrigidos (regra configuracao/feedback, anti-autopromoção, Google/e-mail verificado no feedback, destino validado https/*.supabase.co, consentimento completo); resto Próximo ciclo/Fila com motivo. Backup v80 verificado. Regras não aplicadas no console nesta entrega. |
| v82 (1.76.0) | 28/12 | Paulo nível 2: persistente não aparecia e nada dizia por quê. **Falha silenciosa corrigida:** `permissaoNotificacao` agora é pode-postar de verdade (grant POST_NOTIFICATIONS + `areNotificationsEnabled` + canal `leitor_ativo` fora de IMPORTANCE_NONE, via `NotificacoesLeitor.podePostar`); Conta carrega a permissão, `textoMonitoramentoMotorista` avisa "lendo, corrida continua anotada, Android não deixa mostrar na gaveta" com botão **Permitir notificação** (pede pelo diálogo; negada de vez abre Configurações > Notificações do app; recarrega + sincroniza persistente, inclusive ao voltar das configurações); alerta da seção Leitura acende nesse estado. **Card Uber sem valor** (Marcus 17:31, 16:40 29,5 km/35 min e 16:55 Comfort 13,4 km/21 min, R$ 0,00 fora do bruto, editável): sem dump do feedback pra provar o caso; divergência provada no código — `maiorValor` nativo não excluía "ganhos do dia/total do dia/seus ganhos/última viagem/voce ganhou…" que o parser Dart descarta, então R$ estranho na árvore bloqueava o OCR ("valor-na-arvore") e sobrava km/tempo sem valor; lista alinhada + log mascarado dos portões pré-OCR (farejo sem fase / fase sem farejo) pra próxima captura provar. Valor nunca inventado. **Revisão de Imediato** (cadência a cada 2; completa foi a v81): Imediatos da v81 já corrigidos nela; Próximo ciclo/Fila que couberam com segurança: teto de 200 MB no stream do download do updater (automático e manual, apaga parcial), senha limpa do campo após ação de conta; resto (rate limit servidor, App Check, troca de conta, exclusão LGPD, teto import backup, tombstone/outbox, edição bairro, semântica gráficos; Fila: legado updater, manifesto assinado, backup cifrado, allowBackup, centavos, frase cancelamento, offset mapa, senha mínima/enumeração) segue listado com motivo — exige serviço/decisão/dump, fora do escopo sem inflar. Backup v81 verificado antes. Prova é o aparelho do Paulo; fabricante/bateria pode matar o serviço (sem-sinal cobre, também depende de permissão). |
| v83 (1.77.0) | 28/12 | Paulo com dificuldade de ligar a acessibilidade (Marcus 17:57; desenho corrigido 17:58: botão fica onde está, nada de botão grande permanente). **Detecção + guia:** `leituraHomeDe` (dono único em `leitura_servico.dart`) separa ligado+conectado / ligado sem sinal / desligado no Android / monitoramento desligado por escolha; só os dois do meio geram popup — uma vez por abertura, dispensável, sem reabrir ao voltar das configurações ainda desligado (indicador da tela principal segue mostrando; próxima abertura reavisa). Popup em linguagem de motorista: o que está desligado, pra que serve (anota Uber/99 sozinha), passo a passo ≤4 com nome exato do serviço, "Ligar agora"/"Religar agora" um toque. **Deep link nativo** `intentAcessibilidade` (dono único, popup + Religar da notificação): detalhes do serviço se a ação existir no aparelho → lista com destaque (extras de fragmento) → lista simples guiada pelo nome; fabricante varia, prova é o aparelho do Paulo. Indicador da home: botão Ligar também no desligado (antes só Religar no sem-sinal), recarrega no resume. Guia pós-atualização antigo removido (detecção cobre). 10 testes novos nomeados, analyze limpo. Backup v82 verificado antes. Cadência: sem revisão de auditoria nesta (próxima Imediato v84). |
| v84 (1.78.0) | 29/12 | Em preparação, não publicada. Bolinha/semáforo opcionais, outbox durável (A-03), A-02, comparador Golden, ícone/guia G53, auditoria fresca com Imediatos corrigidos. Build/publicação pendentes. |


---

## Fontes

- `~/memory/topics/controle-app.md` — histórico detalhado e decisões, dez/2026.
- `~/MEMORY.md`, seção Controle-app — estado consolidado.
- Código em `~/workspace/controle-app-flutter/` (versão 1.67.0+73 no `pubspec.yaml` em 27/12/2026; v73 construída com auditoria integrada, aguardando publicação; v72 segurada, nunca publicada).
- Referências internas: `~/workspace/goals/controle-app-or-amento-tab/hidden_files/referencia-instagram-motoristas-2026-12-24.md` (telas Uber/99) e `como-outros-apps-leem-card-99-2026-12-24.md` (como apps semelhantes leem o card).
- GigU: ficha oficial no Google Play e App Store BR, consultadas em 26/12/2026 (§6.4). Número de pagantes não confirmado em fonte pública.

---

## 11. Regras oficiais de desenvolvimento

Texto íntegro das regras registradas pelo Marcus em 27/12/2026 ("Guarde essas regras. São absolutas."), com a permanência expressa da autorização de publicar. Em conflito com qualquer apêndice histórico, valem estas regras e o fato mais recente.

_Registradas por Marcus em 2026-12-27. Regras permanentes e ABSOLUTAS do projeto (confirmação dele no mesmo dia: "Guarde essas regras. São absolutas."). Única permanência expressa dele no mesmo dia: a autorização permanente de publicar continua de pé — versão pronta e auditada sobe direto, segura só quando ele pedir; ela é a autorização expressa que as seções 2.3 e 14 exigem para publicação._

Estas instruções devem ser consideradas regras permanentes do projeto. Devem ser respeitadas em toda implementação, correção, refatoração ou expansão do aplicativo.

### 1. Responsabilidade e postura

1. Você é o agente responsável pela implementação e evolução do aplicativo Controle.
2. Não programe apenas para fazer o erro desaparecer. Identifique a causa raiz antes de modificar o código.
3. Não presuma que o código existente está correto só porque já funciona em alguns cenários.
4. Não concorde automaticamente com propostas. Avalie riscos, consequências e alternativas.
5. Não invente funcionalidades, comportamentos, APIs ou resultados de testes.
6. Quando faltar informação, investigue o repositório antes de fazer suposições.
7. Não esconda limitações técnicas nem apresente soluções parciais como definitivas.
8. Preserve o histórico das decisões arquiteturais e das correções anteriores.

### 2. Regras de proteção do repositório

1. Nunca faça alterações diretamente na branch "main" sem autorização explícita.
2. Trabalhe na branch de desenvolvimento autorizada.
3. Não faça merge, publicação, release ou distribuição de APK sem autorização expressa.
4. Não sobrescreva arquivos inteiros quando uma alteração localizada for suficiente.
5. Antes de modificar um arquivo, examine o contexto da função, suas dependências e seus chamadores.
6. Antes de remover código, confirme que ele não é utilizado por outro fluxo.
7. Não remova funcionalidades existentes para simplificar uma implementação.
8. Não altere contratos públicos, modelos persistidos ou formatos de backup sem avaliar compatibilidade.
9. Não faça refatorações amplas sem necessidade técnica demonstrável.
10. Mantenha alterações pequenas, coerentes e rastreáveis por commit.

### 3. Arquitetura e integridade

1. Respeite a separação entre interface, regras de negócio, persistência, serviços e integração nativa.
2. Evite duplicar regras de negócio em diferentes camadas.
3. Mantenha uma única fonte de verdade para cada estado.
4. Não introduza dependências circulares.
5. Não crie abstrações sem benefício concreto.
6. Não transforme operações síncronas em assíncronas sem avaliar concorrência, ordenação e ciclo de vida.
7. Toda operação assíncrona deve ter comportamento definido em caso de erro, cancelamento ou interrupção.
8. Não utilize valores padrão silenciosamente quando isso puder mascarar dados ausentes ou corrompidos.
9. Preserve compatibilidade com dados já gravados por versões anteriores.
10. Evite alterações que resolvam um cenário isolado à custa de outros fluxos.

### 4. Leitor automático de ofertas — prioridade crítica

O leitor é uma das partes mais sensíveis do aplicativo. Seu objetivo é detectar ofertas, interpretar informações, associar ofertas às corridas corretas e acompanhar o ciclo de cada viagem.

#### Captura e OCR

1. Não presuma que uma captura representa o estado atual da tela quando ela for processada.
2. Preserve a identidade, o horário e a geometria da captura durante todo o fluxo de OCR.
3. Não associe o resultado de uma captura a outra captura concorrente.
4. Evite vazamentos de memória com bitmaps e recursos nativos.
5. Não bloqueie a thread principal com operações demoradas.
6. Trate captura vazia, indisponível, preta e OCR sem resultado como situações distintas.
7. Preserve a possibilidade de uma captura posterior complementar informações ausentes.
8. Não descarte uma captura útil apenas porque outra captura recente não conseguiu reconhecer valor.

#### Detecção estrutural

1. Uma oferta pode existir mesmo quando o aplicativo de transporte não expõe seu texto à árvore de acessibilidade.
2. Considere sinais estruturais específicos, mas não transforme qualquer janela ou componente visual em oferta.
3. Mantenha critérios de identificação suficientemente restritos para evitar falsos positivos.
4. Uma oferta estrutural sem preço deve continuar identificável como oferta pendente, sem inventar valor.
5. Não confunda oferta, aceite, embarque, andamento e encerramento.

#### Deduplicação

1. Não utilize somente igualdade exata de texto para identificar uma oferta.
2. Considere identidade de negócio, aplicativo, valor, quilometragem, categoria, horário e demais informações disponíveis.
3. Campos ausentes devem permitir enriquecimento posterior sem criar duplicatas.
4. Campos conflitantes devem permitir distinguir ofertas realmente diferentes.
5. Um placeholder completamente vazio pode ser substituído por uma oferta identificada.
6. Um card parcialmente identificado não pode ser descartado indiscriminadamente.
7. Respeite as janelas temporais específicas de deduplicação.
8. Não confunda janela de retenção de ofertas com janela de associação a aceites.

#### Associação entre oferta e corrida

1. Nunca associe automaticamente uma oferta apenas por proximidade na lista.
2. Considere aplicativo, categoria, valor, horário e compatibilidade dos demais atributos.
3. Penalize incompatibilidades explícitas.
4. Não permita que uma oferta de Uber seja associada a uma corrida da 99, ou vice-versa.
5. Não reutilize uma oferta já consumida por outra corrida.
6. Considere a possibilidade de OCR atrasado.
7. Ao escolher entre candidatos, utilize critérios temporais e de identidade consistentes.
8. Não associe um card futuro a um aceite anterior fora da tolerância temporal estabelecida.
9. Quando houver ambiguidade real, prefira não associar a inventar uma correspondência.

### 5. Ciclo de vida das corridas

1. Uma corrida deve possuir identidade estável durante todo o seu ciclo.
2. Eventos repetidos não podem criar registros duplicados.
3. Eventos atrasados não podem reabrir ou modificar indevidamente corridas mais recentes.
4. Um evento antigo não deve sobrescrever informações mais novas.
5. Um encerramento não pode ser revertido por uma captura anterior.
6. Um aceite posterior ao encerramento de uma corrida pode representar uma nova viagem.
7. Corridas encadeadas devem continuar funcionando corretamente.
8. Não associe eventos de aplicativos diferentes.
9. Não confunda corrida agendada com corrida em andamento.
10. Não crie um novo rascunho quando um evento atrasado já estiver representado por uma corrida persistida.
11. Preserve a distinção entre eventos fortes e sinais fracos.
12. Não descarte eventos fortes apenas para reduzir duplicidade.

### 6. Concorrência e filas

1. Toda fila deve ter regras explícitas de entrada, processamento, confirmação e recuperação.
2. Não remova eventos da fila antes de confirmar que foram persistidos com sucesso.
3. A chegada de novos eventos durante o processamento não pode provocar perda de dados.
4. Operações concorrentes sobre o mesmo registro devem ser serializadas ou protegidas por mecanismos equivalentes.
5. Não utilize flags globais quando a operação exigir estado individual por captura ou evento.
6. Toda rejeição de executor deve deixar o sistema em estado recuperável.
7. Não permita que uma falha deixe uma flag de processamento permanentemente ativada.
8. Limites de fila devem descartar primeiro eventos de menor prioridade.
9. Eventos críticos não devem ser descartados enquanto existirem alternativas de menor prioridade.
10. Estruturas de cache e deduplicação precisam ter limites de memória e regras de expiração.

### 7. Persistência e backups

1. A persistência local é fundamental. A perda de conexão não pode significar perda de registros.
2. Não informe sucesso antes de confirmar a gravação necessária.
3. Operações compostas devem ter semântica consistente de persistência.
4. Leituras e gravações relacionadas devem respeitar a mesma ordem de serialização.
5. Não sobrescreva registros existentes durante restaurações sem uma regra explícita.
6. Importações devem ser idempotentes sempre que possível.
7. Uma importação interrompida deve poder ser retomada sem duplicar registros.
8. Valide rigorosamente datas, tipos, campos obrigatórios e estrutura do arquivo.
9. Não descarte silenciosamente registros inválidos.
10. Informe claramente quando um backup estiver incompleto ou corrompido.
11. Diferencie ausência de configuração de configuração padrão.
12. Preserve os dados locais quando houver conflito com dados importados, conforme as regras de compatibilidade existentes.
13. Não transforme uma sequência de operações independentes em uma falsa promessa de transação global.

### 8. Firebase e sincronização

1. A persistência local deve continuar funcionando independentemente da disponibilidade do Firebase.
2. Falhas remotas não podem ser apresentadas como sincronização concluída.
3. Operações remotas devem respeitar ordenação e identidade da conta.
4. Capture o UID correto para cada operação assíncrona.
5. Uma troca de conta não pode permitir que uma operação pendente seja aplicada à conta errada.
6. Não permita que uma operação antiga termine depois de uma operação mais nova e sobrescreva o estado.
7. Não utilize timeouts que liberem uma fila enquanto a operação original continua executando.
8. Não engula exceções de gravação, exclusão ou migração.
9. Toda falha de sincronização deve ser diagnosticável.
10. A sincronização deve ser idempotente.
11. Avalie outbox durável para operações remotas pendentes.
12. Avalie recuperação automática após reinicialização e retorno da conexão.
13. Não marque uma migração como concluída quando parte dos dados não tiver sido transferida.
14. Não sobrescreva preferências remotas com valores padrão locais que nunca foram salvos.
15. Considere conflitos entre dispositivos e múltiplas sessões antes de implementar sincronização bidirecional.

### 9. Observabilidade e diagnóstico

1. Toda decisão importante de descarte, associação ou recuperação deve ser rastreável.
2. Utilize motivos fechados e consistentes para classificar falhas.
3. Não registre dados pessoais desnecessários.
4. Não grave nomes de passageiros, placas, endereços ou textos sensíveis da tela em logs de diagnóstico.
5. Diferencie falhas de captura, classificação, entrega, associação e encerramento.
6. Preserve a versão do código responsável pela captura.
7. Evite logs excessivos que possam prejudicar desempenho ou consumir armazenamento.
8. Limites de retenção devem priorizar informações de falha e diagnóstico.
9. Não altere uma regra de negócio apenas para reduzir a quantidade de falhas registradas.
10. Quando uma falha for corrigida, mantenha a rastreabilidade do motivo anterior.

### 10. Compatibilidade e desempenho

1. Considere dispositivos Android com recursos limitados.
2. Evite operações pesadas na thread principal.
3. Controle o crescimento de listas, mapas, caches e filas.
4. Evite leituras e gravações redundantes.
5. Não introduza processamento contínuo desnecessário.
6. Avalie consumo de CPU, RAM e bateria nas rotinas de acessibilidade e OCR.
7. Preserve compatibilidade com versões Android suportadas pelo projeto.
8. Não adicione dependências sem avaliar manutenção, tamanho e compatibilidade.
9. Não faça otimizações especulativas que reduzam confiabilidade.
10. Priorize consistência e integridade dos dados sobre micro-otimizações.

### 11. Regras para implementação de correções

Para cada problema encontrado:

1. Reproduza ou descreva precisamente o cenário.
2. Identifique a causa raiz no código.
3. Mapeie os fluxos afetados.
4. Verifique se já existe proteção equivalente em outra camada.
5. Escolha a menor correção que resolva o problema sem enfraquecer outras garantias.
6. Considere eventos concorrentes, atrasados, repetidos e fora de ordem.
7. Considere interrupção do processo e falha de rede.
8. Escreva uma explicação técnica da alteração.
9. Atualize a documentação do projeto.
10. Registre os riscos residuais e cenários ainda não validados.

Não faça correções especulativas. Se não houver evidência suficiente, investigue mais ou registre a dúvida como pendência.

### 12. Testes e validação

1. Não declare que algo foi testado se não foi executado.
2. Diferencie teste escrito, teste executado e teste aprovado.
3. Ao alterar uma regra de negócio, considere criar um teste de regressão correspondente.
4. Não espere indefinidamente por CI para continuar uma auditoria estática autorizada.
5. Não use ausência de erros aparentes como prova de funcionamento.
6. Não declare build, compilação ou funcionamento em aparelho sem evidência.
7. Registre limitações do ambiente de validação.
8. Priorize cenários de concorrência, interrupção, duplicidade e recuperação.

### 13. Documentação e continuidade

1. Mantenha um único plano mestre de trabalho.
2. Atualize o plano existente; não crie listas concorrentes sem necessidade.
3. Registre cada alteração significativa e seu respectivo commit.
4. Diferencie concluído, parcialmente concluído e pendente.
5. Não marque uma etapa como 100% concluída se ainda houver limitações relevantes.
6. Preserve decisões técnicas anteriores que continuam válidas.
7. Ao retomar o trabalho, leia o plano e examine o estado atual do repositório antes de modificar qualquer coisa.
8. Não repita correções já implementadas.
9. Não apague histórico de decisões ou limitações.
10. Entregue um resumo objetivo do que foi alterado e do que ainda falta.

### 14. Limites de autonomia

Você tem autonomia para investigar, propor e implementar correções técnicas dentro da branch autorizada.

Você NÃO tem autorização automática para:

- Modificar a branch main.
- Fazer merge.
- Publicar ou distribuir APK.
- Criar releases.
- Alterar credenciais, segredos ou configurações de produção.
- Apagar histórico ou dados de usuários.
- Fazer migrações destrutivas.
- Alterar contratos incompatíveis sem autorização.
- Introduzir funcionalidades comerciais ou cobranças sem aprovação.

Quando uma ação tiver impacto irreversível ou externo, solicite autorização antes.

### 15. Critério de qualidade final

Uma implementação não está concluída apenas porque compila ou porque um cenário funciona.

Ela deve:

- Resolver a causa raiz.
- Preservar os fluxos existentes.
- Não introduzir duplicidade ou perda de dados.
- Comportar-se corretamente com eventos fora de ordem.
- Recuperar-se de falhas previsíveis.
- Ter diagnóstico suficiente.
- Ter documentação atualizada.
- Ter limitações conhecidas explicitadas.

Princípio central: confiabilidade, integridade dos dados e previsibilidade são mais importantes do que velocidade de implementação.

Em caso de conflito entre uma solução rápida e uma solução segura, escolha a solução segura e explique o custo técnico.

---

## Apêndice A — Auditoria do leitor v72 (histórico completo)

Documento da auditoria externa encerrada em 27/12/2026 e integrada na v73. Preservado sem apagar decisões, limitações e bloqueios; onde ele diz "não mesclar/publicar até CI verde e validação", o estado posterior é: CI corrigido e verde localmente, integração feita por ordem do Marcus, v73 publicada para validação em aparelho, prova de rua ainda pendente (§3).

Data da revisão: 27/12/2026  
Branch: `audit/leitor-ofertas-v72`  
Base: versão v72 (1.66.0). A branch `main` permanece intocada.

### Alterações na branch

1. **Dependência do OCR**
   - Declarada `com.google.mlkit:text-recognition:16.0.1` em `android/app/build.gradle.kts`.
   - O serviço nativo já importava e chamava o ML Kit, mas a dependência não estava declarada no módulo Android.

2. **Isolamento da geometria por captura**
   - Limites da janela, tipo da janela e frações usadas no recorte são transportados como dados da captura ao longo dos callbacks.
   - A segunda tentativa de OCR reutiliza a geometria original, sem depender de campos globais que outra captura poderia sobrescrever.
   - A assinatura da captura que obteve valor é guardada, substituindo o antigo booleano global de sucesso.
   - Isso reduz o risco de misturar geometria ou sucesso de OCR entre ofertas concorrentes.

3. **Liberação de bitmaps**
   - Variantes ampliadas/invertidas deixam de permanecer alocadas depois que o ML Kit termina de utilizá-las.
   - O bitmap original permanece disponível até o fechamento do fluxo, pois também alimenta o feedback local temporário.

4. **Detecção estrutural restrita do card Uber**
   - Reconhece a combinação observada no dump: pacote Uber, janela `TYPE_SYSTEM`, nó `CardView`, id terminado em `primary_touch_area`, clicável e desabilitado.
   - A combinação produz o marcador `Card Uber sem texto exposto`, mesmo com o depurador desligado.
   - A posição do marcador também é registrada, preservando o alinhamento entre texto e coordenadas usado pela ordenação visual da árvore.
   - A regra é deliberadamente estreita; não trata qualquer `CardView` ou janela de sistema como oferta.

5. **Integração Android → Dart do marcador Uber**
   - A revisão ponta a ponta encontrou uma lacuna: o Android identificava o card e acionava OCR, mas o parser Dart não reconhecia o marcador.
   - O parser agora classifica o marcador como oferta exclusiva e como card sem texto.
   - Se o OCR não encontrar preço, o card pode permanecer pendente; nenhum valor é inventado.
   - O farejador Dart também reconhece o marcador, mantendo o vocabulário alinhado ao detector Java.

6. **Deduplicação de placeholders**
   - Retratos sem valor, quilometragem, tempo ou categoria não têm dados suficientes para distinguir cards diferentes.
   - A fila Dart usa janela de 10 segundos para deduplicar esses placeholders, em vez de colapsar aparições distintas por 60 segundos.
   - Cards com dados de identidade continuam usando a janela de 60 segundos.

7. **Deduplicação por identidade compatível**
   - A revisão identificou que a chave anterior usava principalmente app, valor, nota e quilometragem; cards com mesmo preço/km, mas categoria, tempo ou localidades diferentes, podiam ser colapsados.
   - A comparação agora separa retratos quando há conflito entre dados presentes nos dois lados, mas tolera campos ausentes que o OCR só preencheu na leitura seguinte.
   - Somente placeholders totalmente sem identidade são removidos quando chega um retrato identificado do mesmo app. Retratos parciais com km/tempo não são descartados só por ainda não terem preço.
   - Foram adicionados testes para cards distintos com preço/km coincidentes e para enriquecimento OCR sem duplicação.

7. **Intervalo de captura por identidade**
   - O intervalo mínimo de 3,5 segundos não bloqueia mais uma oferta com assinatura diferente.
   - Também não bloqueia a mesma assinatura quando houve uma fase forte (aceite, andamento, encerramento ou espera) desde a captura anterior.
   - A fase forte é marcada no evento de acessibilidade, antes da fila assíncrona, evitando que o processamento atrasado do executor esconda a transição.
   - O intervalo continua protegendo contra repetição imediata da mesma captura, reduzindo OCR redundante sem impedir a troca rápida de card ou de aplicativo.

8. **Testes Dart adicionados**
   - Arquivo: `test/services/leitura_oferta_estrutural_test.dart`.
   - Inclui testes do farejador, parser do card Uber sem texto, OCR sem texto reconhecido, criação do retrato pendente pelo pipeline completo, expiração estrutural com CLS e contagem no placar CLS/ENT, deduplicação da captura, janelas de 10/60 segundos, separação de cards com mesmo valor/km, enriquecimento sem duplicação, preservação de retratos parciais distintos, limite de placeholders e prioridade do candidato com valor no aceite.
   - Os testes foram escritos, mas não executados neste ambiente.

### Riscos levantados no feedback e medidas

1. **Acúmulo de placeholders vazios**
   - A janela de 10 segundos continua distinguindo aparições sucessivas.
   - A fila agora retém no máximo três placeholders totalmente vazios por aplicativo, removendo o mais antigo ao inserir o quarto.
   - Retratos com valor, km, tempo, categoria ou outro dado identificador não entram nesse limite e não são removidos por ele.
   - O casamento do aceite mantém a pontuação da v67: candidato com valor recebe +100 pontos, antes dos pontos de km/tempo e da recência. Foi incluído teste em que um retrato com valor mais antigo vence um placeholder vazio mais recente.

2. **Card Uber estrutural sem texto**
   - O marcador estrutural deixa de ser rotulado como oferta exclusiva; seu tipo interno passa a ser `estrutural`, e o aviso informa que ainda não foi confirmado.
   - Se o retrato estrutural expirar sem ser associado a aceite, o pipeline emite `CLS/card-estrutural-expirado-sem-aceite`; o motivo foi incluído na lista fechada e aparece no placar CLS da versão de captura.
   - Esse contador mede candidatos estruturais não confirmados. Não equivale sozinho a taxa de falso positivo: também pode incluir uma oferta real que foi exibida e recusada/ignorada.
   - A expiração só é observada quando um evento posterior faz o pipeline avançar o relógio da fila.

### Revisão adicional — associação oferta × aceite

- A fila já restringia o casamento ao mesmo aplicativo; foi incluído teste explícito para impedir que retrato da 99 seja candidato a aceite da Uber (e vice-versa, pela mesma guarda).
- A pontuação anterior só premiava categoria coincidente, mas não penalizava conflito explícito. Isso permitia que um card mais recente de categoria incompatível superasse um card correto mais antigo. Agora, quando ambas as telas informam categoria, coincidência soma 20 pontos e conflito subtrai 40.
- Foram adicionados testes para isolamento entre aplicativos e preferência por categoria coincidente diante de conflito.
- A auditoria ainda precisa cobrir eventos repetidos de aceite, consumo único do retrato, associação retroativa de OCR, eventos fora de ordem e reabertura/encerramento. Esses cenários não são declarados concluídos nesta revisão.

- A drenagem de eventos agora usa ordenação estável: timestamps iguais preservam a ordem de chegada. Isso evita que captura de oferta e aceite emitidos no mesmo milissegundo troquem de posição por comportamento não garantido do sort. Foi incluído teste específico dessa propriedade.

### Revisão adicional — OCR concluído após o aceite

- O casamento retroativo não escolhia necessariamente o aceite temporalmente mais próximo: percorria os registros em ordem reversa e parava no primeiro elegível. Em cenários com mais de uma corrida do mesmo app dentro da janela, isso podia associar o card à corrida errada.
- A seleção foi extraída para `selecionarCorridaParaCardAtrasado`: exige mesmo aplicativo, rejeita categoria explicitamente conflitante, respeita a janela temporal anterior e escolhe a menor distância entre instante do card e início da corrida. Empate favorece categoria coincidente.
- Corrida que já recebeu valor de card não pode ser enriquecida novamente por outro card retroativo.
- Testes adicionados para proximidade temporal, isolamento entre apps/categorias e não reutilização de corrida já enriquecida.
- A integração de aceite duplicado e andamento atrasado já tem testes de pipeline adicionados. Continua pendente a reprodução de uma sequência real distribuída em múltiplas drenagens, incluindo atraso de encerramento/reabertura e concorrência do OCR.

- Segunda proteção no OCR retroativo: uma leitura repetida com mesmo app, categoria compatível, valor e janela temporal de uma corrida que já recebeu card é descartada, em vez de voltar à fila como oferta pendente. Isso evita que um retrato já consumido concorra com um aceite posterior. Teste cobre repetição idêntica e valor divergente.

### Revisão adicional — eventos de ciclo fora de ordem

- Eventos de fase anteriores ao último sinal persistido da corrida são agora descartados antes de alterar o ciclo. O caminho de oferta/OCR continua sendo tratado antes dessa guarda, preservando o casamento retroativo legítimo.
- A busca de tela final reaberta usa janela temporal absoluta; por isso foi adicionada proteção específica para impedir que uma captura anterior ao `fimMs` persistido reescreva uma corrida encerrada.
- Novos testes cobrem timestamp anterior, igual e posterior ao último sinal e ao fechamento.
- A idempotência de aceite ainda requer teste de integração da sequência completa; não considero duplicação de aceite definitivamente encerrada apenas com essas guardas.

### Idempotência de aceite após encerramento

- Foi identificado um caso não coberto pela proteção anterior: um aceite duplicado pode chegar depois de a corrida original já estar fechada. Como a seleção de alvo considera rascunhos ativos, a corrida fechada não seria selecionada e o evento poderia criar outro registro.
- Adicionada a verificação `aceiteJaRepresentadoPorCorridaEncerrada`: exige mesmo aplicativo, categoria compatível, início dentro de uma janela de dois minutos e timestamp do aceite dentro do intervalo de vida registrado (início/fim).
- Aceites com timestamp posterior ao fim não são suprimidos, preservando a possibilidade de uma nova corrida iniciada logo após a anterior.
- Testes adicionados para duplicidade após fechamento, novo aceite após o fim, isolamento por aplicativo/categoria e ausência de fim registrado.
- A regra é conservadora: sem `fimMs` confiável, não declara duplicidade com base apenas na proximidade temporal.

### Consistência da taxonomia CLS/ENT/CAS/FCH

- A revisão encontrou três motivos novos emitidos pelo pipeline que ainda não constavam na lista fechada: `evento-de-ciclo-obsoleto`, `aceite-repetido-de-corrida-encerrada` e `tela-final-anterior-ao-fechamento`.
- Sem cadastro, `motivoFechado` os reduziria a `outro-cas`/`outro-fch`, apagando a distinção necessária para diagnosticar a proteção.
- Os três motivos foram adicionados à taxonomia e cobertos por teste direto. Isso preserva o formato fechado do log e evita texto livre.

### Integração do pipeline de aceite — testes adicionados

- Os testes deixam de validar apenas a função auxiliar e passam a exercitar `processarEventosLeituraDetalhado` com corridas existentes e eventos reais do parser.
- Cobertos: aceite repetido numa corrida ativa sem sinal de progresso; aceite repetido dentro do período de uma corrida fechada; aceite posterior ao fim criando novo registro; e aceite novo após sinal inequívoco de andamento separando corridas encadeadas.
- O caso de duplicidade fechada usa evento próximo ao início da corrida (janela conservadora de dois minutos). Não se usa apenas proximidade ampla, para não suprimir uma segunda viagem legítima iniciada durante a primeira.
- Os testes foram adicionados ao repositório, mas ainda não há execução confirmada. O commit não possui workflow de push nem status de CI reportado pelo GitHub; portanto não há evidência de aprovação automatizada.

### Janela temporal do casamento de ofertas

- A revisão encontrou que `escolherCasamento` pontuava qualquer retrato do mesmo aplicativo, sem validar sua relação temporal com o aceite. Um retrato futuro podia receber bônus implícito porque a idade negativa era subtraída da pontuação.
- O seletor agora ignora retratos mais de 60 s posteriores ao aceite e retratos mais de 10 min anteriores. A faixa acompanha a tolerância de captura quase simultânea e o descarte de ofertas antigas no caminho do aceite.
- A pontuação de recência usa distância absoluta dentro da janela permitida, eliminando a vantagem indevida de timestamps futuros.
- Testes cobrem: card futuro distante não vence card anterior, card exclusivamente futuro fora da tolerância não casa e diferença positiva de até 60 s permanece permitida.
- A regra foi aplicada ao seletor central; precisa ser validada no teste de rua com captura real para confirmar a adequação da tolerância de 60 s.

### Limites de expiração — cobertura de fronteira

- Acrescentado teste de fronteira para a validade padrão de 30 minutos: o retrato permanece válido exatamente aos 30 min e expira a partir de 30 min + 1 ms.
- Acrescentado teste de casamento para card com mais de 10 min de antecedência, que deve ser inelegível mesmo que ainda não tenha atingido a expiração global de 30 min.
- Isso confirma a distinção entre validade de retenção (30 min) e janela de associação a um aceite (10 min), evitando que retenção técnica seja confundida com elegibilidade de casamento.

### Verificações estáticas realizadas

- Conferidas as chamadas que transportam assinatura e geometria da captura pelos callbacks.
- Conferido que a segunda tentativa usa os parâmetros da captura original.
- Conferido que o marcador estrutural aparece no detector Android, no farejador Dart e no parser.
- Conferida a dependência do ML Kit no Gradle.
- Conferida a estrutura dos testes adicionados.
- Verificado balanceamento de chaves e parênteses do arquivo Java nas revisões anteriores.

Essas verificações não equivalem a compilação nem execução de testes.

### Validação ainda pendente

- **Build Android/Flutter:** não executado. O wrapper Gradle versionado aponta para um arquivo local (`file:///home/hatch/workspace/tools/gradle.zip`) e o projeto depende de um caminho local do Flutter em `local.properties`; esses recursos não estão disponíveis neste ambiente.
- **Testes Dart:** não executados.
- **Teste em aparelho:** não executado. A assinatura estrutural Uber foi observada em um dump, mas ainda precisa ser confirmada em telas reais e em diferentes versões/layouts do app.
- **Precisão operacional:** não há base para afirmar taxa de acerto. Isso exige amostra real de ofertas, OCR e conferência manual dos valores.
- **Concorrência em execução:** as correções reduzem riscos identificados por inspeção; ainda precisam ser exercitadas com duas ofertas próximas e callbacks de OCR sobrepostos.

### Próxima validação recomendada

1. Rodar os testes Dart e uma compilação limpa no ambiente Flutter/Android usado para gerar o APK.
2. Testar Uber: oferta exclusiva, Radar e overlay em janela de sistema.
3. Testar 99: oferta exclusiva e lista Flutter sem semântica exposta.
4. Reproduzir duas ofertas em sequência rápida, inclusive entre Uber e 99.
5. Confirmar que aceite associa o card correto e que oferta recusada/expirada nunca vira corrida.
6. Conferir manualmente valores, km e tempo capturados pelo OCR.

### Publicação e segurança

- Nenhuma alteração foi feita na `main`.
- Nenhuma release foi criada.
- Nenhum APK foi publicado.
- A branch de auditoria permanece isolada, aguardando validação e autorização explícita para integração.

### Revisão de persistência e processamento em lotes — 27/12

- O processamento da fila Dart já é protegido por um Future compartilhado: chamadas simultâneas reutilizam o processamento em andamento. O repositório local também serializa as mutações que fazem leitura-alteração-gravação das listas de corridas e lançamentos.
- A drenagem nativa foi alterada para espiar sem apagar, gravar corridas e cards e só então confirmar o lote. Eventos acrescentados durante o processamento permanecem para a próxima drenagem.
- Foi encontrado um risco na leitura de cards_pendentes_v40: qualquer exceção era convertida em mapa vazio. Isso podia transformar uma falha de armazenamento em estado aparentemente válido e sobrescrever cards pendentes anteriores. A leitura agora propaga erros e rejeita estruturas JSON inválidas; o tratamento externo registra ENT e não confirma o lote.
- A persistência de corridas é idempotente por id/sessão e a fila nativa retida permite reprocessamento após falha intermediária. A fila de cards também usa gravação antes da confirmação do lote.
- **Risco ainda aberto:** confirmarFila identifica eventos por timestamp, pacote e textos. Eventos distintos com payload integralmente igual podem ser indistinguíveis; uma chegada idêntica durante a confirmação pode deixar um evento antigo na fila e remover o novo. É necessário introduzir um identificador estável por evento para eliminar essa ambiguidade.
- **Risco ainda aberto:** confirmarFila captura exceções nativas internamente e retorna sucesso ao Dart mesmo quando a remoção falha. Isso tende a causar reprocessamento (não perda imediata), mas impede o chamador de saber que a confirmação não ocorreu.
- A expiração de retratos de oferta ainda avança somente quando um evento passa pelo portão de leitura pesada. Em períodos sem eventos elegíveis, retratos vencidos podem permanecer armazenados até a próxima drenagem que avance esse relógio.
- A serialização do repositório protege escritas dentro de uma instância, mas leituras externas não aguardam a cadeia; revisar pontos de leitura concorrente caso a UI leia enquanto uma mutação está em andamento.
- Alteração aplicada na branch de auditoria. Nenhum teste ou build foi executado.

### Identidade e confirmação dos eventos nativos — correção aplicada

- Cada novo evento enfileirado pelo serviço Android agora recebe UUID próprio. Isso diferencia duas ocorrências com o mesmo timestamp, pacote e textos.
- A confirmação do lote prioriza o UUID. Eventos antigos, já gravados antes da mudança e sem UUID, continuam usando a comparação legada para compatibilidade.
- A gravação da fila restante usa commit síncrono e o canal retorna erro ao Dart se a confirmação não puder ser persistida. Antes, a exceção era engolida e o método retornava sucesso mesmo sem confirmar.
- Com isso, uma ocorrência idêntica que chegue enquanto o lote está sendo processado não deve ser removida por engano no lugar do evento original.
- A alteração reduz o risco de replay indevido e torna a falha de confirmação observável. Ainda depende de validação de compilação Android e teste com eventos duplicados concorrentes; não executados neste ambiente.

### Eventos de ciclo atrasados entre lotes — correção aplicada

- A ordenação estável cobre apenas os eventos presentes na mesma drenagem. Um callback de andamento com timestamp anterior ao início de uma corrida já conhecida podia chegar em uma drenagem posterior, não encontrar rascunho compatível e seguir pelo caminho de criação de registro.
- Adicionada a guarda andamentoAtrasadoSemAlvo: quando um evento de andamento não encontra alvo, ele é descartado se já existe uma corrida automática não agendada do mesmo app iniciada depois do timestamp do evento.
- A regra não interfere em ofertas/OCR atrasados, em andamento com alvo encontrado, em outro aplicativo ou em registros agendados. O descarte gera CAS com motivo fechado.
- Testes adicionados para o pipeline, timestamp contemporâneo, isolamento por app e exclusão de agendamentos. Ainda não executados.

### Relógio de expiração da fila — ajuste aplicado

- A expiração dos retratos estava depois do portão do detector barato; eventos sem farejo não avançavam o relógio da fila. Isso prolongava a retenção até surgir outro evento que acordasse o parser completo.
- A chamada de expiração foi movida para o início do processamento de cada evento, antes do portão. Eventos ignorados pelo parser pesado também avançam o relógio e removem retratos vencidos.
- A fila ainda não tem temporizador autônomo: sem qualquer evento novo, a expiração só será materializada na próxima drenagem. A retenção não gera corrida nem altera o ciclo.
- A mudança não foi executada em teste automatizado.

- Refinamento da compatibilidade: quando o evento do lote possui UUID, a confirmação exige igualdade desse UUID; não pode removê-lo por coincidência com um evento legado sem ID. A comparação por timestamp/pacote/textos fica restrita aos dois lados sem UUID.

- Refinamento da guarda temporal: corridas agendadas e agendadas-vencidas são excluídas explicitamente da referência de ciclo mais novo, evitando que um compromisso futuro seja confundido com uma corrida em execução.

### Continuidade — durabilidade da fila e eventos entre lotes

- A gravação da fila Android ao enfileirar agora usa `commit()` em vez de `apply()`. A chamada só prossegue para log/notificação depois que a gravação síncrona informa sucesso; falha é encaminhada ao tratamento de erro do serviço. Isso reduz a janela em que o processo poderia morrer antes de o evento chegar ao disco. Custo: gravação síncrona pode bloquear brevemente a thread do serviço; precisa ser medido em aparelho real.
- O limite nativo continua em 300 eventos. Antes, remover os mais antigos ao ultrapassar o teto era silencioso. Agora o resumo mascarado registra `fila-capacidade-descartou=N evento(s)` sempre que ocorre descarte por saturação. O limite ainda pode causar perda em períodos longos sem drenagem; o diagnóstico torna a perda observável, mas não a elimina.
- A guarda `andamentoAtrasadoSemAlvo` foi aplicada antes da criação de nova corrida, restrita ao mesmo aplicativo e excluindo corridas agendadas, vencidas e canceladas. Há teste de integração para andamento antigo sem alvo, além de testes para evento contemporâneo, outro app e agendamento.
- A identidade UUID é preservada no JSON bruto usado por `confirmarFila`; o Dart não precisa copiar o ID para `EventoLeitura`, pois confirma o mesmo lote original. A confirmação só remove UUID idêntico; eventos legados sem ID só casam com outros eventos sem ID.
- A fila usa trava comum em enfileiramento, espiada e confirmação. A confirmação é síncrona e propaga falha ao Dart. O processamento Dart é serializado por Future compartilhado; o limite de três drenagens por chamada deixa o restante para a próxima execução.
- **Validação pendente:** não foram executados Flutter tests, análise estática, Gradle build nem testes em aparelho. Em especial, medir o custo de `commit()` no serviço de acessibilidade e simular saturação acima de 300 eventos, morte do processo entre persistência e confirmação e eventos idênticos concorrentes.

### Integridade entre corridas e resumo financeiro — correção aplicada

- Foi identificado que `registrarCorridaAutomatica` gravava `corridas_v1` e só depois atualizava `lancamentos_v1`. Uma interrupção entre as chamadas podia deixar o histórico salvo e o resumo diário desatualizado; o replay da mesma corrida calculava delta zero e não reparava a divergência.
- A gravação de corrida automática agora calcula o lançamento diário em memória e envia as duas chaves por `setMany`, que usa um único `SharedPreferences.Editor.commit()`. Assim, as duas listas são persistidas como uma única operação de preferência, sem janela de metade gravada.
- O cálculo foi extraído para `calcularLancamentoAposCorridaAutomatica`, com testes adicionados para substituição de valor, preservação de km manual, migração de valor entre bônus e bruto e replay idempotente.
- O canal nativo valida mapa e valores String e retorna erro se o commit falhar. O erro propaga para o processamento da fila, que não confirma o lote nativo.
- **Limite remanescente:** outras operações do repositório ainda usam `set` individual com `apply()`; esta correção cobre especificamente a mutação crítica de corrida automática + resumo diário. Exclusão/edição/restauração e operações multi-chave precisam da mesma revisão antes de declarar o armazenamento integralmente transacional.
- **Validação pendente:** Flutter tests, analyzer, Gradle build e execução em dispositivo não foram realizados. O commit síncrono do canal ocorre no handler do MethodChannel; medir possível bloqueio da thread principal com históricos grandes.

- A mesma gravação multi-chave foi estendida à inclusão e exclusão de corridas manuais: `corridas_v1` e `lancamentos_v1` agora são atualizados juntos, evitando que uma interrupção deixe o histórico e o total diário divergentes nesses fluxos também.
- O antigo helper de ajuste separado foi removido depois de deixar de ter chamadas. A restauração de corrida continua sendo uma operação de histórico isolada e precisa ser avaliada junto do fluxo de restauração/backup antes de alterar seu contrato.

- O fechamento do dia também foi agrupado: o registro em `fechamentos_v1` e a atualização do km final em `lancamentos_v1` agora usam `setMany` na mesma gravação. A operação pode ser repetida sem acumular valor novamente, pois o fechamento substitui a entrada da mesma data.

- Refinamento de desempenho: o `commit()` de `setMany` passou para um executor de armazenamento dedicado e de thread única. A gravação continua síncrona/durável, mas não bloqueia a thread principal do Flutter; o resultado do MethodChannel é devolvido na UI thread. O executor é encerrado em `onDestroy`.

- A remoção retroativa importada agora grava em uma única transação os lançamentos, corridas, resumos mensais e registros de importação finais. Antes, quatro gravações separadas permitiam interrupção com estado parcialmente removido.
- A limpeza de dados também passou a gravar as cinco listas relacionadas em uma única operação; as configurações do motorista permanecem preservadas, conforme o contrato existente.

### Leituras concorrentes do repositório

- As consultas públicas de lançamentos, corridas, fechamentos, resumos/importações e configuração agora aguardam a cadeia de gravações da instância antes de ler, evitando que a UI receba snapshot anterior enquanto uma transação está em andamento.
- Para não criar deadlock por reentrância, os métodos de mutação usam leitores internos sem espera (`_listarLancamentosInterno`, `_listarCorridasInterno`, `_listarFechamentosInterno` e equivalentes). A revisão estática confirmou que as mutações não chamam os leitores públicos que aguardam a própria cadeia.
- A fila de escrita continua sendo por instância de `LocalRepository`; a inicialização atual cria um repositório e o injeta nas telas, portanto a serialização cobre o fluxo normal do app. Se no futuro houver múltiplas instâncias simultâneas, a cadeia deverá ser compartilhada ou movida para o armazenamento.
- **Validação pendente:** as garantias acima foram inspecionadas no código, mas não exercitadas sob concorrência real nem por testes automatizados.

- Refinamento de concorrência: as leituras públicas não apenas aguardam um Future capturado; agora entram na própria cadeia serializada por `_serializar`. Isso impede que uma nova escrita seja enfileirada entre o fim da espera e a leitura. Todas as mutações usam os leitores internos sem reentrância, evitando deadlock.

### Backup e restauração — correções de continuidade

- Foi encontrado um defeito de retomada no importador JSON: ele grava primeiro o lançamento diário e depois as corridas. Se o processo fosse interrompido após salvar o dia, a próxima tentativa encontraria esse dia como existente e pularia todas as corridas dele, inclusive as ainda não importadas.
- A importação agora distingue dias existentes compatíveis com o backup (mesmos valores, km, despesas, bônus e origem) de dias com divergência. Corridas ausentes podem ser retomadas no primeiro caso, sem alterar o lançamento diário; no segundo, o histórico local prevalece e as corridas daquele dia continuam sendo puladas. A deduplicação por chave evita repetir corridas já importadas numa tentativa anterior.
- O parser de backup deixou de ignorar silenciosamente elementos que não sejam objetos dentro das listas. Uma lista parcialmente corrompida agora invalida o backup inteiro, evitando uma restauração aparentemente bem-sucedida com registros descartados.
- A restauração individual de corrida local agora é idempotente: não acrescenta registro quando já existe mesma identidade por ID, sessão ou chave de deduplicação.
- **Firebase:** foi identificado que o download inicial gravava lançamentos, configuração, fechamentos e corridas em chamadas separadas. Se o app fechasse no meio, o aparelho ficaria com um snapshot parcial; na próxima abertura, o código poderia interpretar os lançamentos parciais como dados locais e migrá-los para a nuvem em vez de retomar o download.
- A restauração Firestore agora baixa todas as coleções antes de alterar o armazenamento local e usa `restaurarSnapshot`, que substitui lançamentos, corridas, fechamentos e, quando existente, configuração numa única gravação multi-chave. A decisão entre migração e restauração também considera corridas e fechamentos locais, não apenas lançamentos.
- Testes adicionados em `test/services/backup_test.dart` cobrem compatibilidade de dias para retomada, divergências, tolerância de arredondamento e rejeição de lista corrompida.
- **Validação pendente:** ainda não foram executados Flutter tests/analyzer, build Android, teste de interrupção real durante importação nem teste de restauração Firestore com perda de rede. A restauração usa gravação atômica local; a conclusão da migração/espelhamento remoto continua dependendo de conectividade e deve ser validada em dispositivo.

- Proteção adicional contra concorrência na restauração Firebase: a checagem de que o local continua vazio e a substituição do snapshot agora ocorrem dentro da mesma fila serializada do repositório. Se o usuário registrar uma corrida/lançamento durante o download, a restauração retorna `false`, não sobrescreve o dado e não marca o UID como migrado; a próxima abertura poderá migrar o estado local.
- O executor de gravação multi-chave agora também trata rejeição de tarefa após encerramento do executor, devolvendo erro explícito ao MethodChannel em vez de deixar o Future sem resposta.
- Testes adicionais em `test/services/repository_snapshot_test.dart` verificam que dados locais recentes não são sobrescritos e que o snapshot remoto usa uma única chamada multi-chave.

- A proteção de restauração também considera configuração local salva, mesmo quando ainda não há corridas, lançamentos ou fechamentos. A decisão de migração consulta o estado completo; se houver dados locais, as listas são relidas depois da decisão para não enviar snapshot antigo. A verificação final de vazio inclui configuração e ocorre na mesma cadeia serializada da gravação.
- Teste adicional em `repository_snapshot_test.dart` confirma que configuração local não é sobrescrita por snapshot remoto quando o histórico está vazio.

- A validação do backup também passou a rejeitar datas calendariamente impossíveis (por exemplo, 31/02) em vez de aceitar a normalização automática de `DateTime` ou descartar silenciosamente o registro. Os registros com datas inválidas agora invalidam o arquivo inteiro; teste de regressão adicionado.

### Sincronização Firebase e saturação da fila Android

- Encontrada condição de corrida no espelhamento: cada `set`/`delete` era disparado em `fire-and-forget` independente. Operações para o mesmo documento podiam terminar fora de ordem; uma gravação antiga poderia sobrescrever correção recente ou recriar documento após exclusão.
- As mutações remotas agora passam por uma fila serializada por instância de `FirestoreRepository`. Restauração/migração inicial, troca de usuário, exclusões remotas e limpeza geral também entram nessa fila, evitando que limpeza e gravação se ultrapassem.
- O UID de cada escrita local é capturado antes do await do armazenamento e usado no espelhamento posterior. Isso evita que uma gravação iniciada numa conta seja direcionada acidentalmente à conta que entrou enquanto o armazenamento local ainda concluía. Limpeza geral e remoção retroativa também mantêm o UID de origem.
- Corridas sem ID/sessão agora usam chave de deduplicação determinística como ID do documento Firestore. Antes, `add()` criava ID aleatório em cada repetição; exclusão de corrida sem ID também não removia o documento remoto. Inclusão/restauração/exclusão agora compartilham o mesmo identificador.
- Remoção retroativa e limpeza total respeitam o limite de 500 operações por WriteBatch, dividindo os lotes em blocos de até 450. A remoção retroativa pode ser retomada após falha porque as operações de delete/set são idempotentes; não há atomicidade global entre os blocos, portanto uma interrupção pode deixar limpeza parcial até a próxima tentativa.
- Fila Android: a política anterior removia sempre o evento mais antigo ao ultrapassar 300 itens, mesmo que fosse aceite/encerramento, enquanto capturas sem fase poderiam expulsar transições importantes. Agora o descarte escolhe primeiro eventos fracos/sem fase, depois amostras de andamento, e só descarta oferta/aceite/embarque/espera/encerramento quando não há prioridade inferior. O diagnóstico separa `descartou-fraco`, `descartou-andamento` e `descartou-forte`.
- **Limitações ainda abertas:** a fila continua limitada a 300; se todos os itens forem prioritários, algum evento forte ainda pode ser descartado, embora isso fique explícito. A fila Firebase é em memória: falha permanente de rede não mantém uma outbox durável após encerramento do processo; o local permanece fonte primária, mas o espelhamento pode precisar de nova tentativa/migração. A serialização é por instância do repositório, não coordena múltiplos isolates/processos.
- **Validação pendente:** não foram executados testes Flutter, análise estática, compilação Java/Android nem testes com Firestore Emulator/rede interrompida. Os ajustes foram revisados estaticamente no branch.

### Pendências remanescentes após a revisão desta etapa

1. **Outbox durável Firebase:** o espelhamento ainda é melhor esforço. Falhas são registradas no log, mas não existe fila persistente de operações remotas com retry/backoff e confirmação por operação. Fechar o app sem rede pode deixar a nuvem desatualizada até uma nova migração/ação.
2. **Conflito entre dispositivos:** não há revisão/versão por documento, resolução de conflito ou transação multi-dispositivo. A fila atual ordena somente operações desta instância do app; não impede que outro aparelho sobrescreva dados mais recentes.
3. **Snapshot financeiro no espelhamento:** `_pushLancamento` consulta o armazenamento local quando a operação remota chega à fila. É preciso validar concorrência com troca de conta e alterações do mesmo dia; idealmente o snapshot do lançamento deve ser capturado junto da mutação local e enviado como payload imutável.
4. **Troca de conta com mutação local em andamento:** o UID de origem agora é capturado antes do await local e cada operação usa o documento dessa conta, mas a mutação local e o enfileiramento remoto não formam ainda uma única transação. Testar alternância rápida de conta durante gravação, exclusão e fechamento.
5. **Lotes Firestore:** blocos de 450 evitam exceder 500 operações, mas operações com mais de um bloco não são globalmente atômicas. Testar falha de rede entre blocos e retomada; a limpeza é idempotente, mas pode ficar parcial até novo retry.
6. **Fila Android:** a prioridade de descarte é revisada estaticamente, mas falta teste automatizado de saturação com 300 eventos, inclusive cenário em que todos são ofertas/transições fortes.
7. **Testes/compilação:** continuam pendentes `flutter test`, `flutter analyze`, build Android debug/release, testes Java/Kotlin e Firestore Emulator. O commit atual não tem workflow nem status de CI reportado.
8. **Teste de rua:** falta validar Uber e 99 em aparelho, com tela bloqueada, overlays, perda de rede, reinício do app/serviço, várias corridas consecutivas e encerramento/aceite atrasado.

### Continuação da revisão — migração Firebase e fila de placeholders

- A revisão identificou dois defeitos adicionais no fluxo de migração inicial:
  1. Corridas locais sem `id` eram ignoradas na migração para o Firestore, embora inclusão/restauração normal já usassem ID determinístico. A migração agora usa `_idDocumentoCorrida` também.
  2. O retorno booleano da limpeza/tombstone do retroativo era ignorado antes de marcar UID como migrado. Agora a migração falha explicitamente se a limpeza não confirmar; o UID não é marcado como migrado e uma tentativa futura pode repetir.
- Atualizados comentários de `FirestoreRepository`: a sincronização está serializada por instância, mas continua sem outbox durável e sem resolução de conflitos multi-dispositivo. O comentário antigo não deve sugerir que a falha remota é persistida.
- A verificação da fila `FilaOfertas` confirmou limite explícito de três placeholders vazios por aplicativo; existe teste cobrindo limite e preservação de retratos identificados. O teste permanece não executado.
- Commits desta etapa: `3fca843` (migração e limpeza), `081202f` (documentação Firebase).
- Validação permanece estática; sem toolchain Flutter/Dart/Gradle neste ambiente.


### Validação automatizada — 27/12/2026
A primeira execução real do GitHub Actions instalou Flutter 3.50.4/Java 17 e resolveu dependências, mas falhou em `flutter analyze`. Foram identificados e corrigidos: (1) função `_dataValida` truncada em `lib/services/backup.dart`, restaurada com comparação estrita dos componentes da data; (2) dois argumentos nullable nos testes de `repository_snapshot_test.dart`. A execução seguinte foi disparada no commit `13139bf0696d71f795a5b627ea75aa5e3482ca83` e ainda estava na fila no momento deste registro. Os testes não foram aprovados nem executados nesta etapa.


### Continuação — correção de identidade na exclusão
A exclusão local de corrida não considerava `sessaoId`, apesar de essa identidade ser aceita na atualização e restauração. Corrigida a busca local para incluir ID de sessão. O wrapper Firestore agora resolve a corrida existente antes de excluir e usa o documento correspondente, evitando apagar documento errado quando a chave de negócio recebida está desatualizada. Se não houver correspondência local, não dispara exclusão remota especulativa. Testes não executados por orientação do usuário; a correção foi revisada estaticamente.


### Continuação — falha explícita na limpeza remota

A revisão de `limparTodosDados()` encontrou um falso positivo de sucesso: após apagar o armazenamento local, o método tentava remover as coleções remotas, mas capturava qualquer exceção e encerrava normalmente. Assim, falha de rede/permissão ou falha em lote podia deixar documentos no Firestore sem informar o chamador.

A captura agora registra o erro e o relança. O resultado é deliberadamente parcial quando a nuvem falha: os dados locais já foram apagados e não são restaurados automaticamente, mas o chamador recebe a falha remota em vez de sucesso silencioso. A fila de operações continua operacional porque sua cadeia interna trata a falha para permitir a próxima tarefa. Não foi criada uma outbox nesta etapa; retry após encerramento do processo continua pendente.

**Commit:** `5327746`. Revisão estática; testes, build e cenário de falha Firestore não executados conforme orientação do usuário.


### Continuação — recuperação do agendador Android

Em `agendarProcessamento()`, `executorOcupado` era definida como `true` antes de chamar `executor.execute()`. Se o executor rejeitasse a submissão, a exceção escapava e a flag permanecia ligada; as próximas capturas adicionariam tarefas às filas, mas não tentariam iniciar a drenagem. Isso criava um estado de fila travada.

A submissão agora trata explicitamente `RejectedExecutionException`, redefine a flag dentro do monitor compartilhado das filas e registra a falha. As tarefas que já estavam nas filas não são descartadas; uma captura posterior poderá provocar nova tentativa. O executor é criado como single-thread e não há chamada de shutdown encontrada no serviço, então a rejeição não parece ser um caminho normal do ciclo de vida atual, mas a falha defensiva não deve deixar o agendador travado.

**Commits:** `fa9c056` e `24428f9`. Revisão estática; compilação Java/Android e simulação de rejeição não executadas.


### Continuação — limite de memória da deduplicação nativa

O mapa `ultimoEnfileirado` guardava a assinatura de cada tela inédita para deduplicação por 8 segundos, mas nunca removia entradas antigas. Como o serviço de acessibilidade permanece ativo por longos períodos, o mapa podia crescer continuamente, mesmo que as chaves antigas já não influenciassem nenhuma decisão.

Foi adicionada poda de entradas com idade de pelo menos 8 segundos e um teto defensivo de 512 chaves. Ao atingir o teto, a entrada com timestamp mais antigo é removida antes da inserção. Esse teto é uma proteção de memória, não um valor validado por medição: em uma rajada superior a 512 assinaturas distintas dentro da janela de 8 segundos, a deduplicação de uma chave antiga pode ser perdida. A taxa real precisa ser medida em aparelho para calibrar o limite.

**Commit:** `435b628`. Revisão estática; sem teste de carga ou medição em aparelho.


### Continuação — associação temporal de telas finais

Foram encontrados dois pontos que dependiam da ordem física da lista de corridas, e não da proximidade temporal do evento:

1. Uma tela final com valor podia fechar a primeira corrida pendente encontrada em `trabalho.reversed`, desde que fosse do mesmo app/categoria e estivesse dentro de quatro horas. Se houvesse mais de uma corrida pendente compatível, a ordem da lista poderia associar o valor à corrida errada.
2. Uma tela final reaberta podia selecionar a primeira corrida fechada encontrada em ordem reversa dentro de 45 minutos. Em corridas consecutivas do mesmo app/categoria, isso podia apontar para a corrida anterior em vez da mais próxima da captura.

Ambos os caminhos agora percorrem os candidatos compatíveis e escolhem o menor intervalo temporal. Para o valor final, só são elegíveis corridas pendentes cujo marco temporal não seja posterior ao evento, respeitando quatro horas. Para reabertura, usa-se a menor distância absoluta ao fim (ou início, quando não há fim), respeitando 45 minutos. Empates preservam a primeira ocorrência da iteração original.

### Continuação — limites dos caches nativos

A revisão dos mapas do serviço encontrou duas estruturas cuja chave inclui identidade de janela/raiz, potencialmente transitória: `ultimaColetaPacote` e `ultimaAssinaturaDiag`. Foram adicionados limites defensivos: o cache de throttle remove entradas com 60 segundos ou mais e fica limitado a 128 janelas; o cache de assinatura diagnóstica fica limitado a 128 chaves. Os mapas por pacote/fase permanecem naturalmente limitados pelos pacotes e fases suportados.

**Commits:** `d85f70a` e `b430c7a`. Revisão estática; sem testes, compilação Android ou medição em aparelho. Os novos limites podem reduzir a eficácia do throttle/dedupe em rajadas extremas, mas impedem crescimento de memória sem limite.


### Continuação — configuração local não persistida não deve sobrescrever a nuvem

Na migração de uma conta com dados operacionais locais, o código sempre chamava `carregarConfig()` e gravava o resultado em `config/motorista`. Porém, quando a chave local ainda não existe, esse método retorna `ConfigMotorista()` com valores padrão. Assim, um usuário poderia ter corridas locais, mas nenhuma configuração salva, e ao entrar em uma conta com preferências já configuradas o app sobrescreveria as preferências remotas com defaults.

Foi adicionado `LocalRepository.temConfigSalva()`, que verifica a existência real da chave local sob a fila serializada. A migração agora só publica a configuração local quando ela foi efetivamente persistida. Se não existir, preserva a configuração remota; alterações locais posteriores continuam sendo espelhadas pelo fluxo normal de `salvarConfig`.

**Commits:** `abf32b9` e `9b9422c`. Revisão estática; cenário de duas contas e Firestore Emulator não executados.


### Continuação — exclusão usa a data da corrida persistida

A exclusão local já resolvia a corrida real por ID, ID de sessão ou chave de negócio, mas calculava `kmAntes` usando `c.data` do objeto recebido. Se a tela entregasse uma cópia antiga com a data divergente, a exclusão poderia comparar o km manual do dia errado para decidir se o total de km deveria acompanhar o automático. O cálculo agora ocorre após resolver a identidade, mas antes de remover a linha, usando `removida.data` — a data efetivamente persistida.

**Commit:** `747936e`. Revisão estática; cenário de data divergente não executado.


### Continuação — reconstrução estrutural de backup.dart

A inspeção integral de `lib/services/backup.dart` revelou corrupção que não aparecia em leituras parciais: o arquivo tinha 1.006 linhas, quatro declarações de `analisarBackup`, quatro de `importarBackup`, quatro classes `ServicoArquivoBackup` e fragmentos de `_dataValida` posicionados após o fechamento da classe. Havia trechos repetidos e fora de ordem; não era seguro corrigir apenas a primeira ocorrência.

O arquivo foi reconstruído a partir do cabeçalho e das declarações consistentes presentes no próprio arquivo, mantendo:
- serialização versionada e montagem do backup;
- validação estrita de datas (incluindo rejeição de datas normalizadas, como 31/02);
- rejeição de listas com elementos que não sejam mapas;
- rejeição explícita de qualquer registro com data inválida;
- retomada de importação quando o lançamento local ainda coincide com o backup;
- mesclagem sem sobrescrever dias divergentes;
- ponte de salvar/abrir arquivo via SAF.

Após reconstrução, o arquivo tem 348 linhas e uma única declaração de cada parser, importador e classe SAF. A importação também passou a acompanhar IDs, IDs de sessão e chaves de negócio ao decidir se uma corrida já existe, alinhando o filtro prévio à regra de deduplicação do repositório. A contagem ainda não é transacional contra uma mutação concorrente externa entre a leitura e a restauração; esse cenário permanece pendente.

**Commits:** `73b1b7f` e `cec050e`. A inspeção estrutural foi feita estaticamente; não executei formatter, analyzer, testes ou build.


### Continuação — commit da fila nativa fora da thread principal

O método `confirmarFila` fazia a remoção do lote e chamava `SharedPreferences.Editor.commit()` diretamente no handler do MethodChannel, normalmente executado na thread principal. Como `commit()` é síncrono, uma gravação lenta podia congelar a interface. A confirmação agora roda em executor serial dedicado. A operação ainda adquire `TRAVA_FILA` antes de reler a fila e mantém a trava até persistir a versão restante; assim, o produtor não consegue inserir evento entre a leitura e o commit e ter esse evento sobrescrito. O resultado do MethodChannel é devolvido à thread principal após a persistência.

### Continuação — timeouts que quebravam a serialização Firebase

Foi identificado um problema de concorrência mais importante que um simples timeout: `Future.timeout` não cancela a operação assíncrona original. Dentro da fila remota, se uma leitura ou commit do Firestore excedesse 15 segundos, a fila poderia tratar o timeout como falha e liberar a próxima mutação enquanto a chamada original ainda estivesse em andamento. Essa chamada antiga poderia terminar depois de um set/delete mais recente e ressuscitar ou sobrescrever estado. Removi esses timeouts externos das operações serializadas de migração, limpeza retroativa e limpeza total. Isso preserva a ordenação; em contrapartida, uma operação remota que não conclua pode manter a fila aguardando até o SDK resolver a chamada. Os timeouts de inicialização/autenticação fora dessa fila foram mantidos.

**Commits:** `18c317b` e `5631ef9`. Revisão estática; não executei testes, analyzer, build ou validação em dispositivo. A sincronização remota ainda não possui outbox durável para recuperação garantida após encerramento do processo.


### Continuação — durabilidade das gravações de chave única

O canal nativo já usava `commit()` em executor dedicado para `setMany`, mas o método `set` ainda usava `apply()` e respondia imediatamente. Isso criava duas semânticas diferentes: operações simples podiam ser consideradas concluídas pelo Dart antes de a gravação chegar ao disco, enquanto operações compostas aguardavam persistência. O método `set` agora valida chave/valor, executa `commit()` no mesmo executor serial de armazenamento e só responde ao Dart após o resultado. A thread principal não executa a gravação síncrona.

**Commit:** `c296c56`. Revisão estática; encerramento abrupto e comportamento em dispositivo não foram testados.


### Continuação — snapshot consistente para exportação de backup

Antes, `montarBackup()` chamava seis métodos de leitura em sequência. Cada leitura era serializada individualmente, mas uma gravação da interface podia ocorrer entre duas delas. O JSON resultante podia misturar lançamentos de um instante com corridas de outro. Foi adicionado `SnapshotControle`; `LocalRepository.obterSnapshot()` lê todas as coleções e a configuração dentro de uma única operação da fila serializada. O repositório Firebase delega a captura ao armazenamento local. O backup agora usa esse snapshot. As preferências de interface (meta, tema e gráfico), que vivem fora do repositório, ainda são lidas separadamente; isso está explicitado como limitação.

### Continuação — restauração que não sobrescreve dados criados durante a importação

A importação mesclada fazia uma leitura inicial para decidir que um dia/corrida/fechamento estava ausente e depois chamava métodos individuais. Uma edição manual concorrente poderia criar o mesmo registro entre a verificação e a gravação. Em particular, o método antigo de restauração de fechamento substituía a data existente. Foram adicionadas operações insert-if-absent para lançamento diário, corrida restaurada e fechamento. Cada uma verifica e grava dentro da mesma fila local. O importador só contabiliza sucesso quando o método confirma inserção; se um lançamento diário surgir durante a importação, ele é comparado ao backup antes de liberar corridas desse dia. O wrapper Firebase só espelha as inserções efetivamente realizadas localmente.

Isso elimina a janela de sobrescrita para cada registro individual, mas não transforma o backup inteiro em uma única transação: uma interrupção entre registros ainda exige retomada, que continua coberta pela compatibilidade do lançamento diário. A concorrência entre uma importação completa e edições manuais ainda precisa ser exercitada em aparelho/emulador.

**Commits:** `584fa7e`, `e73e48c`, `32b5fec`, `e7218da`, `a26cded`, `a2d5909`, `180cf70`, `b9c7d53` e `ec9e989`. Revisão estática; nenhum teste/build executado.

### Continuação — embarque atrasado sem alvo não deve criar corrida duplicada

A proteção temporal anterior cobria eventos de andamento sem alvo, mas não o caso equivalente de embarque. A tela com “Cheguei” ou “Aguardando passageiro” é classificada como fase de aceite/embarque; se o callback chegasse atrasado depois de uma corrida posterior do mesmo app já estar persistida, a busca de rascunho não encontraria alvo e o fluxo poderia criar um segundo registro com início antigo.

Foi adicionada uma guarda restrita a eventos de embarque sem alvo. Ela só descarta o evento quando já existe uma corrida automática posterior do mesmo app, não agendada, não cancelada e com atualização coerente com seu início. Aceites fortes sem marcador de embarque não são afetados, e eventos que encontram um alvo continuam seguindo as regras existentes de encadeamento. O descarte recebe a etiqueta CAS embarque-atrasado-sem-alvo, incluída na taxonomia fechada, e foi adicionado um teste de integração com a tela “Cheguei”.

**Commits:** f468eed, 5b40975 e f4721d7. Revisão estática; o teste foi escrito, mas não executado. A validação real depende de callback atrasado observado em aparelho.

### Continuação — recuperação de sincronização Firebase

A fila remota _enfileirarNuvem serializa as mutações e, após uma falha, permite que a próxima operação prossiga. Isso evita que uma rejeição deixe a fila permanentemente quebrada. Entretanto, _espelhar é fire-and-forget: o erro é registrado, mas a operação não fica armazenada para replay. A gravação local continua preservada, porém a nuvem pode permanecer desatualizada indefinidamente se não ocorrer outra operação que atualize o mesmo documento.

A marca uidMigrado impede que a migração completa seja repetida em toda abertura. Portanto, remover essa proteção ou reenviar a base inteira como paliativo não é seguro: aumenta carga e pode sobrescrever dados remotos sem resolver exclusões ou conflitos entre dispositivos.

A limpeza do histórico retroativo tem comportamento melhor definido: consulta novamente as coleções, remove em lotes de até 450 operações e grava o tombstone no lote final. Se um lote intermediário falhar, a repetição é idempotente e recalcula o trabalho sobre o estado remoto restante. Já a migração de dados locais para uma conta não resolve documentos remotos que só existam em outro dispositivo nem conflitos de edição; o código atual é uma migração orientada pelo estado local, não uma sincronização bidirecional com resolução de conflitos.

**Requisito para a próxima implementação:** outbox durável com identificador idempotente, UID de destino capturado, payload ou tombstone suficiente para replay, persistência atômica junto da mutação local, confirmação apenas após commit remoto e política de retry com backoff. A confirmação não pode apagar operação se a conta ativa mudou, e o replay deve sempre usar o UID original. Antes de sincronização bidirecional, definir política de conflito por entidade.

Não foi introduzida uma outbox parcial nesta passagem. Registrar apenas uma pendência depois da gravação local ainda deixa uma janela de crash entre as duas operações e daria uma falsa garantia de durabilidade. A implementação precisa ser integrada às mutações locais e ao mecanismo setMany.

**Estado:** revisão estática; sem testes, Firestore Emulator ou validação em dispositivo.


### Etapa 1/4 — auditoria Android nativo ↔ Flutter MethodChannel

A revisão cobriu `MainActivity.java`, `LeituraCorridaChannel.java`, `CorridaAccessibilityService.java` e o fluxo Dart de `processarFilaDetalhado`.

#### Contrato e entrega da fila

- O conjunto de métodos nativos usados pelo Dart está implementado. As chamadas `get` e `set` identificadas no serviço Dart pertencem corretamente ao canal de armazenamento de `MainActivity`, não ao canal de leitura.
- `espiarFila` faz leitura não destrutiva sob `TRAVA_FILA`. O produtor também grava sob essa trava e usa `SharedPreferences.commit()` antes de considerar a captura enfileirada.
- `confirmarFila` compara UUID para eventos novos. Só para eventos legados sem UUID usa a combinação timestamp + pacote + textos. A fila remanescente é persistida com `commit()`; erro de persistência ou rejeição do executor retorna erro ao Dart.
- A confirmação acontece em executor serial, fora da thread principal. A resposta do MethodChannel é devolvida pela UI thread.
- O Dart só confirma depois de salvar as corridas tocadas e o mapa de cards pendentes. Se a gravação local ou a confirmação falhar, o lote não é removido e será reprocessado. A proteção contra duplicação depende da identidade estável/upsert do repositório; não existe transação única envolvendo todas as corridas, cards e fila nativa.

#### Defeito corrigido

Foi encontrado um problema concreto em `enfileirarInterno`: os mapas `ultimoEnfileirado` (janela de 8 segundos) e `ultimoAndamentoFilaMs` (amostragem de 60 segundos) eram atualizados antes de a gravação da fila ser confirmada. Se `SharedPreferences.commit()` falhasse, a captura não chegava ao armazenamento, mas a deduplicação já a tratava como recebida. Uma repetição idêntica poderia ser descartada sem nunca ter sido persistida.

A correção move as duas atualizações para depois do `commit()` bem-sucedido. Assim, falha de persistência não arma as janelas de supressão e a próxima captura pode tentar novamente.

**Commit:** `1468bed440d48abbffde8743f47f348127768d37`.

#### Riscos restantes identificados

1. **Lote malformado:** a decodificação/cast de um evento inválido falha antes da confirmação. O catch externo registra erro e preserva a fila, evitando perda silenciosa, mas o mesmo item pode bloquear as próximas drenagens. Não foi criada quarentena automática porque descartar o item sem inspeção poderia perder evento recuperável.
2. **Confirmação parcial por identidade:** o nativo remove os IDs encontrados e retorna sucesso após persistir a fila restante; não exige que todos os IDs do lote estejam presentes. Isso é compatível com eventos que possam ter sido removidos por política de limite/saturação enquanto o Dart processava, mas não distingue essa situação de uma remoção inesperada. A saturação tem log próprio; a validação concorrente real continua pendente.
3. **Atomicidade entre camadas:** a gravação de corridas é feita registro a registro, depois os cards são gravados e por fim a fila é confirmada. A recuperação é por replay idempotente, não por uma transação única entre SharedPreferences e o repositório Flutter.
4. **Ciclo de vida:** o callback de confirmação usa a Activity capturada pelo canal para postar o resultado na UI thread. A revisão estática não demonstrou falha concreta de callback após recriação; recriação/destruição de Activity/engine durante uma confirmação precisa de validação em aparelho.
5. **Desempenho:** o commit do produtor ocorre sob a trava compartilhada da fila. A revisão indica que o produtor é acionado pelo processamento nativo/OCR, não por uma chamada Dart na UI, mas latência e contenção da trava precisam ser medidas em aparelho.

#### Escopo de validação não executado

- Não foram executados testes Flutter/Java, analyzer ou build, conforme orientação expressa do usuário.
- Não houve teste de saturação com 300 eventos, morte de processo, falha forçada de commit, concorrência produtor/confirmador ou recriação de Activity em dispositivo.
- Portanto, esta etapa está concluída quanto à inspeção estática e à correção segura identificada; não equivale a certificação de runtime.

**Resultado da etapa:** protocolo peek/confirm revisado, bug de deduplicação antes da persistência corrigido, limitações de recuperação malformada e atomicidade entre camadas documentadas. Nenhuma alteração foi feita em `main`; nenhuma publicação ou merge foi realizado.


### Etapa 2/4 — auditoria de sincronização Firebase

#### Ordem, identidade e consistência das mutações

A revisão cobriu FirestoreRepository, LocalRepository, Preferencias, migração/restauração inicial, exclusão, remoção retroativa e limpeza total.

- A fila _enfileirarNuvem não fica permanentemente rejeitada após uma operação falhar: a Future de continuação absorve a falha anterior, enquanto a Future original continua reportando erro a quem aguarda.
- As mutações capturam uidAlvo antes de iniciar o trabalho remoto. _espelharApos reserva a posição na fila antes de a mutação local terminar; assim, uma troca de conta não redireciona uma gravação antiga para o novo UID. A transição de conta também entra na mesma fila.
- Corridas e lançamentos diários relacionados são produzidos dentro de uma única operação da fila local e o resultado exato é transportado para a escrita remota. Isso evita reler o estado local depois de outra mutação ou de uma troca de conta.
- A exclusão de corrida resolve o registro real por ID, sessão ou chave de negócio, e o espelhamento usa a entidade removida e o lançamento recalculado. Se não houver correspondência local, não envia exclusão remota especulativa.
- A limpeza total aguarda a limpeza local, percorre as coleções remotas em lotes de até 450 documentos e propaga falha ao chamador. A ordem na fila impede que uma gravação antiga recrie documentos depois da limpeza.
- A remoção retroativa reconsulta o estado remoto, calcula o plano sobre corridas e lançamentos existentes, apaga documentos importados e restaura dias parcialmente manuais. Os lotes são menores que o limite de 500 operações e a operação pode ser repetida depois de falha parcial. O tombstone só é gravado no lote final.
- A migração/restauração marca o UID como migrado somente ao final. A falha na limpeza retroativa impede a marcação. Na restauração, o snapshot baixado só é aplicado se o armazenamento local continuar vazio no momento da gravação serializada.

#### Riscos que permanecem

**1. Ausência de outbox durável — risco alto.** A fila remota existe somente em memória. _espelharApos não bloqueia a mutação local e captura erros apenas em log. Se o processo for encerrado depois da persistência local e antes do commit remoto, não existe registro durável que garanta replay. A marca uidMigrado evita reenvio integral em cada abertura; removê-la como paliativo poderia gerar carga e sobrescrita de documentos, sem resolver exclusões.

**2. Conflitos entre dispositivos — risco alto.** A fila serializa operações apenas dentro desta instância do app. Os documentos são gravados com set, sem revisão monotônica ou controle de concorrência entre clientes. Dois aparelhos podem editar a mesma data/corrida e o último commit recebido prevalece. A migração também não reconcilia documentos remotos exclusivos quando o aparelho atual já contém dados locais.

**3. Operações compostas não são transações Firestore globais.** Uma corrida e seu lançamento diário são enviados em duas gravações sequenciais, não em um único WriteBatch/transaction. A consistência local é melhor protegida por setMany, mas uma falha entre os dois commits remotos pode deixar a nuvem temporariamente inconsistente. Sem outbox, o replay não é garantido após reinício.

**4. Limpeza remota parcial.** A limpeza total pode remover algumas coleções/lotes e falhar em outra. O erro é corretamente propagado, mas não há marcador durável de limpeza pendente nem retomada automática. Uma nova tentativa manual pode concluir; o app não garante que ela ocorrerá.

#### Decisão de implementação

Não foi adicionada uma outbox superficial. Uma pendência gravada depois da mutação local mantém uma janela de crash entre a mutação e o registro; gravá-la antes pode sincronizar uma operação cuja mutação local falhou. A implementação correta precisa integrar cada mutação e a inclusão da operação pendente numa mesma gravação atômica local, conservar UID e identidade do documento, usar IDs idempotentes e remover a pendência somente após confirmação remota. Também exige definir a política de conflito antes de ativar reconciliação multi-dispositivo.

#### Validação e resultado

- Revisão estática de firebase_repository.dart, repository.dart e preferencias.dart.
- Nenhum teste Flutter, Firestore Emulator, cenário de duas contas/dispositivos ou teste de interrupção foi executado.
- Nenhuma alteração de código Firebase foi feita nesta etapa; não havia correção isolada que eliminasse os riscos sem mudar o protocolo de persistência.

**Resultado da etapa 2/4:** revisão estática concluída. A fila e a captura de UID apresentam ordenação coerente dentro de uma instância; a sincronização ainda não é durável após encerramento do processo e não resolve conflitos multi-dispositivo. Esses dois pontos continuam bloqueadores para afirmar sincronização confiável.


### Etapa 3/4 — diagnóstico, segurança, permissões e compatibilidade

#### Diagnóstico e taxonomia

Comparei as listas fechadas de motivos em taxonomia_falha.dart e TaxonomiaFalha.java. Havia divergência real: o lado nativo não aceitava card-estrutural-expirado-sem-aceite (CLS), quatro motivos de casamento (CAS) e tela-final-anterior-ao-fechamento (FCH). Como motivo fora da lista vira outro-*, esses casos perdiam a classificação específica no log nativo. As listas foram sincronizadas; conferi estaticamente que CLS, ENT, CAS e FCH agora têm os mesmos itens e a mesma ordem. Commit: e24fd8e.

O log resumido continua composto por sigla, pacote curto, OCR, motivo fechado, hash curto e versão de captura; a assinatura/texto bruto não entra nesse log. O dump bruto da árvore de acessibilidade é um canal separado, local e explicitamente manual para compartilhamento. O depurador fica ligado por padrão em instalações novas e pode reter conteúdo sensível exibido na tela. A descrição anterior dizia que o serviço não lia nome/endereço, o que era tecnicamente impreciso: a árvore é processada em memória e o depurador pode gravar texto bruto. Corrigi a descrição do serviço e a visão geral do README para explicitar a diferença entre processamento, registro operacional e dump de diagnóstico.

#### Privacidade e backup Android

Encontrei uma lacuna importante: o dump bruto fica em files/depurador_tela.log e a imagem OCR em files/feedback/, mas o manifesto não declarava regras de backup. Com allowBackup ausente, o padrão Android permite backup automático dos arquivos internos; isso contradizia a documentação de que os artefatos brutos nunca entram em backup.

Correção aplicada sem desativar o backup normal do app: manifesto agora referencia backup_rules.xml e data_extraction_rules.xml. Ambos excluem depurador_tela.log e feedback/ tanto do backup em nuvem quanto da transferência entre dispositivos. Os dados normais do app continuam elegíveis ao backup do sistema. Commits: 6b62e7b, 9f8865e e 864349f; disclosure/README ajustados em d70e197, bd91a97, 6ef7228 e df0ce6f.

#### Autenticação e consistência do UID

Future.timeout não cancela a operação FirebaseAuth subjacente. O login podia exceder 20 segundos, a UI receber erro, e o Firebase concluir depois alterando currentUser sem executar trocarUsuario; isso deixaria o repositório espelhando para o UID anterior. Removi o timeout genérico das mutações de autenticação. O login anônimo de inicialização mantém o limite de abertura local, mas o Future tardio agora é observado e, se concluir, atualiza o UID do repositório. No logout, o UID anterior é desvinculado imediatamente depois do signOut e antes de tentar criar uma sessão anônima; se a criação falhar, novas mutações ficam locais e não continuam sendo enviadas à conta encerrada. O executor do Credential Manager Google também passou a ser reutilizado por processo, evitando criar uma thread pool por tentativa de login.

Commits: 32d4f71, 87d4fac, 73af6d5, c956d93 e ce628ec.

#### Android, permissões e compatibilidade

- O serviço de acessibilidade declara BIND_ACCESSIBILITY_SERVICE, restringe os eventos aos pacotes da Uber/99 e usa leitura de conteúdo/captura de tela para o caso de OCR local. A ativação é feita pelo usuário nas configurações do Android; o monitoramento e a leitura pela tela têm controles internos. A descrição agora informa o escopo e a retenção do diagnóstico.
- RECORD_AUDIO é usado no fluxo de voz; POST_NOTIFICATIONS para avisos; REQUEST_INSTALL_PACKAGES para o instalador de APK após ação do usuário; REQUEST_IGNORE_BATTERY_OPTIMIZATIONS abre a configuração especial somente após toque do usuário. A revisão foi estática; os prompts não foram testados em aparelho.
- O Gradle Wrapper apontava para file:///home/hatch/workspace/tools/gradle.zip, caminho específico de outro ambiente. Foi substituído por https://services.gradle.org/distributions/gradle-8.13-all.zip, compatível com AGP 8.11.1. Commit: 54488ec.
- README atualizado para 1.66.0+72 e para esclarecer que o APK é produzido localmente, não versionado. Commit: 5b67cf0.

#### Riscos e bloqueios que permanecem

1. **Regras Firestore não versionadas.** Não há firestore.rules, firebase.json ou .firebaserc na branch. O README contém uma regra de exemplo para isolamento por UID, mas não comprova o que está implantado no console. Não declarei a configuração segura sem inspecionar as regras reais.
2. **Configuração Firebase externa.** google-services.json não está na branch, embora prepare_firebase.py dependa dele. Um checkout limpo não consegue executar o build manual sem receber esse arquivo localmente.
3. **Assinatura de produção ausente.** Os scripts assinam o APK com keystore de debug e senha padrão android. Isso é aceitável para teste/instalação pessoal, não para distribuição de produção. O atualizador confere SHA-256, pacote e versão; a confiança final da atualização também depende da chave de assinatura reconhecida pelo Android. Não há chave de release configurada.
4. **CI não compila Android.** O workflow Flutter quality faz pub get, analyze e test; não executa Gradle nem compila APK. A mudança no wrapper ainda precisa de build Android real.
5. **Sem validação de runtime.** Não foram executados analyzer, testes, build, backup/restore, prompts de permissões, login/logout, OCR ou medições de memória/bateria. A revisão é estática.

**Resultado da etapa 3/4:** taxonomia alinhada, autenticação endurecida contra conclusões tardias, dados brutos excluídos dos backups Android, disclosure corrigido e Gradle Wrapper tornado portátil. Regras Firestore implantadas, keystore de produção, configuração Firebase local e build Android continuam pendentes. Nenhuma alteração em main, merge ou publicação.



### Etapa 3/4 — integridade geral: repositório local e backup

#### Operações locais e consistência

A fila `_serializar` cobre as leituras e mutações de `LocalRepository`. As operações compostas que precisam manter duas ou mais chaves coerentes usam `setMany`: inclusão manual de corrida + lançamento diário, atualização automática + lançamento, exclusão de corrida + lançamento, fechamento + km, restauração de snapshot, remoção retroativa e limpeza total. As inserções `SeAusente` fazem verificação e gravação na mesma fila local.

A deduplicação de restauração foi revisada por identidade: lançamento e fechamento por data; corrida por ID, `sessaoId` e chave de negócio. A importação do backup é retomável por registro: se o processo parar depois de inserir o dia, a reexecução reconhece o dia compatível e continua com corridas ausentes; se parar no meio das corridas, as identidades já gravadas são puladas. Isso não equivale a uma transação global do arquivo.

#### Correções realizadas

1. **Dados legados ignorados na decisão de armazenamento vazio.** `temDadosParaMigracao()` e `restaurarSnapshotSeVazio()` consideravam lançamentos, corridas, fechamentos e configuração, mas ignoravam `resumos_importados_v1` e `registros_importacao_v1`. Um aparelho contendo apenas esses registros podia ser classificado como vazio e receber restauração inicial. Ambos os métodos agora consultam e consideram também essas duas coleções. Testes de regressão foram adicionados.
   - Commit: `dabe447eb1ca224f0edd4b2a60d9d62b6de29428`.
   - Testes: `481d4a0979f3089c4c75d8356ac3840adcc1baf0`.

2. **Backup estruturalmente truncado aceito como vazio.** O parser tratava listas principais ausentes como vazias e configuração ausente como defaults. Um JSON contendo apenas `aplicativo` e `versaoBackup` podia ser interpretado como backup válido; se a importação aplicasse configuração, poderia substituir parâmetros do motorista pelos defaults. As listas principais e o mapa de configuração do motorista agora são obrigatórios. As listas históricas auxiliares permanecem opcionais para compatibilidade.
   - Commit: `99b970ef7fd60371e5d6e900365b0a4b0f351037`.
   - Teste de regressão: `a038447cbf587abdcf346ee61276c02599acb3ef`.

#### Limitações que permanecem

- A importação é idempotente por registro, mas não é uma transação atômica por dia ou pelo backup inteiro. Se o motorista editar o lançamento depois da verificação de compatibilidade e enquanto o laço de corridas daquele dia ainda está executando, corridas do backup ainda podem ser anexadas. A correção robusta exige operação atômica por dia que valide o lançamento e insira as corridas no mesmo trecho serializado.
- `montarBackup()` obtém as coleções e configuração do repositório em snapshot serializado, mas lê meta, tema e tipo de gráfico separadamente via `Preferencias`; o arquivo pode refletir instantes ligeiramente diferentes.
- `Preferencias` engole falhas de escrita por ser best-effort. O importador pode concluir e informar `configAplicada` mesmo se uma preferência de aparelho não persistir. Não alterei o contrato global sem revisar os chamadores.
- O parser continua dependendo dos construtores dos modelos para validar tipos/campos individuais; datas são validadas estritamente, mas não foi feita uma validação semântica completa de todos os números e limites.
- Testes de regressão foram escritos, mas não executados. Não houve build nem teste de restauração em aparelho.

**Resultado da etapa 3/4:** revisão estática das operações locais e do fluxo de backup concluída; duas lacunas concretas corrigidas e cobertas por testes ainda não executados. Atomicidade global da importação, edição concorrente durante retomada e consistência das preferências permanecem riscos explícitos.


#### Etapa 4/4 — revisão final do diff e fechamento

- [x] Comparado `audit/leitor-ofertas-v72` com `main`: 38 arquivos alterados na comparação final consultada; branch estava 273 commits à frente e zero atrás antes dos dois commits finais de correção/reversão. A confirmação final do head foi `8298e37278a7d86e47a3def6dbf3112307370e4b`.
- [x] Revisados os grupos de arquivos alterados: workflow, README, manifesto/permissões e regras de backup Android, canais nativos, serviço de acessibilidade/OCR, repositórios local/Firebase, autenticação, parser/backup e testes.
- [x] Confirmado que o CI executa `flutter pub get`, `flutter analyze --no-fatal-infos --fatal-warnings` e `flutter test`. Não compila APK nem valida o build Android.
- [x] Último resultado completo observado antes da reversão: Analyze passou; Test falhou com 637 testes aprovados e 14 falhas reportadas. Falhas funcionais distintas: limite de placeholders com identidade; snapshot fechado v70; três verificações de remoção retroativa v30 (corrigidas por reversão subsequente, aguardando CI); associação OCR 99 no fechamento por espera v66; gravações simultâneas v72 no fake de teste; associação do card ao início da corrida v40. Além disso, testes de preview/v32 falham por caminho inexistente para Roboto no runner.
- [x] Registrado bloqueio de release: `android/app/build.gradle.kts` assina o tipo release com a configuração debug (senha/alias padrão); não há keystore de produção configurado. Isso não é adequado para distribuir atualizações aos usuários.
- [x] Registrada limitação de segurança verificável: não existem `firestore.rules`, `firebase.json` nem `.firebaserc` no repositório; não foi possível confirmar as regras realmente implantadas no console. O isolamento por UID no código cliente não substitui regras de segurança do Firestore.
- [x] Revisadas as regras Android de backup: dump bruto e imagem temporária de feedback são excluídos de backup em nuvem e transferência Android. A imagem de OCR é armazenada localmente por até 30 minutos e enviada apenas mediante ação explícita no fluxo de feedback.
- [x] Revisada a configuração do serviço de acessibilidade: eventos filtrados para pacotes de apps de transporte; leitura de conteúdo e captura de tela dependem de ativação pelo usuário; serviço não executa ações de aceite/recusa.
- [x] Mantido o escopo: nenhum merge, release, APK publicado ou alteração em `main`.
- [ ] CI verde — pendente. Último run observado para o commit de documentação `84bf9a8`: Analyze success, Test failure. Run da reversão `09d4035` estava queued; commit posterior `8298e37` ainda precisava disparar/receber execução no momento da revisão.
- [ ] Build Android debug/release, testes nativos e validação em aparelho — não executados.
- [ ] Outbox Firebase durável, resolução de conflitos multi-dispositivo e recuperação de evento nativo malformado — pendentes por exigirem desenho/validação específicos, não foram implementados parcialmente.

**Resultado da etapa 4/4:** revisão final do diff e documentação concluídas. A auditoria está encerrada como **revisão estática concluída com bloqueios de validação**, não como certificação de release. A branch não deve ser mesclada nem publicada até CI verde, build assinado corretamente, regras Firestore verificadas e cenários críticos validados em aparelho.


#### Detalhamento do fechamento — etapa 4/4

**Inventário do diff:** 38 caminhos alterados em relação a `main`: workflow/relatórios/README; Gradle e manifesto; regras de backup Android; canais Java/Kotlin; serviço de acessibilidade, OCR e detector; serviços Dart de backup, conta, autenticação, repositório local e Firebase; testes de regressão e fakes. A revisão não identificou necessidade de alterar `main`.

**CI:** no commit `84bf9a8`, a etapa Analyze concluiu com sucesso e Test concluiu com falha (637 aprovados, 14 falhas reportadas). As falhas de fontes Roboto são problemas de setup dos testes de preview: eles usam caminho relativo a uma instalação Flutter local que não existe no runner hospedado. As falhas funcionais restantes são separadas e não devem ser escondidas por exclusões ou relaxamento de asserts. O workflow não inclui build Android.

**Reversão preventiva:** a tentativa de tratar coleções retroativas como dados que impedem restauração violava a regra de produto já consolidada na v31. A remoção retroativa deve eliminar resumo e registro de importação, e backups antigos não podem trazê-los de volta. Por isso, reverti a mudança em `09d4035` e removi os testes incompatíveis em `8298e37`. Os testes v30 devem ser conferidos no resultado do CI após a reversão.

**Riscos de produção:**
- A assinatura release está configurada para usar debug signing; isso não deve ser usado como assinatura de distribuição.
- As regras Firestore efetivamente implantadas não estão no repositório. A inspeção de código cliente não comprova autorização no servidor.
- Sem outbox persistente, uma falha após salvar localmente pode não ser repetida na nuvem após reinício.
- Sem política de conflito entre dispositivos, gravações concorrentes em documentos iguais podem sobrescrever dados.
- Sem teste em aparelho, não há evidência de que o leitor se mantém estável em condições reais de Uber/99, overlay, suspensão, reinício e rede intermitente.
- Um evento nativo malformado pode permanecer na fila e impedir drenagens futuras; descarte automático foi evitado para não perder dado válido.
- Importação de backup é retomável por registro, mas não transacional por dia/arquivo inteiro.

**Commits finais desta revisão:** `09d4035` (reversão da semântica retroativa), `8298e37` (remoção dos testes incompatíveis), `538f495` (plano mestre final) e `f225ef8` (relatório final). Head verificado: `f225ef8bc3606fff9dd2a3ca233db4ff6e7bf824`; 277 commits à frente e zero atrás de `main`; 38 arquivos no diff.

**Estado de execução no encerramento:** os workflows automáticos dos commits de reversão e documentação estavam em fila/em execução; nenhum resultado posterior à reversão foi confirmado nesta auditoria. Não foram executados testes locais, build Android, testes nativos ou validação em aparelho.

#### Integração na v73 (27/12/2026, após o encerramento)

Por ordem do Marcus ("A auditoria terminou. Pode fazer o que é necessário."), a branch foi integrada no projeto local como v73/1.67.0+73, sucedendo a v72 segurada e nunca publicada. Correções de CI sobre `c11aacc` (commit local `701f9df`, push `1c5a33a`): previews tolerantes a fonte/PNG ausentes no runner, mocks de storage tratando `setMany`, janela de associação de 10 min só no aceite (30 min em andamento/encerrada — risco residual: sem âncora no início da corrida quando o aceite não foi capturado, card recusado dentro da retenção pode confirmar no fechamento), placeholder vazio sem casar identidade com retrato identificado e tempo estimado sem separar identidade. Revisão do diff contra as 8 prioridades gerou duas correções adicionais com teste: nota do passageiro fora da chave persistida de cards pendentes; card estrutural Uber contado como `estrutural` no nativo, sem inflar o contador de exclusiva. Conflito de categoria como exclusão foi testado e revertido: o cenário v70 prova que a tela de aceite pode exibir categoria diversa da do card, e excluir perderia casamento legítimo — fica a penalidade de -40 e o residual de único candidato de outra categoria poder casar. Validação local executada: `flutter analyze --no-fatal-infos --fatal-warnings` sem erro/warning (9 infos) e suíte completa passando; APK release assinado com a mesma chave e zipalign -P 16. CI remoto só confirma após o push da correção. Prova de rua segue pendente pelo critério vigente; riscos residuais acima (outbox, conflito multi-dispositivo, regras Firestore, evento malformado) permanecem.

---

## Apêndice B — Plano mestre da auditoria v72 (histórico)

Plano e registro de execução da auditoria, preservados como histórico. O plano vigente de pendências é a §8 deste manual.

**Branch de trabalho:** `audit/leitor-ofertas-v72`  
**Regra de escopo:** não criar novas listas paralelas. Toda descoberta entra como subtarefa do item existente; mudança de escopo exige registrar justificativa neste arquivo.  
**Regra de conclusão:** item só passa para concluído com evidência reproduzível (teste, build, inspeção de código ou validação em aparelho, conforme o tipo). Revisão estática não equivale a teste executado.

### 0. Regras de execução
- [ ] Trabalhar exclusivamente na branch de auditoria.
- [ ] Não alterar `main`, abrir merge, publicar release ou APK sem autorização explícita.
- [ ] A cada etapa, atualizar este mesmo arquivo e o relatório `AUDITORIA_LEITOR_V72.md`.
- [ ] Não marcar testes como aprovados sem executá-los.
- [ ] Quando o ambiente não permitir executar uma validação, registrar bloqueio concreto e instruções para removê-lo.
- [ ] Não ampliar escopo com ideias novas; descobertas entram como subtarefas nos grupos abaixo.

### 1. Integridade e sincronização Firebase
- [x] 1.1 Auditar estaticamente a fila serializada, propagação de erros e comportamento após falha de uma operação; validação de rede/emulador pendente.
- [x] 1.2 Auditar estaticamente captura do UID e alternância de conta durante mutações locais; teste concorrente em duas contas pendente.
- [x] 1.3 Auditar snapshot imutável, ordem e consistência de valores do mesmo dia (o método `_pushLancamento` não existe nesta versão; o espelhamento usa o resultado local capturado).
- [ ] 1.4 Implementar outbox durável com identificador, estado pendente/confirmado, retry com backoff e idempotência.
- [x] 1.5 Revisar estaticamente logout/troca de conta: operações enfileiradas mantêm UID capturado; durabilidade após encerramento do processo continua pendente.
- [ ] 1.6 Definir e implementar política de conflito entre dispositivos (versão/revisão e regra de resolução).
- [x] 1.7 Auditar estaticamente exclusões, limpeza total e remoção retroativa, incluindo retry após falha parcial entre lotes.
- [ ] 1.8 Testar Firestore Emulator: offline, reconexão, duplicação, falha entre lotes, duas contas e dois clientes.
- [x] 1.9 Revisar estaticamente migração local/nuvem, marcador de migração e proteção contra restauração concorrente; cenários reais pendentes.

### 2. Integridade local, backup e restauração
- [x] 2.1 Revisar estaticamente as operações read-modify-write e a fila serializada do repositório local; execução concorrente real continua pendente.
- [x] 2.2 Revisar estaticamente exclusão/restauração de corridas, lançamentos, fechamentos e dados importados; testes de integração continuam pendentes.
- [x] 2.3 Revisar estaticamente deduplicação por ID, sessão e chave de negócio; validação automatizada de todos os caminhos continua pendente.
- [ ] 2.4 Validar importação interrompida e retomada sem perder registros nem duplicar.
- [ ] 2.5 Validar datas impossíveis, campos inválidos, listas malformadas e compatibilidade de versões.
- [x] 2.6 Revisar estaticamente restauração em armazenamento vazio e proteção contra sobrescrita durante download; testes novos escritos, mas não executados.
- [ ] 2.7 Testar backup/restore com conjuntos pequenos, grandes, parciais e conflitantes.

### 3. Leitura Android e ciclo de eventos
- [x] 3.1 Revisar estaticamente captura, OCR, geometria, ciclo de vida de bitmaps e concorrência de callbacks; validação de runtime permanece pendente.
- [x] 3.2 Auditar estaticamente fila nativa: limite, prioridades, UUID, peek/confirm, falha de persistência e persistência no reinício. Validação de saturação/aparelho permanece no item 3.3/3.12.
- [ ] 3.3 Testar saturação com 300 eventos fracos, andamento e todos prioritários.
- [x] 3.4 Revisar estaticamente ordenação temporal e eventos duplicados/atrasados entre lotes; testes de carga/aparelho pendentes.
- [x] 3.5 Revisar estaticamente transições de aceite, embarque, espera, andamento e encerramento, inclusive corridas encadeadas; validação em aparelho pendente.
- [x] 3.6 Revisar guardas de eventos terminais antigos; testes temporais em aparelho pendentes.
- [x] 3.7 Revisar estaticamente associação retroativa de OCR por app/categoria/tempo; cenários reais pendentes.
- [x] 3.8 Revisar estaticamente assinatura/deduplicação de captura e janela de 10 segundos; concorrência real pendente.
- [x] 3.9 Revisar estaticamente limite de placeholders vazios por aplicativo (máximo 3); teste de identidade/capacidade ainda falha no CI.
- [ ] 3.10 Validar expiração de ofertas e casamento temporal com aceite.
- [x] 3.11 Auditar estaticamente thread de AccessibilityService, executor, chamadas SharedPreferences e risco de bloqueio. Medição em aparelho permanece pendente.
- [ ] 3.12 Testar ciclo completo em dispositivo com Uber e 99.

### 4. Diagnóstico e observabilidade
- [x] 4.1 Auditar estaticamente consistência de CLS/ENT/CAS/FCH e contadores; listas nativa/Dart sincronizadas.
- [x] 4.2 Revisar pontos relevantes de descarte/falha e taxonomia fechada; sem cobertura de runtime.
- [x] 4.3 Revisar privacidade dos logs; dump bruto separado, disclosure corrigido e arquivos excluídos do backup Android.
- [ ] 4.4 Validar diagnóstico em cenários de sucesso, falha, duplicação e saturação.

### 5. Qualidade, segurança e compatibilidade
- [x] 5.1 Revisar permissões Android e Accessibility disclosure; fluxo de ativação só inspecionado estaticamente.
- [x] 5.2 Revisar estaticamente armazenamento local, credenciais e isolamento por UID. Regras Firestore implantadas não verificáveis: firestore.rules/firebase.json ausentes; README contém apenas instrução/exemplo.
- [x] 5.3 Revisar exceções/timeouts e estado após falha; corrigidos timeouts não canceláveis no fluxo Auth.
- [x] 5.4 Revisar estaticamente limites de memória/CPU/bateria e ciclo de vida OCR; métricas reais em aparelho pendentes.
- [x] 5.5 Revisar SDK/dependências e corrigir wrapper Gradle local não portátil; build Android continua pendente.
- [x] 5.6 Revisar login/logout/restauração; corrigidos riscos de UID após timeout e logout.

### 6. Validação automatizada e build
- [x] 6.1 Toolchain Flutter/Dart compatível disponível no runner GitHub Actions; ambiente local desta sessão não foi usado.
- [ ] 6.2 Executar `dart format --output=none --set-exit-if-changed .`.
- [x] 6.3 `flutter analyze --no-fatal-infos --fatal-warnings` passou no CI; infos não são bloqueantes. Isso não equivale a análise sem infos.
- [ ] 6.4 Executar `flutter test` completo e corrigir falhas.
- [ ] 6.5 Executar testes nativos Android/Java/Kotlin disponíveis.
- [ ] 6.6 Executar build Android debug.
- [ ] 6.7 Executar build Android release (sem publicar).
- [x] 6.8 CI configurado para executar `pub get`, `flutter analyze` e `flutter test` em push/PR; não executa build Android.

### 7. Validação manual em aparelho
- [ ] 7.1 Instalar build debug em aparelho de teste.
- [ ] 7.2 Testar Uber: oferta legível, oferta estrutural, aceite, andamento, encerramento.
- [ ] 7.3 Testar 99: oferta, aceite, andamento, encerramento.
- [ ] 7.4 Testar corridas consecutivas e eventos atrasados.
- [ ] 7.5 Testar bloqueio/desbloqueio de tela, troca de aplicativo e overlays.
- [ ] 7.6 Testar perda de rede, reconexão, fechamento forçado e reinício.
- [ ] 7.7 Testar troca de conta, backup, restauração e exclusão.
- [ ] 7.8 Conferir registros e valores no aparelho e no Firestore após cada cenário.

### 8. Fechamento
- [x] 8.1 Relatório técnico atualizado com achados, correções, evidências e limitações.
- [x] 8.2 Diff final revisado: 38 arquivos alterados em relação a `main`; branch sem commits atrás. `main` não foi alterada.
- [ ] 8.3 Confirmar CI verde e builds reproduzíveis.
- [ ] 8.4 Registrar resultado dos testes de aparelho.
- [x] 8.5 Resumo final entregue; itens não executáveis e riscos residuais discriminados.
- [x] 8.6 Nenhum merge/publicação realizado; qualquer ação futura exige autorização explícita.

### Estado inicial (27/12/2026)
- Branch já contém correções e testes adicionados em etapas anteriores; os testes ainda não foram executados.
- A fila Firebase em memória e a prioridade de descarte Android já foram implementadas, mas ainda precisam das validações descritas.
- Não há Flutter/Dart/Gradle disponíveis no ambiente de trabalho conhecido.
- Nenhum workflow ou status CI foi encontrado no último commit verificado.
- Nenhuma validação em aparelho foi realizada nesta auditoria.
- **Nenhum item deste plano é considerado concluído apenas por existir código ou teste escrito.**


#### Correção da revisão de integridade local (27/12/2026)

- [x] Revisão dos testes CI revelou que a alteração que passou a considerar `resumos_importados_v1` e `registros_importacao_v1` como dados que impedem restauração era incompatível com a decisão v31 de remover o histórico retroativo: os testes `v30_test.dart` exigem que essas coleções sejam apagadas e não ressuscitem via backup antigo.
- [x] Revertida essa mudança nos dois métodos (`temDadosParaMigracao` e `restaurarSnapshotSeVazio`) e removidos os testes de regressão incompatíveis. Não se deve preservar dados retroativos que a regra de produto determina descartar.
- [x] Mantida a correção independente do parser de backup truncado: coleções principais e configuração do motorista são obrigatórias; listas auxiliares retroativas continuam opcionais.
- [ ] Aguardar CI do commit de reversão para confirmar que os três casos v30 voltaram a passar. O workflow do commit anterior estava queued no momento do fechamento; não declarar aprovação sem resultado.

**Evidência:** commits `09d4035` (reversão da semântica incompatível) e `8298e37` (remoção dos testes incompatíveis).

### Registro de execução

#### Etapa atual — sincronização Firebase
- [x] Criado este plano mestre único.
- [x] Revisão estática inicial da fila Firebase e das chamadas de espelhamento.
- [x] Corrigida migração inicial para incluir corridas sem ID/sessão usando a chave determinística.
- [x] Migração deixa de marcar UID como migrado quando a limpeza/tombstone do retroativo falha.
- [x] Comentários do repositório atualizados para não prometer durabilidade que ainda não existe.
- [ ] Testes automatizados para esses caminhos — ainda não executados.
- [ ] Outbox durável — pendente.
- [ ] Snapshot imutável do lançamento diário — pendente.
- [ ] Testes de troca de conta e falhas de rede — pendentes.

**Evidência de código:** commits `3fca843` e `081202f` na branch de auditoria.  
**Validação:** revisão estática via GitHub; nenhum teste Flutter/Android foi executado neste ambiente.

#### Etapa atual — revisão de fila de ofertas e migração
- [x] Confirmado limite de três placeholders vazios por app na implementação.
- [x] Confirmado teste automatizado escrito para limite e preservação de retratos identificados.
- [x] Corrigida migração inicial para não ignorar corridas sem ID.
- [x] Corrigida condição que marcava UID migrado mesmo quando limpeza/tombstone falhava.
- [ ] Executar testes correspondentes — pendente por ausência da toolchain no ambiente atual.
- [ ] Outbox durável e resolução de conflito entre dispositivos — continuam como próximas tarefas da seção 1.

#### Infraestrutura de validação
- [x] Adicionado workflow GitHub Actions `.github/workflows/flutter-quality.yml` para `flutter pub get`, `flutter analyze` e `flutter test` em push na branch de auditoria e pull requests.
- [ ] Confirmar execução real do workflow e corrigir falhas — ainda não apareceu execução/status para o commit que adicionou o workflow.
- [ ] Build Android debug/release permanece pendente; o workflow inicial não compila APK para evitar assumir que o keystore customizado existe no runner.


#### Validação CI — primeira execução real (27/12/2026)
- [x] Workflow executou no GitHub Actions com Flutter 3.50.4 e Java 17.
- [x] Dependências foram resolvidas.
- [x] CI revelou erros de sintaxe em `lib/services/backup.dart` e nulabilidade em `test/services/repository_snapshot_test.dart`.
- [x] Corrigida a função `_dataValida` com validação estrita de ano/mês/dia e rejeição de datas normalizadas.
- [x] Corrigidos os argumentos nullable nos testes de snapshot.
- [ ] Aguardar e avaliar nova execução CI no commit `13139bf0696d71f795a5b627ea75aa5e3482ca83` (run 4, inicialmente queued).
- [ ] Corrigir todas as falhas seguintes e só então executar a suíte completa.

**Evidência:** execução anterior falhou em `flutter analyze`; `flutter test` foi ignorado por causa do erro. Não há aprovação ainda.


#### Continuação — identidade na exclusão de corridas
- [x] Revisada a exclusão local: ela não considerava `sessaoId`, embora registro/atualização e restauração usem essa identidade.
- [x] Exclusão local agora procura por ID, depois ID de sessão, e por fim chave de negócio.
- [x] Exclusão via Firestore resolve o registro efetivamente existente antes de apagar; usa a identidade/documento da corrida encontrada, não a chave possivelmente desatualizada recebida pela tela.
- [x] Se nenhuma corrida local corresponde, não envia delete remoto especulativo.
- [ ] Outbox durável e conflito multi-dispositivo continuam pendentes.
- [ ] Validação automatizada foi deixada em segundo plano conforme orientação do usuário; não marcar como aprovada.

**Commits:** `2c2de07`, `ad2d3a4`, `2ab7d84`.


#### Continuação — falha explícita na limpeza remota
- [x] Revisado `limparTodosDados()`: a limpeza Firestore capturava exceções e retornava normalmente, permitindo que o chamador interpretasse limpeza local + remota como sucesso mesmo quando documentos remotos permaneciam.
- [x] Removido o engolimento da exceção: a exclusão local continua concluída, mas a falha remota agora é propagada ao chamador; a fila serializada permanece recuperável para operações posteriores.
- [ ] Implementar outbox durável/retry para garantir conclusão posterior sem depender de nova ação do usuário — pendente; não foi improvisada nesta correção.
- [ ] Validar falha entre lotes e repetição da limpeza com Firestore Emulator/aparelho — pendente.

**Evidência:** commit `5327746` em `lib/services/firebase_repository.dart`. Revisão estática; sem teste/build executado por orientação do usuário.


#### Continuação — recuperação do agendador Android
- [x] Revisado `agendarProcessamento()`: a flag `executorOcupado` era ativada antes de `executor.execute()`, mas uma `RejectedExecutionException` escapava sem liberar a flag. Isso poderia bloquear permanentemente novas drenagens.
- [x] A submissão agora captura rejeição, libera a flag sob o mesmo monitor das filas e registra o erro. Os itens ainda enfileirados permanecem disponíveis para uma tentativa posterior quando uma nova captura chegar.
- [ ] Simular rejeição do executor e validar retomada em teste nativo/aparelho — pendente.

**Evidência:** commits `fa9c056` e `24428f9` em `CorridaAccessibilityService.java`. Revisão estática; sem compilação Android.


#### Continuação — limite de memória da deduplicação nativa
- [x] Identificado crescimento sem limite do mapa `ultimoEnfileirado`: cada assinatura inédita de tela permanecia na memória mesmo depois da janela de deduplicação de 8 segundos.
- [x] Adicionada poda das entradas com mais de 8 segundos e teto defensivo de 512 chaves; ao atingir o teto, remove a entrada de timestamp mais antigo antes de inserir a nova.
- [ ] Medir em aparelho a taxa de chaves em 8 segundos e ajustar o teto se o uso real mostrar pressão ou perda de deduplicação — pendente.

**Evidência:** commit `435b628` em `CorridaAccessibilityService.java`. Revisão estática; sem teste de carga.


#### Continuação — associação temporal e caches Android
- [x] Corrigida a seleção de corrida para tela final com valor: antes escolhia a primeira corrida pendente na ordem reversa da lista; agora seleciona a pendente compatível do mesmo app/categoria com menor distância temporal não negativa, dentro de 4 horas.
- [x] Corrigida a associação de tela final reaberta: antes escolhia a primeira corrida fechada na ordem reversa; agora seleciona a corrida compatível temporalmente mais próxima dentro de 45 minutos. Isso reduz associação da tela de uma corrida à corrida consecutiva anterior.
- [x] Limitado o cache `ultimaColetaPacote`: remove chaves com 60 s ou mais e mantém teto de 128 janelas.
- [x] Limitado `ultimaAssinaturaDiag` a 128 chaves, evitando crescimento por raízes/janelas transitórias.
- [ ] Criar casos automatizados para duas corridas consecutivas do mesmo app/categoria e medir a rotatividade de window IDs em aparelho — pendente.

**Evidências:** commit `d85f70a` em `leitura_corrida.dart`; commit `b430c7a` em `CorridaAccessibilityService.java`. Revisão estática; sem testes/build/aparelho.


#### Continuação — preservação da configuração remota na migração
- [x] Identificado risco em `_restaurarSeLocalVazioInterno()`: quando havia corridas/lançamentos locais mas nenhuma chave de configuração persistida, `carregarConfig()` devolvia defaults e a migração os gravava sobre `config/motorista` da conta remota.
- [x] Adicionado `LocalRepository.temConfigSalva()` para distinguir configuração explicitamente persistida de defaults em memória.
- [x] Migração só envia configuração local quando a chave realmente existe; assim, histórico local pode ser migrado sem sobrescrever preferências remotas com valores padrão.
- [ ] Validar com dois perfis/contas: local com corridas e sem config, remoto com preferências não padrão — pendente.

**Evidências:** commits `abf32b9` em `repository.dart` e `9b9422c` em `firebase_repository.dart`. Revisão estática; sem testes/Firestore Emulator.


#### Continuação — exclusão com data divergente
- [x] Revisada a exclusão local após a resolução por ID/sessão: o cálculo de `kmAntes` ainda usava `c.data` da cópia recebida pela interface, que pode estar desatualizada.
- [x] O cálculo agora usa a data da corrida efetivamente encontrada no armazenamento antes de removê-la. Isso mantém o teste de “km manual vs. automático” no dia correto.
- [ ] Criar caso de regressão com mesmo ID/sessão e data divergente entre objeto recebido e registro persistido — pendente.

**Evidência:** commit `747936e` em `repository.dart`. Revisão estática; sem teste executado.


#### Continuação — integridade estrutural do backup
- [x] Detectada corrupção estrutural em `backup.dart`: 1.006 linhas com quatro cópias de `analisarBackup`, quatro importadores, quatro classes `ServicoArquivoBackup` e fragmentos de `_dataValida` fora de qualquer função.
- [x] Reconstruído o arquivo em 348 linhas, preservando cabeçalho/modelos, validação estrita de datas, rejeição de listas malformadas, compatibilidade de dia para retomada, importação mesclada e ponte SAF; agora há uma única declaração de cada função/classe.
- [x] Deduplicação da importação de corridas alinhada com o repositório: verifica e atualiza ID, `sessaoId` e chave de negócio, em vez de conferir somente `chaveDedupe`.
- [ ] Executar `dart format`, `flutter analyze` e testes de backup — pendente por orientação de não priorizar testes/toolchain indisponível.
- [ ] Testar colisão concorrente durante importação (entre leitura de identidades e restauração) — pendente.

**Evidências:** commit `73b1b7f` reconstrói o arquivo; commit `cec050e` alinha identidades da importação. Revisão estrutural estática; sem execução.


#### Continuação — confirmação da fila nativa e serialização Firebase
- [x] Confirmação de lote da fila nativa agora executa o `SharedPreferences.commit()` em executor serial dedicado, fora da thread principal. A trava compartilhada com o produtor permanece mantida durante leitura, remoção e persistência, evitando que um evento recém-enfileirado seja perdido por sobrescrita.
- [x] Removidos timeouts externos de 15s de operações que rodam dentro da fila serial Firebase (migração, leituras/commits de limpeza retroativa e limpeza total). `Future.timeout` não cancela a operação original; liberar a fila após o timeout permitiria que a requisição antiga terminasse depois de uma mutação mais nova, quebrando a garantia de ordenação.
- [ ] Validar no dispositivo a confirmação de lote com fila recebendo eventos simultaneamente — pendente.
- [ ] Validar recuperação Firebase com rede lenta/intermitente e alternância de conta — pendente.
- [ ] Avaliar durabilidade de sincronização remota (outbox/retry persistente); continua sendo limitação conhecida, não resolvida nesta etapa.

**Evidências:** commits `18c317b` (confirmação da fila fora da thread principal) e `5631ef9` (preserva serialização Firebase diante de chamadas lentas). Revisão estática; nenhum teste/build executado.

- [x] Unificada a durabilidade do canal de armazenamento: `set` agora também aguarda `SharedPreferences.commit()` no executor dedicado, como `setMany`. Antes, `set` respondia após `apply()`, permitindo que o chamador tratasse a gravação como concluída antes da persistência em disco.
- [ ] Validar no dispositivo a sequência de gravações simples/múltiplas e encerramento imediato do processo — pendente.


#### Continuação — snapshot consistente e restauração sem sobrescrita concorrente
- [x] Adicionado `SnapshotControle` e `obterSnapshot()`: a implementação local lê lançamentos, corridas, fechamentos, resumos, registros e configuração dentro de uma única entrada da fila serializada.
- [x] `montarBackup()` passou a consumir esse snapshot, evitando um backup híbrido em que cada coleção poderia refletir um instante diferente por mutações entre leituras.
- [x] Adicionadas operações atômicas `salvarLancamentoSeAusente`, `restaurarCorridaSeAusente` e `restaurarFechamentoSeAusente`. A checagem e a gravação ocorrem na mesma fila local.
- [x] O importador usa essas operações e contabiliza como importado apenas o registro efetivamente inserido; se o dia surgir durante a importação, verifica compatibilidade antes de permitir a retomada das corridas daquele dia.
- [x] O wrapper Firebase só espelha os novos lançamentos, corridas e fechamentos quando a inserção local realmente ocorreu; evita que uma tentativa de restauração concorrente sobrescreva documento remoto correspondente.
- [ ] Validar importação simultânea com edição manual do mesmo dia, corrida e fechamento — pendente.
- [ ] Avaliar atomicidade global do backup completo (coleções + configurações de preferências): a leitura de dados do repositório é consistente, mas preferências não pertencentes ao repositório ainda são lidas separadamente.

**Evidências:** commits `584fa7e`, `e73e48c`, `32b5fec`, `e7218da`, `a26cded`, `a2d5909`, `180cf70`, `b9c7d53` e `ec9e989`. Revisão estática; sem testes/build.

#### Continuação — proteção contra embarque atrasado sem alvo
- [x] Identificada lacuna na proteção temporal do ciclo: andamento antigo sem alvo era descartado quando já existia uma corrida posterior, mas um callback de embarque (Cheguei / Aguardando passageiro) podia seguir até a criação de um novo rascunho.
- [x] Adicionada guarda específica para embarque sem alvo: descarta somente quando existe corrida automática posterior do mesmo app, não agendada, não cancelada e já atualizada ao menos no início do ciclo.
- [x] Aceites fortes sem sinal de embarque e eventos com alvo existente não passam pela nova guarda; a regra de encadeamento permanece intacta.
- [x] Adicionado motivo fechado embarque-atrasado-sem-alvo e teste de integração para o cenário.
- [ ] Executar teste em aparelho com callback de embarque atrasado e confirmar que nenhum embarque legítimo é suprimido — pendente.

**Evidências:** commits f468eed, 5b40975 e f4721d7. Alteração revisada estaticamente; testes/build não executados conforme prioridade definida pelo usuário.

#### Continuação — auditoria de recuperação Firebase (sem implementação especulativa)
- [x] Revisada a fila _enfileirarNuvem: a cadeia serial continua utilizável após rejeição; o erro da operação original é propagado ao chamador e a continuação interna absorve a falha anterior para permitir a próxima operação.
- [x] Confirmado que _espelhar é fire-and-forget: falhas são registradas em log, mas não deixam uma operação pendente persistida. Reiniciar o app não garante replay dessa gravação.
- [x] Confirmado que a marca uidMigrado evita reenviar toda a base em cada abertura; portanto, simplesmente remover a marca ou forçar migração recorrente não é uma correção segura para a ausência de outbox e pode aumentar carga e sobrescritas.
- [x] Revisada a limpeza retroativa: operações em lotes de até 450 são idempotentes em retry; se um lote intermediário falhar, a tentativa posterior reconsulta o estado remoto e pode continuar. O tombstone só é gravado no lote final.
- [x] Confirmado limite da migração multi-dispositivo: quando o local tem dados, os documentos locais são enviados por ID, mas documentos remotos exclusivos não são reconciliados nem há resolução de conflito. Isso permanece uma limitação conhecida.
- [ ] Projetar e implementar outbox durável, com operação/tombstone e UID capturados, ID idempotente, gravação atômica junto da mutação local, confirmação somente após commit remoto e retry com backoff — pendente; não implementar parcialmente.
- [ ] Definir política explícita para conflito entre dispositivos (última gravação, versão/updatedAt, ou resolução por entidade) antes de sincronização bidirecional — pendente.
- [ ] Validar interrupção do processo em cada fronteira: após gravação local, após enfileirar, durante commit remoto e antes de confirmar outbox — pendente.

**Conclusão desta etapa:** não foi feita alteração de código no Firebase nesta passagem. A implementação parcial de outbox sem atomicidade com a gravação local criaria falsa garantia de durabilidade. A especificação acima é requisito para a próxima implementação. Revisão estática; sem testes, emulator ou aparelho.


#### Etapa 1/4 — canal Android ↔ Flutter (revisão estática concluída)

- [x] Conferido o contrato entre os métodos nativos de LeituraCorridaChannel e as chamadas Dart: todos os métodos de leitura/confirmacão usados pelo pipeline possuem implementação correspondente; get/set pertencem ao canal de armazenamento separado em MainActivity.
- [x] Confirmado que espiarFila lê sob TRAVA_FILA sem remover; o produtor usa a mesma trava e persiste a fila com commit antes de seguir.
- [x] Confirmado que confirmarFila usa UUID para eventos novos e fallback timestamp+pacote+textos apenas para registros legados sem UUID; a fila restante é persistida com commit antes de responder sucesso ao Dart.
- [x] Confirmado que a confirmação roda em executor serial fora da thread principal e devolve o resultado pela UI thread. Rejeição do executor e falha do commit são propagadas como erro de canal.
- [x] Revisada a ordem Dart: carrega eventos, processa, grava corridas, grava cards pendentes e só então confirma o lote. Se falha antes da confirmação, o lote continua disponível; repetição depende da idempotência do repositório.
- [x] Corrigido bug de deduplicação pré-persistência: ultimoEnfileirado e ultimoAndamentoFilaMs eram atualizados antes do SharedPreferences.commit. Se commit falhasse, uma captura idêntica podia ser descartada pela janela de 8s/60s apesar de nunca ter sido persistida. As duas marcas agora só são atualizadas após commit bem-sucedido.
- [ ] Quarentena/recuperação de lote malformado: um JSON/evento inválido causa erro no processamento Dart; o catch preserva a fila (correto para não perder dados), mas o mesmo item pode bloquear drenagens futuras até reparo manual. Não foi implementado descarte automático, pois isso poderia perder evento válido.
- [ ] Verificar em aparelho recriação/destruição de Activity/FlutterEngine durante confirmarFila, concorrência real entre produtor e confirmação, morte de processo e saturação durante processamento.
- [ ] Testes nativos/Flutter não executados conforme orientação do usuário.

**Evidência de correção:** commit 1468bed440d48abbffde8743f47f348127768d37 em CorridaAccessibilityService.java. A revisão não encontrou incompatibilidade nos métodos atualmente chamados pelo Dart. A confirmação da fila é durável no nível SharedPreferences, mas não há transação única entre gravações individuais de corridas, cards pendentes e confirmação nativa; a recuperação usa reprocessamento idempotente, não atomicidade distribuída.


#### Etapa 2/4 — Firebase e integridade da sincronização (revisão estática concluída)

- [x] Fila _enfileirarNuvem: a cadeia absorve falhas apenas na continuação interna para não ficar envenenada; a Future da operação original ainda propaga o erro ao chamador.
- [x] Todas as mutações remotas revisadas capturam uidAlvo no início e reservam posição na fila remota antes de aguardar a mutação local. A troca de usuário altera o UID ativo e enfileira a transição; operações já reservadas conservam o UID anterior, novas operações entram depois da transição.
- [x] As mutações que atualizam corrida e lançamento diário usam o resultado imutável produzido na mesma operação serial local. Isso evita reler um lançamento mais novo ou pertencente a outra conta quando a escrita remota finalmente executar.
- [x] Exclusão de corrida resolve a entidade realmente persistida e usa o resultado da exclusão para atualizar a nuvem. Não envia delete especulativo quando não encontra registro local.
- [x] Limpeza retroativa consulta o estado remoto, planeja a remoção, usa lotes de 450 (abaixo do limite do Firestore) e grava o tombstone no lote final. A operação é repetível após falha parcial; a próxima tentativa reconsulta o estado.
- [x] Limpeza total é ordenada na mesma fila das gravações e propaga erro remoto depois de limpar localmente; não comunica sucesso integral quando a nuvem falha.
- [x] Migração/restauração: marca UID apenas depois da operação completa; falha na limpeza do retroativo interrompe a marcação; restauração local usa uma única operação serial e se recusa a sobrescrever dados que surgiram durante o download.
- [ ] Outbox durável — continua ausente. _espelharApos é fire-and-forget e a fila existe apenas em memória. Encerrar o processo depois da gravação local e antes do commit remoto pode deixar a nuvem desatualizada sem replay garantido.
- [ ] Política de conflito multi-dispositivo — continua ausente. O espelhamento usa set por documento e não há revisão monotônica, updatedAt confiável, compare-and-set nem merge por entidade. Dois dispositivos podem sobrescrever alterações um do outro; a fila serializa somente dentro de uma instância.
- [ ] Firestore Emulator / duas contas / dois dispositivos / falha entre lotes — não executados.
- [ ] Observação adicional: migração inicial com dados locais envia documentos conhecidos, mas não reconcilia documentos remotos exclusivos que não existem no aparelho atual. Isso é coerente com a política atual de fonte local, mas não constitui sincronização bidirecional.

**Decisão técnica:** nenhuma outbox parcial foi adicionada. Para oferecer garantia real, o registro pendente precisa ser persistido atomicamente junto da mutação local (mesmo setMany/transação local), incluir UID, ID idempotente, tipo de operação, destino e payload/tombstone, e só ser removido após confirmação remota. Registrar pendência depois da gravação local deixa uma janela de crash; registrar antes pode publicar na nuvem uma mutação local que nunca foi confirmada. A política de conflito deve ser definida antes de ativar reconciliação bidirecional.

**Resultado:** etapa concluída quanto à inspeção estática e classificação de riscos; nenhuma alteração de código Firebase foi feita porque não havia correção segura e localizada que substituísse o desenho de sincronização. Nenhum teste, Firestore Emulator ou aparelho foi executado. A ausência de outbox e resolução de conflito permanece risco funcional conhecido, não item aprovado.


#### Etapa 3/4 — diagnóstico, segurança, permissões e compatibilidade (revisão estática concluída)

- [x] Taxonomia nativa/Dart comparada item a item. Java não continha 1 motivo CLS, 4 CAS e 1 FCH presentes no Dart; esses casos eram rebaixados para outro-* e perdiam granularidade. Listas sincronizadas e igualdade estática conferida.
- [x] Fluxo de autenticação revisado: Future.timeout não cancela FirebaseAuth. Login poderia concluir após a UI reportar timeout e deixar o UID do FirestoreRepository antigo. Timeout removido das mutações Auth; login anônimo inicial mantém abertura fail-open, mas acompanha o Future tardio e troca o UID ao concluir. Logout agora desvincula o UID anterior imediatamente antes de tentar nova sessão anônima.
- [x] Executor do Credential Manager do Google passa a ser único por processo; antes era criado um executor por tentativa sem shutdown.
- [x] Disclosure de acessibilidade corrigido: o serviço processa conteúdo acessível da tela em memória; nome/endereço não entram no registro operacional, mas o depurador local ligado por padrão em novas instalações pode reter texto bruto, inclusive dados pessoais, em arquivo local.
- [x] Backups Android: allowBackup continua habilitado para os dados normais do app, mas depurador_tela.log e files/feedback/ são excluídos tanto do backup em nuvem quanto da transferência entre aparelhos, nas regras legadas e Android 12+.
- [x] Gradle Wrapper deixou de apontar para /home/hatch/workspace/tools/gradle.zip (caminho local inexistente em checkout limpo) e passou a usar a distribuição oficial Gradle 8.13, compatível com AGP 8.11.1.
- [x] README atualizado para versão 1.66.0+72, requisitos de build e comportamento real de privacidade.
- [ ] Regras Firestore implantadas não puderam ser verificadas: não há firestore.rules, firebase.json ou .firebaserc no repositório; o README contém um exemplo, não prova o estado do console.
- [ ] google-services.json não está versionado; build manual depende de arquivo local externo. O script prepare_firebase.py exige esse arquivo.
- [ ] Assinatura release usa keystore de debug e senha padrão android nos scripts de build. Serve para teste/instalação pessoal, não é uma cadeia de assinatura de produção. Não existe keystore de release configurado neste repositório.
- [ ] CI Flutter quality executa apenas pub get, flutter analyze e flutter test; não compila o APK Android nem valida manifesto/recursos Gradle. Build Android não executado nesta etapa.
- [ ] Fluxos Auth, restauração, backup/transferência, prompt de acessibilidade, instalador e consumo real não foram testados em aparelho.

**Resultado:** etapa 3 concluída quanto à inspeção estática e correções localizadas. Riscos de regras implantadas, assinatura de produção, configuração Firebase e validação Android permanecem explicitamente abertos. Nenhum teste/build foi executado; main permanece intocada.



#### Etapa 3/4 — integridade geral: repositório local e backup

- [x] Revisadas estaticamente as operações read-modify-write de LocalRepository. A fila `_serializar` cobre leituras e mutações; operações compostas corrida+lançamento, fechamento+km, limpeza retroativa e limpeza total usam `setMany` para persistir as chaves relacionadas juntas.
- [x] Revisadas as identidades de restauração: lançamentos/fechamentos por data; corridas por ID, sessão e chave de negócio. Inserções `SeAusente` verificam e gravam dentro da mesma fila local.
- [x] Revisada a retomada da importação: dia novo é inserido sem sobrescrita; dia preexistente só recebe corridas ausentes se os totais continuarem compatíveis; reexecução pula identidades já inseridas. A retomada é idempotente por registro, não uma transação global.
- [x] Corrigida lacuna na detecção de armazenamento local: `temDadosParaMigracao` e `restaurarSnapshotSeVazio` ignoravam `resumos_importados_v1` e `registros_importacao_v1`. Dados legados isolados podiam ser tratados como armazenamento vazio. Ambos agora consideram as duas coleções e impedem restauração sobre esses registros.
- [x] Adicionados testes de regressão para armazenamento contendo apenas resumo importado ou registro de importação legado.
- [x] Corrigido parser de backup que aceitava JSON com apenas identificador/versão como backup vazio; isso podia aplicar configuração padrão sobre dados do motorista. As três listas principais e o mapa de configuração do motorista agora são obrigatórios; listas históricas auxiliares continuam opcionais.
- [x] Adicionado teste de regressão para rejeitar JSON estruturalmente truncado.
- [ ] Testar importação interrompida em cada fronteira e retomada em aparelho/ambiente automatizado — não executado.
- [ ] Garantir consistência contra edição concorrente do mesmo dia durante a importação. A compatibilidade do dia é verificada antes do laço de corridas; uma edição posterior durante esse laço pode deixar corridas restauradas ao lado de um lançamento já alterado. Exige operação atômica por dia e mudança de contrato; não foi improvisada.
- [ ] Backup global ainda não é um snapshot atômico de todas as preferências: coleções/configuração do repositório são capturadas na fila local, enquanto meta/tema/gráfico são lidos separadamente via Preferencias.
- [ ] Preferencias trata falhas de gravação como best-effort; durante importação, isso pode fazer o resultado informar configuração aplicada mesmo se uma preferência local falhar. Não alterado para evitar mudar o contrato global de preferências sem revisar os chamadores.
- [ ] Validar backup/restore com conjuntos pequenos, grandes, parciais e conflitantes; nenhum teste/build executado.

**Evidências:** commits `dabe447` (proteção da migração), `481d4a0` (testes de proteção), `99b970e` (parser estrito) e `a038447` (teste de backup truncado). Revisão estática; testes adicionados, mas não executados.


#### Etapa 4/4 — revisão final do diff e fechamento

- [x] Comparado `audit/leitor-ofertas-v72` com `main`: 38 arquivos alterados na comparação final consultada; branch estava 273 commits à frente e zero atrás antes dos dois commits finais de correção/reversão. A confirmação final do head foi `8298e37278a7d86e47a3def6dbf3112307370e4b`.
- [x] Revisados os grupos de arquivos alterados: workflow, README, manifesto/permissões e regras de backup Android, canais nativos, serviço de acessibilidade/OCR, repositórios local/Firebase, autenticação, parser/backup e testes.
- [x] Confirmado que o CI executa `flutter pub get`, `flutter analyze --no-fatal-infos --fatal-warnings` e `flutter test`. Não compila APK nem valida o build Android.
- [x] Último resultado completo observado antes da reversão: Analyze passou; Test falhou com 637 testes aprovados e 14 falhas reportadas. Falhas funcionais distintas: limite de placeholders com identidade; snapshot fechado v70; três verificações de remoção retroativa v30 (corrigidas por reversão subsequente, aguardando CI); associação OCR 99 no fechamento por espera v66; gravações simultâneas v72 no fake de teste; associação do card ao início da corrida v40. Além disso, testes de preview/v32 falham por caminho inexistente para Roboto no runner.
- [x] Registrado bloqueio de release: `android/app/build.gradle.kts` assina o tipo release com a configuração debug (senha/alias padrão); não há keystore de produção configurado. Isso não é adequado para distribuir atualizações aos usuários.
- [x] Registrada limitação de segurança verificável: não existem `firestore.rules`, `firebase.json` nem `.firebaserc` no repositório; não foi possível confirmar as regras realmente implantadas no console. O isolamento por UID no código cliente não substitui regras de segurança do Firestore.
- [x] Revisadas as regras Android de backup: dump bruto e imagem temporária de feedback são excluídos de backup em nuvem e transferência Android. A imagem de OCR é armazenada localmente por até 30 minutos e enviada apenas mediante ação explícita no fluxo de feedback.
- [x] Revisada a configuração do serviço de acessibilidade: eventos filtrados para pacotes de apps de transporte; leitura de conteúdo e captura de tela dependem de ativação pelo usuário; serviço não executa ações de aceite/recusa.
- [x] Mantido o escopo: nenhum merge, release, APK publicado ou alteração em `main`.
- [ ] CI verde — pendente. Último run observado para o commit de documentação `84bf9a8`: Analyze success, Test failure. Run da reversão `09d4035` estava queued; commit posterior `8298e37` ainda precisava disparar/receber execução no momento da revisão.
- [ ] Build Android debug/release, testes nativos e validação em aparelho — não executados.
- [ ] Outbox Firebase durável, resolução de conflitos multi-dispositivo e recuperação de evento nativo malformado — pendentes por exigirem desenho/validação específicos, não foram implementados parcialmente.

**Resultado da etapa 4/4:** revisão final do diff e documentação concluídas. A auditoria está encerrada como **revisão estática concluída com bloqueios de validação**, não como certificação de release. A branch não deve ser mesclada nem publicada até CI verde, build assinado corretamente, regras Firestore verificadas e cenários críticos validados em aparelho.

#### Integração (27/12/2026)

Auditoria integrada na v73/1.67.0+73 por ordem do Marcus, com correções de CI e da revisão do diff registradas em `AUDITORIA_LEITOR_V72.md` (seção "Integração na v73"). Itens de validação restantes: CI remoto verde após push, prova de rua no aparelho, outbox durável, conflito multi-dispositivo e regras Firestore versionadas/verificadas.

---

## Apêndice C — Resumo sanitizado de logs

Log bruto do depurador NAO vai para o repositorio: ele pode conter texto de tela.
Este resumo traz os contadores e sintomas ja analisados.

### Feedback 26/12/2026 (v66, 1.60.0)
- 6.775 eventos recebidos (261 Uber, 6.514 99); 133 dumps gravados.
- 6 cards identificados (4 lista 99, 2 exclusivos); 0 valores da arvore;
  2 OCR disparados, 2 com valor.
- Card de lista 99: estrutura percebida, arvore sem texto (Flutter sem semantica).
- Uber Radar 12:52: janela tipo=sistema camada=3, CardView sem textos internos.
- "mesma-aparicao-ja-capturada" repetido: foto pulada (corrigido na v72).
- 15:46 OCR: R$ 12,90 + "R$ 3,34 por deslocamento incl." = 2 candidatos,
  valor a confirmar e km zerados (corrigido na v72).
- Aceites 99 15:14/15:21/15:37/15:58 sem oferta previa, sem valor.
- 519 eventos sem fase; 2.422 eventos fracos.
- "aceite novo fechou a anterior (99): fim 15:20, valor pendente".

### Estado
v71 publicada (observador CLS/ENT/CAS/FCH). v72 construida e SEGURADA:
voz com milhar, fila com ack, concorrencia, deslocamento, mesma-aparicao.
Leitor nao provado: criterio 30 corridas/3 dias, 95%, zero duplicada/nome.

---

## Apêndice D — Notas detalhadas de versões antigas (README histórico)

Notas de versão e operação acumuladas no README até a v41. Preservadas como histórico; trechos superados não valem como estado atual — em especial: versão de referência antiga, Google no Orçamento (removido na v34, §4), importador retroativo (removido na v31), retenção/cotas antigas do depurador (valem as da §2.10), passos de console já cumpridos e publicação manual antiga (vale a §9.2).

### v40 (1.34.0) — registro nasce do primeiro card

Regra do Marcus (24/12): valor e todas as informações vêm sempre no
primeiro card (oferta/aceite); pós-corrida só pra ver o tempo. Substitui
a regra antiga de nunca capturar o valor da oferta. O card entra na fila
como pendente (valor/km/tempo/destino bairro-cidade-UF, sem nome nem
endereço completo) e só vira corrida com o aceite/fase seguinte —
inclusive overlay fraco da 99, que só existe com corrida ativa. Oferta
recusada/expirada (retorno à espera, card novo, card velho) é descartada
e nunca entra em bruto/km/nuvem. Card pendente sobrevive entre aberturas
do app, guardado só no aparelho. Pós-corrida confirma tempo/fim; valor
final diferente do card vence e a divergência vai pro log mascarado.
Contador de saúde novo na Conta: "Valor capturado do card". Corrida que
fecha encadeada com a próxima ou com duração real muito diferente da
estimada (10 min → 60, ou bem menor) sem ver o valor final fica
"reajuste a confirmar": valor do card provisório, fora do bruto
confirmado, sinalizado na home/histórico e editável; tela final
("Detalhes da corrida"/"Você ganhou") confirma e desmarca, sem nunca
capturar "Dinheiro recebido"/"Pago pelo passageiro". Card Radar
("Selecionar") e lista 99 ("Escolher") são vitrine: só confirmam após
atribuição. Fases 99 "Embarcando passageiro"/"Chegue antes de".
Depurador temporário continua até o leitor provar na rua.

### v39 (1.33.0) — leitor lê todas as janelas

Rua 24/12: turno inteiro na 99 sem anotar nenhuma corrida e uma Uber presa
"em andamento" desde 12h50. O dump do depurador provou: a janela ativa era o
overlay de navegação/gravação da própria 99 (mesmo pacote) e o serviço lia
só ela — a janela principal (aceite/fim/valor) nunca era enumerada. Agora
todas as janelas do pacote são lidas e avaliadas separadas, throttle é por
janela, executor guarda a tarefa mais recente, XML ganha
flagIncludeNotImportantViews e notificationTimeout de 100 ms. Contadores de
saúde na Conta (janelas principal/overlay, fases, último sinal forte).
Rascunho sem sinal há 60 min expira como valor pendente editável; aceite novo
após 20 min de silêncio nasce corrida nova. Home avisa corrida pendente fora
do bruto. Rotação do depurador preserva sinal forte. Depurador temporário
continua até o leitor provar na rua.

## Controle — app Flutter (controle-app transplantado)

App nativo do controle-app (antes PWA no GitHub), com a lógica do web
transplantada para o Flutter. Package: `br.com.marcusaben.controle`.
Versão do código nesta branch: **1.66.0 (versionCode 72)** — saída do
build manual `controle-release-v72.apk` (o APK não é versionado no Git).
A v18 amplia bastante a voz, tudo local/grátis (sem IA na nuvem):
consultas de histórico por período (hoje, ontem, anteontem, dia da
semana, ciclo 6+1 atual/anterior, mês atual/anterior) e métrica
(bruto, líquido, km, R$/km só apps, gastos/combustível/alimentação,
corridas, média por dia, comparativo, projeção simples, pagamento),
lançamento de despesa/combustível/alimentação, meta, desfazer e
corrigir o último — sempre com confirmação antes de alterar dados;
consulta nunca altera. Frases não entendidas ficam registradas só
no aparelho (lista em Dirigindo, com botão Limpar) pra ensinar o
vocabulário nas próximas versões.
A v14 traz três frentes: **primeira abertura guiada** (custo do
carro/semana, km/semana, consumo, combustível, meta diária e tema
em menos de 1 minuto, tudo pulável; quem já tem dados/config nunca
vê), **backup exportar/importar** em JSON versionado pelo seletor
de arquivos do Android (importação mescla sem apagar: dia/corrida
existente fica como está) e **leitura automática de corrida
aceita** via serviço de acessibilidade — somente registro, nunca
aceita/recusa/clica. O serviço processa temporariamente o conteúdo
acessível da tela para extrair os campos da corrida; nome e endereço
completo não entram no registro operacional. Quando o card não expõe
valor, faz captura temporária e OCR local (imagem retida por até 30 min).
O depurador local, ligado por padrão em instalações novas, pode guardar
texto bruto da tela — inclusive dados pessoais exibidos — em arquivo
local, com rotação ao registrar/consultar (janela de 144h, limite 18 MB);
pode ser desligado/apagado em Conta e só é compartilhado manualmente. Dump e
imagem OCR são excluídos do backup automático e da transferência Android.
Os logs resumidos de falha permanecem mascarados. O registro operacional
contém valor, km, tempo, paradas e bairro/cidade/UF. Corrida com parada é um registro só (rascunho
ao aceitar, valor final ao encerrar, sem duplicar); o valor entra
no bruto do dia pela diferença e o km acompanha a soma automática
enquanto não houver km manual maior/fechamento. Ativação e lista
de registros (corrigir/excluir) e log de diagnóstico mascarado
ficam em Conta > Leitura automática de corrida.
A v13 **remove a seção "Conta do site antigo"** (importação dos
lançamentos do web: a conta antiga estava vazia) e faz o passe
visual na paleta da marca do controle-app web (fundo `#0f1115`,
verde-água `#18d6b0` do ícone/logo em `icons/icon-512.svg` do
repo web, copiado para `assets/logo.svg`): ícone do launcher
(legacy + adaptive + redondo) e splash gerados dessa arte, logo
no cabeçalho ("CONTROLE FINANCEIRO / Controle Diário", como no
site), **modo claro e escuro** com seletor Sistema/Claro/Escuro
na tela Conta (persistido no aparelho; no claro o primário é o
mesmo verde-água escurecido para contraste), gráficos refinados
com **seletor de tipo Barras/Pizza (rosca)/Linha** no próprio
card (preferência global persistida, vale para lucro por período
e composição de custos) e remoção de redundâncias (métricas e
textos repetidos; "limpar todos os dados" só na tela Conta).
Também entram: **resumo de hoje + meta do dia** configurável
(padrão R$ 600, barra de progresso, falta, %, R$/km) no topo de
Lançamentos, **comparativo semana atual × anterior** (ganho, km,
custo/km com variação %), **ponto de equilíbrio da semana**
(bruto × custo do carro + combustível lançado), **melhor dia da
semana** por R$/km líquido médio e **lembrete diário de
encerramento** (notificação local via AlarmManager nativo,
horário e liga/desliga na tela Conta, permissão pedida ao ligar;
alarme inexato, pode atrasar minutos). Exportação continua só o
texto para WhatsApp.
A v12 trouxe o `google-services.json` novo para o login com
Google; a v11, o login com Google (Credential Manager nativo +
Firebase Auth, vinculando o usuário atual). A v10 trouxe
login com e-mail/senha, Google Places/Routes no Orçamento, limpar
dados e confirmação falada desligável; a v9, a aba Dirigindo.

### O que funciona

- **Lançamentos** (igual ao web): data selecionável (data com lançamento
  abre em edição, botão vira "Atualizar dia"), bruto, km, combustível,
  alimentação, outros, outros apps/bônus; métricas líquido do dia (com gasto) e R$/km líquido (com bruto/km); histórico com editar/excluir (confirmação),
  total líquido acumulado e exportação em texto para WhatsApp (copiar).
  Salva local no aparelho.
- **Corridas acumulativas (fluxo de voz)**: campo "Acabei de fazer mais
  R$" adiciona cada corrida ao bruto do dia, contando as corridas.
  É o mesmo fluxo que o comando de voz do Gemini vai acionar.
- **Fechamento do dia**: campo "KM final do dia" + botão "Fechar dia"
  registra a quilometragem final e fecha o dia.
- **Relatórios / Dashboard** (transplantado do web): períodos Diário,
  Semanal (semana começa segunda), Mensal e Anual; filtros de mês/ano;
  KPIs (faturamento bruto, lucro líquido com comparação ao período
  anterior, eficiência por KM, custo operacional, quilometragem,
  margem); gráfico de barras do lucro por período; composição dos
  custos (combustível/alimentação/outros); tabela resumo por período.
- **Orçamento** (transplantado do web): endereço de início/destino com
  sugestões (Photon/OpenStreetMap, viés Campinas), busca automática de
  KM e tempo pela rota (OSRM), pedágios e adicional manuais,
  configurações do motorista (carro/semana, km/semana, consumo,
  preço do combustível, R$/minuto) com métricas de custo/km,
  detalhamento, preço final + R$/km e texto direto pro cliente
  (copiar), sem custos/margem.
  Fórmula: `preço = km*(custoCarroKm + preçoCombustível/consumo)
  + minutos*valorMinuto + pedágios + adicional`.
  - **Google (v10)**: igual ao web — chama a Edge Function
    `google-maps` do Supabase (Places: empresa pelo nome; Routes: KM,
    tempo com trânsito, pedágio ida+volta já somado no campo e
    editável; adicional continua para outra coisa). A chave do Google
    fica só no servidor. Para valer, precisa: (a) conta Supabase
    conectada na tela Conta (mesmo e-mail/senha do site — a função
    exige usuário logado) e (b) a configuração do Google Cloud/Supabase
    do lado do Marcus (ver "Google no Orçamento" abaixo). Sem isso,
    cai automaticamente para o gratuito (Photon/OSRM, pedágio manual),
    com cooldown para não tentar a cada tecla.
- **Números pt-BR**: campos aceitam vírgula ou ponto ("3,70", "3.70",
  "1.500", "1.500,00") e exibem formatado (R$ 1.234,56).
  Bug corrigido na v6: o parse antigo removia o ponto decimal
  ("935.00" virava 93500) e o orçamento Campinas→Hortolândia
  30 km/60 min dava R$ 4.981,00; o certo é **R$ 59,80** (R$ 1,99/km),
  coberto por teste.
- **Dirigindo (voz, v9)**: botão grande de microfone; falar "mais 43 e
  18", "lança 52,15 no Uber", "quanto eu fiz hoje?" ou "fechar o dia,
  km final 377"; o app repete em voz (TTS pt-BR) e só lança depois do
  "confirma" falado ou do botão grande Confirmar. Reconhecimento e TTS
  nativos do Android via platform channel próprio
  (`VozChannel.java`, equivalente a speech_to_text/flutter_tts, sem
  dependências novas). Permissão de microfone pedida só ao tocar no
  botão; se negar ou a voz falhar, cai para digitação manual.
- **Conta (v10, ícone no topo)**: criar conta com e-mail/senha
  vinculando o usuário anônimo atual (mesmo uid, dados preservados),
  entrar em conta existente (histórico local migra para ela; local
  vazio restaura da nuvem), sair (volta para anônimo, nada é apagado
  do aparelho) e recuperação de senha. Login é **opcional**: sem
  conta o app funciona local/anônimo e nunca trava na abertura.
  Erros em português, inclusive quando o método ainda não foi
  ativado no console.
- **Limpar todos os dados (v10)**: botão em Lançamentos e na tela
  Conta, com confirmação; apaga lançamentos/corridas/fechamentos do
  aparelho e da nuvem sincronizada (configurações do motorista
  ficam). Serve para apagar dados de teste antigos.
- **Confirmação falada desligável (v10)**: ajuste na aba Dirigindo;
  desligada, a pergunta aparece na tela e o "confirma" falado (ou o
  botão Confirmar) continua valendo. Preferência guardada no aparelho.
- Tema escuro, português, navegação por abas
  (Lançamentos / Relatórios / Orçamento / Dirigindo) + tela Conta.
- **Login com Google (v11)**: botão na tela Conta via Credential
  Manager do Android (`GoogleLoginChannel.java`, AARs que já vêm
  com o Firebase Auth — sem plugin novo). Vincula a credencial
  Google ao usuário atual (anônimo ou e-mail/senha, mesmo uid,
  dados preservados); se a conta Google já pertencer a outra conta
  do app, nada é apagado e a tela pergunta antes de entrar nela.
  Na v12 o `google-services.json` novo já traz o cliente OAuth
  web (`default_web_client_id` nos recursos do APK): provedor
  Google ativado no console e SHA-1 registrado pelo Marcus em
  2026-12-21. Se o recurso faltar, o botão explica o passo que
  falta em vez de falhar calado.

Camada de dados em `lib/services/repository.dart`
(interface `ControleRepository`): armazenamento local via canal nativo
Android (SharedPreferences) como fonte primária, espelhado no Firebase
Firestore (ver abaixo).

### Instalar o APK

Arquivo gerado localmente pelo `manual_build_release_v72.sh`:
`controle-release-v72.apk` (não incluído no repositório).

1. Gere o APK no ambiente de build configurado.
2. Transfira o APK para o celular Android e toque nele para instalar
   por cima da versão anterior.
   Se o Android pedir permissão para "instalar apps de fontes
   desconhecidas", permita para o app que abriu o arquivo e volte.
3. Abra o app "Controle".

É um APK release assinado com chave de debug (teste). Para Play Store,
build assinado com chave própria.

### Firebase — conectado (v7)

**Estado:** conectado ao projeto **`controle-app-base`**
(package
`br.com.marcusaben.controle`). O `google-services.json` é requisito
local do build manual e não está versionado neste repositório; deve ser
fornecido no ambiente de build. Plugins: `firebase_core` 5.1.0,
`cloud_firestore` 7.1.0, `firebase_auth` 7.0.1 (BoM Android 35.1.0).

Como funciona (`lib/services/firebase_repository.dart`):

- **Inicialização condicional com timeout**: se o Firebase, o login ou
  a rede falharem, o app abre e funciona 100% local, como antes.
- **Login anônimo automático**: cada instalação tem um `uid`. Na
  tela Conta (v10) esse usuário pode ser vinculado a e-mail/senha
  (`linkWithCredential`, mesmo uid) ou trocado por uma conta
  existente (espelhamento passa para o novo uid e o histórico local
  migra). Se o anônimo ainda não estiver ativado no console, o app
  abre local com espelhamento desligado até um login ligar.
- **Local é a fonte primária** neste aparelho (cache/fallback offline);
  cada escrita vai primeiro para o local e depois é espelhada no
  Firestore (erro de rede não bloqueia nem derruba o app). Leitura é
  sempre local.
- **Migração inicial**: se já há histórico local, ele é espelhado na
  nuvem na primeira abertura. **Restauração**: se o local estiver
  vazio (aparelho novo/reinstalação, mesmo uid), os dados da nuvem
  são baixados. Sem resolução de conflito multiaparelho nesta fase.

Estrutura no Firestore (por usuário):

```
usuarios/{uid}/
  lancamentos/{yyyy-MM-dd}   {data, bruto, km, combustivel, alimentacao, outros, bonus}
  corridas/{autoId}          {data, hora, valor}
  fechamentos/{yyyy-MM-dd}   {data, kmFinal, brutoAcumulado, qtdCorridas}
  config/motorista           {custoCarroSemana, kmSemana, consumoKmL, precoCombustivel, valorMinuto}
```

#### O que o Marcus ainda precisa fazer no console do Firebase

Sem estes passos o app abre e funciona local, mas **não sincroniza**
(o espelhamento falha em silêncio):

1. **Criar o Firestore**: console → Criação → Firestore Database →
   Criar banco de dados → **modo de produção** → região
   `southamerica-east1` (São Paulo).
2. **Ativar os métodos de login**: console → Criação →
   Authentication → Começar → aba "Método de login" → ativar
   **Anônimo**, **E-mail/senha** e **Google** (v11; no Google,
   escolher o e-mail de suporte do projeto).
2b. **Login com Google (v11)**: console → Configurações do projeto
   → Seus apps → app Android `br.com.marcusaben.controle` →
   **Adicionar impressão digital** com o SHA-1 da chave que assina
   o APK de teste:
   `1A:0E:1D:22:74:DA:F8:0A:EF:D3:EA:D6:85:70:A7:7C:3A:91:DB:73`
   Depois baixar o **`google-services.json` novo** (ele passa a
   trazer o cliente OAuth web) e enviar para substituir o atual em
   `android/app/` — aí gera-se a próxima versão já com ele. Sem
   isso o botão "Entrar com Google" só mostra o aviso do passo que
   falta. (Se um dia assinar com chave própria de release, registrar
   o SHA-1 dela também.)
3. **Regras de segurança**: Firestore Database → aba Regras → apagar o
   conteúdo e colar o texto abaixo → Publicar. Cada usuário só lê e
   escreve os próprios dados:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /usuarios/{uid}/{document=**} {
      allow read, write: if request.auth != null && request.auth.uid == uid;
    }
  }
}
```

### Google no Orçamento — o que falta do lado do Marcus

O código do app está pronto (v10): autocomplete/place/route chamando
a Edge Function `google-maps` do Supabase do controle-app web, com
fallback gratuito automático. Para o Google responder de verdade,
falta a configuração que só o Marcus pode fazer (detalhe completo em
`GOOGLE_API_SETUP.md` no repositório web):

1. **Google Cloud, projeto `maps`** (já criado): vincular/ativar
   **billing** no projeto.
2. Ativar as APIs **Places API (New)** e **Routes API**.
3. Criar uma **chave de API restrita** a essas duas APIs.
4. No **Supabase**: registrar a chave como segredo
   `GOOGLE_MAPS_API_KEY` das Edge Functions (nunca colar a chave no
   chat nem no código) e **publicar/deploy** a função `google-maps`
   que já está no repositório web.
5. Aplicar as **quotas diárias** no Google Cloud (são elas que
   limitam custo; alerta de orçamento só avisa): Routes **100/dia**,
   Places Autocomplete **300/dia**, Place Details **100/dia**.
6. No app: a sessão Supabase que a função exige era conectada na
   antiga seção "Conta do site antigo", removida na v13 a pedido
   do Marcus. Sem uma sessão já guardada no aparelho, o Orçamento
   fica no modo gratuito (fallback) até existir outro caminho de
   conexão — o código de sessão (`supabase_sessao.dart`) foi
   mantido porque a rota do Google ainda lê o token dele.

Enquanto qualquer passo faltar, o Orçamento usa o modo gratuito sem
travar (empresa pelo nome não aparece; pedágio manual). Depois de
configurar, testar digitando "Henkel" no destino.

### Voz e Gemini — o IF de caminho (v9)

Regra do Marcus: *"Se Android menor que 15 então use o botão interno,
senão Gemini."* O recurso que permite ao Gemini controlar o app
(AppFunctions) só existe a partir do **Android 16**, então o limiar
efetivo implementado é esse, detectado em runtime
(`Build.VERSION.SDK_INT`, constante `sdkMinimoGemini = 36` em
`lib/services/comandos.dart`, função `escolherCaminhoVoz`):

- **Android < 16** (inclusive o Android 15 / SDK 35 do Redmi 12):
  botão interno de voz na aba Dirigindo.
- **Android 16+ (SDK 36+) com AppFunctions disponível** (serviço
  AppFunctions do app registrado no sistema, checado no canal nativo):
  caminho do Gemini; a tela mostra "Gemini no controle" e o botão vira
  reserva. Sem nova versão do app para a troca de caminho — basta o
  aparelho atualizar (e o registro abaixo estar no build).

A lógica já está numa camada única, `ServicoComandos`
(`lancarCorrida`, `fecharDia`, `resumoHoje`), usada pela voz interna
hoje e pelo Gemini amanhã; as funções expostas estão descritas em
`funcoesGemini` no mesmo arquivo (`lancar_corrida`, `fechar_dia`,
`resumo_hoje`). O parser de comandos falados pt-BR fica em
`lib/services/voz_parser.dart`, coberto por testes
(`test/voz_parser_test.dart`, incluindo o IF).

**O que falta para o Gemini controlar de verdade** (não entrou na v9
para não arriscar o build manual num aparelho Android 15, onde nem dá
para testar): adicionar a biblioteca `androidx.appfunctions` + o
compilador dela (KSP) ao build, anotar/registrar as três funções
apontando para `ServicoComandos`, declarar o serviço AppFunctions no
manifesto e gerar o XML de metadados das funções. Feito isso, num
aparelho Android 16+ o IF acima passa a escolher o Gemini
automaticamente; até lá, mesmo num Android 16 o app cai com segurança
no botão interno (a checagem de disponibilidade devolve falso).

### Android Auto — estado atual

Declarado: meta-data `com.google.android.gms.car.application` +
`res/xml/automotive_app_desc.xml`, serviço `ControleCarService`
(androidx.car.app, categoria POI) e `res/xml/shortcuts.xml`
("Lançar bruto", "Resumo do dia").

Falta: publicar na Play Store e passar na revisão de app para carro
(app financeiro não tem categoria própria; POI é a tentativa);
resumo real na tela do carro.

### Build neste ambiente

Flutter + JDK 17 + Android SDK 35 em `~/workspace/tools`.
O Gradle oficial não fecha neste ambiente (comunicação
cliente↔daemon e TCP do Java bloqueados), então o APK é montado
manualmente com auditoria completa:

1. `flutter build bundle --release` (assets)
2. frontend_server AOT → `app.dill`; `gen_snapshot` arm64 →
   `libapp.so` (strip)
3. `manual_build_release_v10.sh` (base v9): aapt2 (recursos + R.java de todas as
   bibliotecas via `--extra-packages`), kotlinc (fontes Kotlin dos
   plugins FlutterFire) + javac, d8 multidex, `resources.arsc`/`.so`
   sem compressão (Stored), zipalign -P 16, apksigner v1+v2+v3 com
   `build/manual-release/debug.keystore`.
   - AARs do Firebase/Play Services em `~/workspace/tools/aars-firebase`
     (resolvidos via POMs a partir do BoM 35.1.0; duplicados com o
     conjunto da v6 substituídos/excluídos no script).
   - `prepare_firebase.py`: merge dos `AndroidManifest.xml` dos AARs
     (FirebaseInitProvider, ComponentDiscoveryService, permissões
     INTERNET/ACCESS_NETWORK_STATE etc.) e geração dos recursos do
     `google-services.json` (google_app_id, google_api_key etc.),
     equivalente ao plugin Gradle do Google Services.
   - `BuildConfig` dos plugins FlutterFire gerado no script.

Validação da v10: `flutter analyze` sem issues; `flutter test` 25/25
(orçamento Campinas→Hortolândia = R$ 59,80; parser de voz pt-BR; IF
de caminho; parse das respostas do Google e da sessão Supabase;
mensagens de erro da conta). Auditoria do APK e ressalvas: ver o
relatório de entrega da v10 (validação estrutural; login, Google e
voz só se confirmam no Redmi 12 do Marcus e dependem dos passos de
console acima).

### v16 — ciclo 6+1 e textos pelo Firebase

- **Ponto de equilíbrio (ciclo 6+1):** 6 dias de trabalho e o 7º é o
  pagamento/vencimento semanal do carro, definido pelo usuário no card
  (Relatórios > Ponto de equilíbrio > Dia do pagamento semanal).
  Padrão: vencimento na **segunda**, ciclo de trabalho de **terça a
  domingo**. A apuração soma bruto e combustível só dos 6 dias de
  trabalho; o dia do pagamento não entra. A escolha fica na
  configuração do motorista (sincroniza no Firestore e entra no backup).
- **Textos/rótulos pelo Firebase:** o app lê o documento
  `configuracao/textos` do Firestore ao abrir (campos texto
  `chave: novo rótulo`, ex.: `lancamentos.ganhos: Entradas`) e mistura
  sobre os padrões embutidos, com cache local. Sem documento, vale o
  padrão — nada quebra.
  Para ativar, no console do Firebase (projeto controle-app-base):
  1. Firestore > Regras: adicionar, dentro do `match /databases/...`:
     `match /configuracao/{doc} { allow read: if request.auth != null; allow write: if false; }`
     e publicar. (Sem isso, as regras por usuário negam a leitura e o
     app segue com os textos padrão.)
  2. Firestore > Dados: criar a coleção `configuracao`, documento
     `textos`, com os campos que quiser mudar. Chaves disponíveis em
     `lib/services/textos.dart` (`TextosApp.padroes`).
  3. Reabrir o app: o texto novo aparece sem instalar APK novo.

### v17 — copiloto financeiro

- **Cartão Copiloto na tela inicial** (Lançamentos, abaixo do resumo
  de hoje): estatística local sobre o histórico do motorista, sem IA
  generativa, sem rede e sem custo de uso. Três avisos com número e
  amostra:
  1. **Ritmo do pagamento:** projeta o fechamento do ciclo 6+1 pelo
     ritmo médio dos dias já trabalhados neste ciclo (mesma janela e
     mesmo alvo do ponto de equilíbrio: bruto contra carro +
     combustível; particular/bônus entra no bruto). Diz a sobra
     projetada ou quanto falta e o bruto necessário por dia restante.
  2. **R$/km dos apps:** ciclo atual contra o ciclo anterior (só
     Uber/99 no numerador; particular fora do R$/km).
  3. **Melhor e pior dia da semana** por líquido médio, só com dias
     que têm lançamento e amostra mínima de 2 por dia da semana.
  Sem dado suficiente, o aviso mostra "Ainda juntando seus dias pra
  opinar" em vez de inventar número.
- **Voz:** na aba Dirigindo, "como tô?" (e variações: "como estou?",
  "qual meu ritmo?", "vai fechar a fatura?", "qual meu melhor dia?")
  lê o resumo do copiloto em voz. É consulta explícita: responde
  falado mesmo com a confirmação falada desligada.
- Rótulos do cartão seguem os textos configuráveis do Firebase
  (`copiloto.*` em `lib/services/textos.dart`), com padrões embutidos.

### v19 — leitor de corrida com feedback visual + relógio da corrida

- **Notificação persistente** "Leitor de corridas ativo" enquanto o
  serviço de acessibilidade estiver ligado (última corrida anotada,
  contagem/total e horas em corrida do dia), postada pelo próprio
  serviço de acessibilidade — sem foreground service. Leitor
  desligado = nenhuma notificação. Toque abre o app na área do
  leitor (Conta). No Android 14+ ela pode ser dispensada pelo
  usuário; volta no próximo evento ou ao abrir o app.
- **Aviso "Corrida anotada"** dispensável, na rua e com outro app na
  frente, ao detectar tela de corrida aceita/em andamento/encerrada
  (valor, km, R$/km; mesmo id atualiza sem duplicar; oferta nunca
  avisa). Ao abrir o app, confirmação visível na tela. Sem permissão
  de notificação, o registro continua e o aviso fica dentro do app.
- **Indicador na tela inicial** (Lançamentos): leitor ligado/
  desligado + última corrida anotada.
- **Parser ampliado** para telas reais: "Ganhos da viagem", valor sem
  "R$" em linha rotulada, distância em metros, botão só
  "Iniciar"/"Finalizar", coleta mais profunda da árvore da tela.
  Log de diagnóstico agora traz o veredito por evento
  (aceita/andamento/encerrada/oferta/sem-fase) e o do parser.
- **Relógio da corrida:** início (aceite detectado), fim
  (encerramento detectado) e última atualização, por corrida
  automática; duração na lista do leitor e total de horas em corrida
  do dia e do ciclo 6+1. Sem fim detectado, a corrida fica fora da
  soma e é contada à parte — duração nunca é inventada. Campos
  opcionais (`inicioMs`/`fimMs`/`atualizadaMs`): registros antigos,
  backup e sincronização seguem compatíveis.

#### v21 (1.15.0) — fases reais da Uber, corrida sem valor, nome mascarado

Log real de 23/12 8h26: duas corridas Uber vieram [sem-fase] porque
a tela durante a corrida não mostra valor (só categoria/km/min e
sinais de fase) e o parser exigia R$ > 0; "Destino de <nome>"
vazava o nome do passageiro no log.

- Fases reais: deslocamento ("Solicitações pausadas"), "Aguardando
  usuário" (chegou), em corrida ("Destino de [nome]" mascarado,
  "Entrega ⸱ Comfort/UberX"), "Como foi a viagem?" (encerrada);
  equivalentes da 99 mantidos. Categoria gravada na corrida.
- Corrida real sem valor é anotada (aviso "valor ao encerrar");
  valor capturado na tela de ganhos pós-corrida ("Última viagem",
  "Atualizando ganhos…") fecha o registro. Sem captura, fica
  "pendente-valor" ("valor não capturado"), fora do bruto e do km
  do dia até corrigir na lista — nunca R$ 0,00 válido. Total do
  dia na tela de ganhos não vira valor da corrida.
- Nome do passageiro mascarado na coleta nativa, no parser e em
  qualquer exibição ("Destino de [nome]"): nunca gravado.
- Migração ao abrir: registro lixo automático antigo (valor zero,
  sem km/duração/categoria — ex. "Rocha Eterna, Meu Jesus" 07:18)
  é removido, desfazendo bruto/km se entrou; manual e pendente
  válido ficam.
- Corrida nova logo após encerrar a anterior registra normalmente.

#### v22 (1.16.0) — depurador de tela temporário (dump em log local)

Pedido do Marcus em 23/12: ele não vai mais printar telas; o app
registra sozinho. Palavras dele: "Não mascare nada, exiba tudo, é
como se fosse um depurador, um dump. Deixa registrar, mas quando
resolver o problema, a gente impede o registro. Não registrar em
banco, registrar em log."

- Dump completo da árvore de acessibilidade da tela Uber/99
  (hierarquia indentada, classe, posição/tamanho, clicável/
  desabilitado, id do recurso, texto e contentDescription) SEM
  máscara, gravado somente no arquivo de log local
  `depurador_tela.log` no aparelho — nunca em banco, nunca
  sincronizado (Firestore), nunca em backup. Só pacotes Uber
  Driver/99 Motorista; trava de janela da v20 mantida (cortina de
  notificações fora); read-only, sem clique/print de tela.
- Captura em tela nova (assinatura de textos com dígitos
  normalizados: km/min contando não gera dump novo; mudança de
  fase, tela sem-fase nova e tela de ganhos geram), com o veredito
  de fase no cabeçalho de cada bloco.
- Temporário por desenho: interruptor "Depurador de tela
  (temporário)" na Conta > Leitura automática, ligado nesta fase
  de ajuste do parser; desligar impede novos registros e oferece
  apagar o log existente. Botão "Apagar log agora", contagem de
  telas no log, rotação automática (48h, máx. 100 dumps, máx.
  2 MB). Será desligado quando o leitor estiver resolvido.
- Compartilhar é ação manual do motorista e manda o dump como
  está (inclusive nome/endereço que estiverem na tela) — dito
  explicitamente na tela Conta.
- O registro permanente de corridas não muda: sem nome de
  passageiro, sem endereço completo, só bairro/cidade/UF; oferta
  nunca registra nem captura valor. O log de diagnóstico resumido
  antigo continua mascarado; só o dump temporário exibe tudo, e
  só em log local.

#### v23 (1.17.0) — interruptor de monitoramento + sinal de vida

Pedido do Marcus em 23/12: botão liga/desliga do monitoramento,
para não ficar monitorando o tempo inteiro.

- Interruptor principal "Monitoramento de corridas" em Conta >
  Leitura automática de corrida, padrão ligado. Desligado = zero
  leitura de tela: o serviço de acessibilidade ignora todos os
  eventos antes de qualquer coleta (sem linhas, sem dump do
  depurador, sem anotação, sem aviso). A permissão de
  acessibilidade do Android continua concedida — o portão é
  interno e imediato, sem reiniciar app/serviço; religar volta a
  capturar no próximo evento.
- Notificação persistente reflete o estado: ligado = "Leitor de
  corridas ativo"; desligado = "Monitoramento desligado — toque
  para religar" (toque abre a Conta). Indicador na tela inicial
  (Lançamentos) também distingue monitoramento desligado de
  acessibilidade desligada.
- Estado inicial robusto: ao abrir o app, as preferências nativas
  (monitoramento + depurador, padrão ligado) são sincronizadas/
  materializadas — nada depende de desligar/religar na mão (a v22
  abriu com log vazio só porque o depurador nasceu nela e nenhuma
  tela Uber/99 tinha passado desde a instalação).
- Sinal de vida na Conta: último evento Uber/99 recebido (hora +
  app) ou "nenhum evento ainda nesta versão", para distinguir
  "ativo mas sem tela nova" de "serviço morto".
- Todo o resto mantido: depurador temporário sem máscara só em
  log local (48h/100/2MB), registro permanente sem nome/endereço
  completo, oferta nunca registra, fases da v21, valor ao
  encerrar/pendente, Uber+99 simultâneos, migração do lixo, voz
  local, backup sem dump.

#### v24 (1.18.0) — contadores do depurador + atualização automática

Rua 23/12 11h37: depurador ativo, corrida 99 feita, log continuou
"Nenhuma tela registrada ainda" e religar não resolveu (a
acessibilidade estava ativa — confirmado pelo Marcus). Todos os
descartes eram silenciosos; a v24 acaba com o silêncio:

- Contadores visíveis em Conta > Leitura automática: eventos
  recebidos (total, Uber, 99, outros apps), último evento,
  dumps gravados, motivo do último descarte (pacote fora da
  lista, janela de outro app, árvore vazia, depurador/
  monitoramento desligado, tela repetida, erro ao gravar com a
  classe da exceção). Sem dado pessoal nos contadores.
- XML do serviço sem `packageNames`: com o filtro, um pacote
  real diferente do esperado sumia sem rastro. Agora evento de
  outro app só conta o nome do pacote — conteúdo de outro app
  nunca é lido. Flags `flagReportViewIds` (id no dump) e
  `flagRetrieveInteractiveWindows` (achar a janela Uber/99 atrás
  da navegação externa).
- Janela ativa de outro app (Maps/Waze/cortina na frente): o
  depurador tenta as outras janelas e a subárvore do evento,
  sempre exigindo o pacote certo — cortina/Spotify continuam
  fora do registro permanente (trava da v20 mantida).
- Estado verdadeiro na UI: acessibilidade habilitada nas
  configurações × serviço conectado de fato. Se caiu na
  atualização, a Conta diz claramente e aponta o caminho
  (Configurações > Acessibilidade > Apps instalados > Controle
  Diário — registro de corrida, desligar e ligar de novo).
- Erro de gravação/leitura do log aparece na tela, não some em
  catch silencioso.
- Print 11h48: serviço ligado com aviso do sistema "Este
  serviço está com problemas" — crashando. Correção estrutural:
  `Throwable` capturado em todos os pontos de entrada (Error
  não caía no catch Exception), coleta iterativa com teto de
  profundidade (recursão em árvore de mapa = StackOverflow),
  dump/fila em executor fora da thread principal (arquivo de
  até 2 MB a cada evento = ANR), `onServiceConnected`
  defensivo, ícone de notificação do sistema. Após instalar a
  v24, desligar/ligar o serviço uma vez limpa o estado "com
  problemas" do Android.

Atualização automática sem custo (pedido do Marcus, para não
instalar APK na mão a cada versão):

- Ao abrir (e no botão "Verificar atualização" na Conta), o app
  lê o documento Firestore `configuracao/atualizacao`, mesmo
  padrão dos textos remotos da v16. Sem documento/sem rede =
  silêncio, nada quebra.
- Havendo `versionCode` maior: aviso com "Baixar e instalar".
  Download para o cache interno, SHA-256 conferido antes de
  instalar (divergente = não instala e avisa), instalação pelo
  instalador do Android via FileProvider. Permissão
  `REQUEST_INSTALL_PACKAGES` só é pedida nesse momento, com
  explicação e caminho nas configurações se negada. Nunca baixa
  em segundo plano nem instala sem o toque dele.

##### Como publicar cada versão (a partir da v25)

1. Gerar o APK da versão (build manual auditado) e calcular o
   SHA-256: `sha256sum controle-release-vNN.apk`.
2. Hospedar o APK numa URL pública HTTPS. Opções sem custo:
   bucket público do Supabase já usado no Orçamento (Storage >
   bucket público `atualizacoes` > upload do APK > copiar URL
   pública) ou release do GitHub, se o repositório for público
   (Releases > nova tag > anexar o APK > URL do asset).
3. No Firestore (console, projeto `controle-app-base`), garantir
   a regra de leitura de `configuracao` (a mesma dos textos
   remotos; se ainda não existir, adicionar e publicar):
   `match /configuracao/{doc} { allow read: if request.auth != null; allow write: if false; }`
4. Criar/atualizar a coleção `configuracao`, documento
   `atualizacao`, com os campos:
   - `versionCode` (número): ex. `25`
   - `versionName` (texto): ex. `"1.19.0"`
   - `url` (texto): URL pública HTTPS do APK
   - `sha256` (texto): hash calculado no passo 1, em minúsculas
5. Pronto: na próxima abertura, quem estiver em versão menor vê
   o aviso. Para retirar uma atualização, apagar o documento ou
   baixar o `versionCode` — o app volta ao silêncio.

#### v25 — pacote real da 99 + heartbeat + bateria

- Causa raiz do dump vazio na 99: o pacote real do 99 Motorista
  e Entregador é `com.app99.driver`, não `com.taxis99.driver`
  (lista errada desde a v14). Adicionado ao serviço nativo e ao
  parser Dart; `com.taxis99.driver`/`com.didiglobal.driver`
  mantidos por compatibilidade regional.
- "Conectado de verdade" por heartbeat persistido: o serviço
  grava sinal a cada 60s e a cada evento de corrida; a Conta
  considera conectado só com heartbeat/evento de até 3 min e
  mostra "sem sinal desde HH:MM" com orientação de religar o
  serviço. Aviso explícito: não forçar parada do app (derruba
  o serviço e o Android não religa sozinho).
- Contadores mostram último evento Uber e 99 com hora; botão
  "Zerar contadores de diagnóstico".
- Bateria: interruptor "Monitoramento de corridas" visível na
  Conta com texto de economia; desligado = portão na primeira
  linha do `onAccessibilityEvent` (retorno imediato, sem
  coleta/dump/contador/escrita por evento; heartbeat de 60s
  continua). Notificação persistente ganhou ação
  "Desligar/Ligar monitoramento" sem abrir o app
  (`MonitoramentoReceiver`, exported=false).
- Atualização automática NÃO publicada ainda: falta hospedar o
  APK em URL pública HTTPS e criar o documento
  `configuracao/atualizacao` (passos acima). A v25 vai na mão.

#### v26 — serviço não desliga sozinho (carga + HyperOS)

- Rua 23/12 16h43: o serviço registrava quando vivo (196 dumps,
  Uber 1.495 eventos, 99 76) e depois ficava "sem sinal desde
  16:32", sem voltar. A v24 sem `packageNames` gerou 17.976
  eventos (17.699 de outros apps) — carga/bateria e convite
  para o MIUI/HyperOS matar o processo.
- `packageNames` restaurado no XML com os pacotes corretos
  (`com.ubercab.driver`, `com.app99.driver`,
  `com.taxis99.driver`, `com.didiglobal.driver`): o Android nem
  entrega eventos de outros apps; contador "outros" para.
- Throttle sério: mesma janela/pacote em 1s não recoletada
  (mudança de janela sempre passa), teto de 3 coletas/s,
  executor sem fila infinita (ocupado descarta e registra
  motivo), `notificationTimeout` 1000ms. Escrita em disco fora
  da thread principal; heartbeat 60s; nenhuma escrita por
  evento (contadores com flush de 2s, descarte com throttle).
- Queda registrada: `onUnbind`/`onDestroy` gravam motivo+hora;
  a Conta mostra "Última queda do serviço". Kill sem aviso do
  sistema aparece como heartbeat velho ("sem sinal desde").
- Sobrevivência HyperOS: sem sinal ou bateria restrita, a Conta
  mostra orientação curta (bateria sem restrições, início
  automático, travar nos recentes) com botões "Liberar bateria
  do Controle" (`ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`,
  permissão declarada) e "Abrir configurações do app".
- Atualização automática NÃO publicada ainda (hospedagem já
  existe no Supabase; publicar é passo separado). A v26 vai na
  mão.

#### v27 — parser aprende os sinais reais da noite de 23/12

- Log real 19:58–20:35: serviço vivo, mas tudo
  [sem-fase]/[ignorada] — inclusive "Corrida aceita" da 99 às
  20:05:28 seguida de km/h contínuo. Nenhum registro criado.
- 99: "Corrida aceita"/"Viagem aceita" é fase aceita forte
  (cria registro com início, aviso "valor ao encerrar" mesmo
  sem km/valor na tela). km/h e avisos de gravação
  ("A gravação inicia perto do embarque", "O passageiro pode
  gravar por segurança") são sinal fraco de andamento: só
  atualizam registro aberto na sessão, nunca criam sozinhos;
  km/h é velocidade e nunca vira km da corrida. Tela de
  espera/online ("opções de corridas", "Definir meu destino")
  nunca anota.
- Uber: promoção/demanda nunca é valor de corrida ("Conclua 8
  viagens e ganhe R$ 40 a mais" fora da extração de valor;
  "Pico de ganhos"/"Preço dinâmico" são tela ignorada).
  "ÚLTIMA VIAGEM" com valor fecha o pendente de valor mais
  recente do app (janela de 4h), sem duplicar e sem usar o
  total do dia.
- Nativo e Dart espelhados; oferta continua nunca registrando
  nem capturando valor; registro sem nome/endereço completo.
- Compartilhar log do depurador corrigido: o dump inteiro
  (até 2 MB) ia como texto no intent, estourava o limite de
  transação do Android (~1 MB) e a exceção era engolida —
  nada acontecia. Agora vai como anexo zip via FileProvider
  (`cache/compartilhados/`, `FLAG_GRANT_READ_URI_PERMISSION`,
  MIME application/zip), erro aparece na tela, e há botão
  "Salvar log em Downloads" (MediaStore) mostrando o caminho
  exato para anexar manualmente.

#### v28 — dump real 20:09–21:07: fim pelo retorno à espera + máscara

- Dump de 100 telas (83 da 99, 17 da Uber, tudo
  [sem-fase]/[ignorada] na v26): navegação da 99 (navicard +
  "Ir" + km/h), menu/espera da 99, tendências/promoção da
  Uber. Nenhuma tela de encerramento capturada — a corrida
  ficava aberta sem fim/duração.
- Retorno à espera (menu real da 99: "Preferências de
  solicitações" + "Definir meu destino" + "Status da
  solicitação") é sinal fraco de encerramento: fecha o fim
  de rascunho aberto do mesmo app com 2+ min de vida, valor
  segue pendente; sozinho não cria nada e não fecha corrida
  do outro app. Nativo enfileira como fase "espera", sem
  aviso visual.
- Máscara do log resumido reforçada: endereço da 99 com
  abreviação ("R.", "Rod."), rótulo de saída/embarque/destino
  e padrão "rua, bairro, cidade" sem prefixo viram
  "[endereco oculto]"; coleta nativa descarta igual e só
  mantém local validado "Bairro, Cidade - UF".
- Mantido: oferta nunca registra/captura valor, registro sem
  nome/endereço completo, monitoramento, depurador
  temporário, compartilhar zip/Downloads, atualização
  automática (mecanismo; publicar é passo separado).

#### v29 — importador retroativo Uber/99

- Conta > "Importar histórico Uber/99": PDF semanal da Uber
  (um ou vários) vira corrida individual importada (data/hora
  de início, categoria, valor; sem km/fim, fora do R$/km) e o
  dia é reconstruído (bruto Uber + bônus Prioridade/Valor
  extra/Missão/Outro), marcado `origemImportada: 'Uber'`.
  Transferências ignoradas; reembolso de suporte fora dos
  ganhos. Soma das transações conferida contra "Seus ganhos"
  (diferença > R$ 1 rejeita). Prévia obrigatória: dia com
  lançamento manual/automático é pulado por padrão, substituir
  só com opção explícita (preserva km/despesas). Dedupe por
  hash da transação + registro do período; semana vazia entra
  como período conferido.
- Demonstrativo mensal da 99 vira `ResumoMensalImportado`
  (histórico mensal em Relatórios, fora de meta/ciclo/
  break-even/R$/km; km declarado só informativo). Componentes
  = bruto e bruto − taxas = líquido validados; nome/CPF do
  cabeçalho descartados, nunca gravados. Dedupe origem+anoMes;
  valores diferentes pedem confirmação na prévia.
- Extrator de texto PDF em Dart puro (`lib/services/
  pdf_texto.dart`): objetos, FlateDecode, ToUnicode
  (bfchar/bfrange), sem biblioteca nova nem nuvem. Seletor de
  PDF(s) nativo no canal de arquivos (SAF, até 20 MB/arquivo).
- Resumos/registros importados entram no backup e espelham no
  Firestore do próprio usuário (`resumosImportados`,
  `registrosImportacao`). R$/km do período/ciclo só soma ganho
  de dia com km lançado (importado sem km não contamina).
- Mantido: leitor de corrida aceita, monitoramento
  liga/desliga, depurador temporário local, atualização
  automática (mecanismo; publicar é passo separado), voz
  local.

#### v30 — retroativo fora do app + métricas honestas

- Decisão do Marcus (24/12, após importar na v29 e ver os
  relatórios distorcidos): "Apaga o retroativo do app". Na
  primeira abertura da v30, tudo que veio da importação sai —
  corridas importadas, dias reconstruídos, resumos mensais
  (99) e registros de importação — com aviso do que foi
  removido. Manual/voz/leitor e configurações intactos; dia
  substituído mantém km/despesas e só perde a parte importada
  (bônus sobrescrito na importação é reportado como não
  restaurável). Remoção espelhada no Firestore com tombstone
  (`config/remocaoRetroativo`): restauração, sync e backup
  antigo não ressuscitam. (Importador removido na v31.)
- Métricas operacionais (lucro, margem, custo/km, R$/km,
  comparativo, média por dia da semana, consultas de voz) só
  sobre dias completos (km lançado). Dia importado/sem km
  aparece separado como faturamento histórico, rotulado
  "sem km/despesas — fora das métricas"; histórico mostra
  "km não registrado", nunca R$ 0,00/km.
- Copiloto: projeção de fechamento só com 3+ dias trabalhados
  no ciclo; abaixo disso, "base fraca" com falta atual e
  necessário por dia, sem projetar sobra. R$/km do ciclo em
  dois números rotulados (só apps / com particular). Ponto de
  equilíbrio rotulado: bruto do ciclo contra carro +
  combustível, não saldo em conta.
- Monitoramento: escolha gravada com commit (não apply) e
  registro de quem/quando (app/notificação); ação da
  notificação carrega estado desejado explícito, notificação
  velha não inverte o estado. UI diferencia "desligado por
  você" de "serviço sem sinal". Desligar em casa, fora de
  serviço, é uso normal — o estado persiste entre
  atualizações/reinícios.

#### v31 — opção de importação de histórico removida

- Pedido do Marcus (24/12): "Na próxima, remove a opção de
  importação do relatório". Saiu a seção Conta > "Importar
  histórico Uber/99" inteira, o card "Histórico mensal
  importado (99)" de Relatórios, o importador
  (`lib/services/importador.dart`), o extrator PDF
  (`lib/services/pdf_texto.dart`) e o seletor de PDFs nativo.
  Backup exportar/importar continua.
- Proteção anti-ressurreição mantida e reforçada: tombstone
  `config/remocaoRetroativo`, marca local e limpeza da nuvem
  continuam; dado importado (dia reconstruído, corrida
  importada, resumo/registro) é sempre pulado em backup,
  restauração e migração — mesmo sem marca local, em aparelho
  novo. Não há mais caminho no app para gravar resumo/registro
  importado nem desfazer a remoção.
- Mantido: leitor read-only, monitoramento liga/desliga com
  estado persistido, depurador temporário local, atualização
  automática, voz local, métricas honestas e copiloto da v30.

#### v32 — polimento visual

- Pedido do Marcus (24/12): app "muito cru", sem animação,
  logo de entrada pequena. Acabamento sem mudar
  comportamento nem dados, sem biblioteca nova
  (`lib/widgets/polimento.dart`).
- Splash de entrada: logo oficial grande desenhando o
  gráfico (círculo + linha + seta em vetor, mesma geometria
  do SVG), nome com hierarquia, brilho discreto na cor da
  marca e saída em fade para a home em ~950ms; diálogos de
  abertura esperam a splash sair. Splash nativo do Android
  com a logo no dobro do tamanho (192dp). Claro/escuro.
- Cards entram escalonados (fade + subida leve) em
  Lançamentos, Relatórios e Conta; troca de aba com fade
  curto sem perder estado do formulário; transição de
  página fade + subida no lugar do zoom padrão.
- Números principais com contagem curta (líquido de hoje,
  KPIs de Relatórios, preço final e R$/km do Orçamento);
  barras de meta, ponto de equilíbrio, melhor dia e custos
  animam até o valor; rosca varre e linha se revela.
- Relatórios carregando mostra esqueleto no formato dos
  cards, sem piscar estado vazio nem texto sobreposto.
- Dirigindo: anel pulsante no microfone só enquanto ouve e
  status trocando em fade. Onboarding com logo maior.
- Tudo respeita o "reduzir animações" do sistema; nenhuma
  animação infinita em tela parada. Mantido: leitor
  read-only, monitoramento, depurador temporário,
  atualização automática, voz local, métricas honestas.

#### v33 — animações mais lentas

- Pedido do Marcus (24/12): entrada rápida demais e "deixa
  as animações mais lentas, todas — estão rápidas e quase
  não dá pra notar". Conjunto desacelerado ~1,8x, sem virar
  espera para usar: toque continua respondendo na hora.
- Splash ~2,2s com fases que respiram (logo desenhando,
  texto entrando, pausa com tudo visível) e toque na tela
  pula direto para a home; diálogos de abertura esperam a
  splash sair ou o toque. Fade de saída 450ms.
- Durações novas: entrada de cards 650ms + 90ms por índice;
  troca de aba 600ms; contagem de números 1100ms; barras e
  gráficos (rosca/linha) 1200ms; barras do melhor dia e
  status do Dirigindo 450ms; transição de página 550/450ms
  (RotaSuave); esqueleto de carregamento pulsa em 1400ms;
  anel do microfone em 1800ms.
- "Reduzir animações" do sistema continua direto/imediato.
  Nada de comportamento/dado muda.

#### v34 — Orçamento 100% gratuito (sem Google)

- Decisão do Marcus (24/12): "Vamos de gratuito mesmo." Sai o
  caminho Google Places/Routes via Edge Function e a sessão
  Supabase que só existia para isso; nenhuma tela pede
  configuração/chave/cartão.
- Barra única do Orçamento resolve endereço e empresa/local pelo
  nome no Photon (komoot/OpenStreetMap, sem chave): resultado de
  empresa mostra nome como título e endereço completo no
  subtítulo, com ícone de prédio; rua continua rua. Viés e
  ordenação para a região de Campinas.
- Rota pelo OSRM público (km/tempo sem trânsito; pedágio manual).
  Endereço digitado sem selecionar é geocodificado no Nominatim
  só no cálculo (máx. 1 req/s; autocomplete nele é proibido pela
  política, por isso as sugestões são só do Photon).
- Debounce de 600ms, cache em memória de buscas/rotas recentes e
  espaçamento entre chamadas respeitam o uso justo dos serviços
  públicos (sem garantia de disponibilidade). Sem rede: aviso
  claro e KM/tempo manuais continuam valendo.

#### v35 — coreografia de entrada em quatro tempos

- Aprovado pelo Marcus (24/12): entrada desenhada direto em
  código Flutter, sem vídeo/GIF, identidade v13 (fundo
  #0F1115, verde #18D6B0, logo círculo+gráfico+seta).
  Quatro tempos em 2,05s + 400ms de fade para a home:
  1. surgimento (0–350ms): tela preta, ponto verde com
     brilho sutil;
  2. construção (300–1150ms): círculo se desenha, depois a
     linha do gráfico;
  3. crescimento (1100–1880ms): ponto de luz percorre o
     gráfico, a seta se forma e dispara clarão na ponta;
  4. assinatura (1520–2050ms): "CONTROLE FINANCEIRO" e
     depois "Controle Diário", pausa curta e fade.
- Splash nativo só com o fundo preto, para emendar no ponto
  verde sem piscar a logo pronta. Fundo da marca nos dois
  temas; a home respeita claro/escuro depois.
- Completa só na abertura fria; toque pula direto para a
  home; diálogos de abertura esperam a splash sair ou o
  toque; "reduzir animações" mostra o estado final e sai
  de imediato.
- Número crítico da home ("quanto fiz, quanto falta") sem
  contagem animada, sem fade de card e sem fade de aba:
  legível na hora entre corridas, sem rolagem. Contagem e
  animações apreciáveis (~1,8x da v33) ficam nas telas
  secundárias (Relatórios, Orçamento, Dirigindo, Conta).
- Nada de comportamento/dado muda: leitor read-only,
  monitoramento, depurador temporário, auto-update, voz,
  métricas e Orçamento gratuito da v34 intactos.

#### v36 — logo maior na entrada

- Ajuste fino pedido pelo Marcus (24/12) após aprovar a
  coreografia da v35 ("QUE ENTRADA LINDA!!!", "já está
  perfeito"): logo da splash de 200dp para 280dp (1,4x),
  com teto responsivo pela largura/altura da tela para não
  estourar em aparelho menor nem espremer a assinatura.
  Ponto de surgimento e brilho ambiente acompanham a escala.
- Nada mais muda: quatro tempos em 2,05s + 400ms de fade,
  toque para pular, abertura fria, redução de animações,
  número crítico direto na home, animações ~1,8x nas telas
  secundárias, leitor, monitoramento, depurador, auto-update,
  voz, métricas e Orçamento gratuito intactos.
- Ícone próprio nas notificações (pedido do Marcus, print da
  cortina): silhueta branca/alpha da logo em
  `drawable-{mdpi..xxxhdpi}/ic_notificacao.png` (24dp) como
  small icon + logo colorida sobre o fundo da marca como
  large icon + cor #18D6B0, na persistente de monitoramento,
  na "Corrida anotada" (inclusive a ação ligar/desligar) e no
  lembrete de encerramento. Nada de ícone genérico do sistema
  nem mipmap adaptativo como small icon.
- Tema claro/escuro/automático: automático é por horário
  (claro 06h–18h, escuro à noite, troca sozinho com o app
  aberto; "sistema" antigo migra para automático) e manual
  sempre manda. A notificação "Corrida anotada" vai em cor
  oposta ao tema vigente (app claro → notificação escura;
  app escuro → clara) via corpo customizado RemoteViews +
  cor de destaque; cortina/cabeçalho continuam do sistema.
- Paletas curadas selecionáveis na Conta (clara/escura +
  automático por horário em todas, escolha persistida):
  Padrão (verde da marca), Azul noite, Âmbar, Grafite,
  Daltonismo (azul×laranja Okabe–Ito, gráfico seguro e
  símbolo ▲▼/+/− junto do sinal de lucro/prejuízo, nunca só
  a cor) e Alto contraste (baixa visão/sol forte). Splash
  continua no fundo da marca. A "Corrida anotada" acompanha
  a paleta vigente em cor oposta ao brilho atual.
- Área "Adaptações" na Conta (nome do Marcus, diferencial):
  interruptores individuais desligados por padrão, texto
  simples e prévia onde dá, persistidos e com efeito real —
  fonte maior ajustável (slider), sem clarão na abertura,
  informação no centro da home, botões grandes/espaçados,
  ação "Falar corrida" no polegar, fonte limpa/espaçada,
  desfazer ao excluir lançamento e dois canais (texto e voz
  sempre, com botão de ouvir o resumo).

#### v37 — pedágios da rota no Orçamento
- Bug do print de 24/12 (Hortolândia → Santa Casa de Cosmópolis,
  39,7 km): rota com pedágio de verdade e campo Pedágios zerado,
  subprecificando em silêncio. Agora a geometria da rota (OSRM)
  é cruzada com as praças: base curada local da região de
  Campinas e corredores (SP-332, Dom Pedro, Anhanguera,
  Bandeirantes, Santos Dumont, SP-101, SP-340, SP-147 e vizinhos),
  preços de carro de passeio da tabela ARTESP/concessionárias
  vigente desde jul/2026, com origem/data visíveis na tela.
  Paulínia B (só sentido norte) + Paulínia A = R$ 30,10 só a ida
  no trajeto do print; na volta, só a A (R$ 12,60).
- Conferência no OpenStreetMap via Overpass (uma consulta por
  cálculo, cache por rota, User-Agent identificado): praça fora
  da base não passa em silêncio — com tarifa na tag charge entra
  rotulada como OSM; sem preço, alerta claro e o preço final é
  rotulado sem o pedágio não conferido. Sem rede, a base local
  vale e a tela avisa que a conferência ficou incompleta.
  Nenhuma praça detectada aparece discreto, sem fingir certeza.
- Valor digitado manualmente nunca é sobrescrito: a detecção
  mostra a soma e mantém o valor do motorista. Campo continua
  editável sempre (pedágio reajusta; tabela velha silenciosa é
  pior que alerta). Soma é só da ida, dito na tela e no
  detalhamento com o nome de cada praça.
- Nada de Google: Photon/OSRM/Overpass gratuitos, como na v34.
  Ressalva: Overpass público é uso justo; produto multiusuário
  pede instância própria ou extração periódica cacheada.

#### v38 — rota mais rápida/alternativas e pedágio só da rota escolhida
- Correção do print de 24/12 (Hortolândia → Cumbica): a v37 somou
  R$ 50,60 misturando praças que a rota não atravessa — Campo Limpo
  (sentido interior, par direcional de Caieiras) e P2/P3 do Rodoanel
  no entroncamento com a Bandeirantes — e listou os pórticos free
  flow da Marginal/Dutra como "sem preço" um a um.
- Travessia de verdade: ponto sobre a geometria (OSM ≤45 m; base
  local ≤100 m), sentido compatível com o da viagem (tag direction
  do OSM; rumo cobrado nas direcionais da base) e rumo medido em
  janela de ±150 m, pra alça curta não inverter o sentido. Cabine
  de pista oposta ou rodovia paralela não entra nem como alerta.
- Pórticos free flow atravessados consolidam num item só: com
  tarifa simples em todos, soma; cobrança por trecho sem preço
  simples (Dutra expressa) vira um alerta único, com o card
  "PREÇO SEM O PEDÁGIO NÃO CONFERIDO" mantido.
- Alternativas do OSRM (alternatives=3), da mais rápida pra mais
  lenta, sem duplicadas: lista selecionável com km, tempo e
  pedágio próprio de cada rota, sem misturar; padrão é a mais
  rápida (tempo sem trânsito, dito na tela). Sem alternativa útil,
  mostra só a mais rápida.
- Caso do print reproduzido com OSRM/Overpass reais: 125,3 km,
  ~91 min, Itupeva R$ 14,30 + Caieiras R$ 14,50 = R$ 28,80 de ida,
  mais o alerta consolidado do free flow da Dutra.

#### v41 — atualização automática de verdade (pronta, segurada)
- Pedido do Marcus após instalar a v40: "Será que dá para
  implementar atualização automática?" Dá quase tudo fora da
  Play Store: com a chave "Atualização automática" ligada
  (padrão, na Conta), o app verifica o ponteiro Firestore ao
  abrir/voltar (throttle de 30 min) e em segundo plano a cada
  ~6h via JobScheduler (só com rede e bateria não baixa,
  persistido e reagendado no boot/atualização), baixa o APK
  sozinho, confere SHA-256 e pacote/versão do arquivo (hash
  divergente apaga e nunca vira pronta) e notifica
  "Atualização pronta — toque pra instalar" com ícone próprio.
- Nunca interrompe corrida: com sinal forte aceita/andamento
  recente e monitoramento ligado, o download termina mas a
  notificação espera (reavaliação a cada 15 min, ao voltar ao
  app e ao processar a fila) até fechar/ficar ocioso.
  Instalação nunca começa sozinha.
- Limite honesto, dito na tela: fora da Play Store/device
  owner o Android não deixa instalar em silêncio. Um toque na
  notificação (ou no botão da Conta) abre o instalador do
  sistema, que pede a confirmação dele. Sem forçar parada em
  nenhum ponto; na primeira abertura da versão nova, se o
  Android desligou/derrubou a acessibilidade, o app guia
  religar (Configurações > Acessibilidade > Apps instalados).
- Chave desligada = nada é verificado nem baixado sozinho; o
  botão manual "Verificar atualização" continua existindo.
- ORDEM do Marcus em 24/12 15h31: construir e testar local,
  mas nada sobe/publica até ele dar o retorno do teste da v40
  e liberar. v41 fica pronta-e-segurada, sem publicação.
