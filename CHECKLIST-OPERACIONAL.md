# Checklist operacional do controle-app — leitura obrigatória

Criado em 2026-12-28 a pedido de Marcus ("revise o dia de ontem... guarde num lugar certeiro que não autorize ignorar"). Consolida as instruções de 2026-12-27 (e regras vigentes de 25–26/12 ainda fora dos arquivos) que não estavam nas regras oficiais nem no padrão de engenharia. O bloco "REGRAS ABSOLUTAS" do `~/AGENTS.md` manda ler este arquivo junto com os dois arquivos de regras antes de qualquer implementação, correção, merge ou publicação. Não substitui nenhum deles; em conflito, vale o mais restritivo e Marcus decide. Item resolvido sai da lista de bloqueadores com registro, nunca em silêncio.

## 1. Leitor: prova e limites

- [ ] **Primeiro leitor:** venda/preço fora da mesa até a prova de rua; blindar o motor antes de qualquer expansão comercial (26–27/12). Argumento de preço guardado: a R$ 1/dia, do 13º dia rodado o mensal de R$ 12,90 do GigU fica mais barato — o argumento é não pagar dia parado.
- [ ] **Critério de prova:** ≥30 corridas em ≥3 dias reais, ≥95% completas (início/fim/valor), zero duplicadas, zero nomes de passageiro gravados, serviço vivo após reinício/atualização. Prova recomeçou na v74; feedback ao fim de cada dia de teste; dados de feedback limpos antes de começar a contar.
- [ ] Radar ("Selecionar") e lista da 99 ("Escolher") nunca registram sozinhos; registro nasce no card e confirma só no aceite/fase seguinte.
- [ ] OCR/foto só onde a árvore vem vazia/sem valor; imagem em memória, descartada depois. Única exceção: feedback de um toque leva a última imagem local (≤30 min) direto, sem prévia; nada vai para nuvem/banco sem o toque dele.
- [ ] Timer prevê janelas de embarque e encerramento; uma notificação por corrida; nunca depender de tela ligada. Fechamento por cronômetro sem tela final é esperado em corrida encadeada.
- [ ] Valor anunciado geralmente é o recebido; sobe só com excesso de tempo/km e nem sempre. Final maior sem excesso provado fica "reajuste a confirmar", fora do bruto confirmado, editável, nunca inventado.
- [ ] Corrida agendada é compromisso visível; ganho confirma só no embarque.
- [ ] Caminhos arriscados (banco interno, root, proxy, API não oficial) só com confirmação expressa de Marcus.
- [ ] Estudo do GigU só por comportamento/estrutura públicos (clean-room); Marcus decide o que entra. Crítica ao GigU fora da documentação do Drive.
- [ ] Atualização nunca pode exigir forçar parada do app.
- [ ] Retroativo importado foi apagado a pedido dele e o importador removido: não reoferecer.

## 2. Observabilidade e feedback

- [ ] Taxonomia fechada de falha CLS/ENT/CAS/FCH, com versão da captura, pacote e marca de OCR; zero PII (sem nome, placa, endereço ou texto livre; só hash/assinatura curta, números e sigla).
- [ ] Capacidade de feedback triplicada sobre a média medida (log 12.000→36.000 caracteres; snapshots 300→900, 6→18 MiB, retenção 48h→144h; watchdog 30→90). Placar e resumo do watchdog nunca truncam; truncamento declarado com quantidades e período.
- [ ] Watchdog registra morreu/voltou (transições down/up/gap/motivo), não só avisa; episódio aberto sem inventar horário de retorno.
- [ ] Decisões de casamento já fechadas: penalidade de categoria conflitante mantida (excluir candidato de outra categoria quebrou cenário real); nota do passageiro fora da chave persistida de cards pendentes; card estrutural da Uber fora do contador de exclusiva.
- [ ] Nomes corretos: `ControleRepository` com `restaurarCorridaSeAusente`, `restaurarFechamentoSeAusente`, `salvarLancamentoSeAusente`. Não existem `OfertaRepository`, `obterHistorico` nem `test/v14_previews_test.dart` — não usar os nomes errados de diagnósticos antigos.

## 3. Governança de agentes e merges

- [ ] Piloto é o maestro/administrador de merges e reconciliação; agentes externos produzem em branches, não fundem.
- [ ] Branch nova de agente nasce da `main` atual.
- [ ] Observar sem alterar até Marcus liberar; "segura" é suspensão temporária até ele soltar, não cancelamento.
- [ ] Ordem de fusão com prova por etapa (backup verificado → branches na ordem combinada), parar e reportar se algo falhar.
- [ ] Dono único de cada conceito compartilhado declarado antes de frentes divergirem (ex.: `quandoCorrida` em `lib/models/lancamento.dart`); manual único (`MANUAL.md`, antigos como ponteiros), CI único.
- [ ] Monitoramento de branches somente leitura, resumo agrupado, nunca disparar cartão de aprovação; se a consulta falhar, avisar em vez de ficar quieto.
- [ ] Compartilhar código com Nick: não por ora ("Não. Deixa").

## 4. Publicação, backup, segredos

- [ ] Autorização permanente de publicar permanece; pronta/auditada sobe direto; segurar só quando Marcus pedir.
- [ ] Backup verificado da versão publicada anterior antes de publicar a próxima (fonte + APK + manifesto com hashes; procedimento em `hidden_files/backups/README.md`).
- [ ] Chave de assinatura: cópia só no backup local privado, permissão restrita; nunca Drive, repo ou compartilhamento. Rollback reconstrói a fonte anterior com `versionCode` maior (Android não instala downgrade).
- [ ] Antes de publicar/compartilhar código: remover chaves de API, tokens, senhas e dados pessoais; varredura de segredos limpa conferida.
- [ ] Cópia do projeto no Drive em formato reduzido (<10 MB, sem APK, fonte/testes/Android/assets/scripts/docs), substituindo a anterior; documentação viva revisada a cada versão, sem enviar a cada revisão.
- [ ] Flavors: `direta` (APK/auto-update) e `loja` (Play, sem `REQUEST_INSTALL_PACKAGES`); gating do auto-update externo por flavor; assinatura de produção sem fallback debug silencioso.
- [ ] `firestore.rules` versionado não é aplicado: não aplicar no console sem conferir o conteúdo vigente e sem autorização de Marcus; não declarar segurança validada sem console/emulador.

## 5. Produto e dados

- [ ] Multiusuário: cálculo com os números de cada motorista, nunca só os do Marcus.
- [ ] App leve e fluido; notificação muito visível agora, depois ligeiramente mais discreta, nunca bloqueando toque.
- [ ] Conta em seções fechadas por padrão; barra inferior é limite físico ("Odeio as opções atrás").
- [ ] Orçamento gratuito (Photon/OSM + OSRM, sem chave/cartão Google), pedágio ida e volta pela rota inversa, rua provada vence tabela genérica (Paulínia A bidirecional, B mão única).
- [ ] Mapeamento de bairros: agregação local das corridas já registradas, sem coleta nova, sem nome/endereço/coordenada; mínimo de 3 chamadas para liderar ranking de eficiência; somar todos os bairros dobra o ganho global (atribuição por bairro, não total financeiro) — declarar.
- [ ] CSV de corridas: enviar via WhatsApp ou cópia; `valor_confirmado` distinguível do provisório, `reajuste_a_confirmar`, `valor_lido_da_tela`; filtro só confirmadas; separador escolhível com decimal coerente; só bairro/cidade/UF; corrida sem bairro entra com campos vazios.
- [ ] Roteamento: assunto de controle-app no chat principal vai imediatamente ao canal dedicado, sem avisar cada envio; retorno fica lá, salvo Marcus pedir onde está. Piloto é o dev; autonomia dentro do autorizado, contando depois.

## 6. Bloqueadores e pendências abertas (estado de 27/12, revisar a cada versão)

- [ ] `firestore.rules` não aplicado no console; conteúdo vigente nunca conferido.
- [ ] Sem outbox Firebase durável (requisito: idempotente, UID capturado, payload/tombstone, persistência atômica com a mutação local, confirmação só após commit remoto, retry com backoff; decisão de não introduzir outbox parcial).
- [ ] Sem política de conflito multi-dispositivo.
- [ ] Evento nativo malformado pode travar drenagens.
- [ ] Importação de backup retomável, não transacional.
- [ ] Assinatura release ainda com a chave debug histórica; trocar exige plano antes da Play. Nome do pacote `br.com.marcusaben.controle` seria permanente na Play — decisão pendente.
- [ ] CI remoto da main fundida não executado na v74 (push negado; espelho local guarda a main final); flavor `loja` compilado só em debug; CSV via WhatsApp não executado em aparelho.
- [ ] Pendências de decisão dele vindas da análise v72: dados locais migrando entre contas sem etiqueta de dono; `fecharDia` incluindo Particular no bruto e contando canceladas/agendadas; Particular editada podendo duplicar; encerramento podendo reescrever corrida anterior; fila nativa de 300 com descarte silencioso em turno longo; data agendada sem ano podendo nascer vencida na virada; `allowBackup` não definido.
- [ ] Pauta de correções do feedback v73, na ordem dele: 9 aceites/2 registros sem motivo nomeado; lista 99 sem captura 5/9; placeholder vs. card pontuado (CAS=4); andamento forte 0; ENT janela outro app 23, teto de coletas 28, taxonomia ENT poluída por throttle intencional; nascimento forte, fechamento e instrumento fracos.

## 7. Primeira tela legível (Marcus, 28/12 13:01 — permanente)

- [ ] Toda tela nova ou alterada tem que ser legível por motorista que nunca calculou custo/km, na primeira abertura, sem manual e sem perguntar. Se o testador pergunta "o que eu faço aqui?", a tela falhou — não o testador. (Causa do travamento do Paulo, primeiro testador, no onboarding: tela presumia aluguel, jargão, balão longo, sem caminho óbvio, tema na primeira tela.)
- [ ] Linguagem de motorista, um passo óbvio de cada vez, exemplo sempre rotulado (nunca padrão silencioso com os números do Marcus), multiusuário desde a primeira tela: cada motorista digita o número que conhece (aluguel/semana, financiamento/mês, carro próprio) e o app converte por trás.
- [ ] Ao entregar tela nova/alterada, declarar como ela foi conferida contra este princípio. "Não quero ter que ficar dando ordem repetida" — vale sem ele precisar repetir.
- [ ] **Padrão Paulo (28/12):** Paulo, irmão do Marcus e primeiro testador, é o padrão de qualidade de tela — tela que passa nele sem pergunta passa em qualquer motorista. Critério de aceite: motorista que nunca calculou custo/km entende em <1 min, sem ajuda, o quê/quando/para quê, e diário vs. único. Separação visual "configurar uma vez" vs. "lançar todo dia" (diário mora na aba Lançamentos) e período no nome de cada campo (combustível não é gasto do dia, km por semana, carro por semana/mês conforme o select) — Paulo misturou períodos mesmo entendendo o conceito e leu o onboarding como fechamento de caixa diário.
