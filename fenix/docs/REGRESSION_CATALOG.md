# Catálogo de regressões obrigatórias — Fênix

Este catálogo transforma defeitos observados no Controle em contratos de teste. Um item só pode ser marcado coberto quando existir teste que falhe sem a proteção e passe com ela. Testes antigos são evidência de cenário, não prova automática de paridade na nova arquitetura.

## Integridade financeira

- [ ] Parse monetário pt-BR: `R$ 1.234` = 1234 reais; `R$ 1.234,56` = 1234,56. Nunca converter 1.234 em R$ 1,23.
- [ ] Separar bruto de apps, particular/bônus, despesas e líquido.
- [ ] Corrida em revisão, rascunho, agendada, cancelada ou descartada não entra no bruto confirmado.
- [ ] Cancelamento sem taxa não gera receita; no-show com taxa gera somente o valor da taxa e zero km de destino.
- [ ] Taxa de cancelamento não pode ser somada duas vezes em eventos repetidos.
- [ ] Valor implausível sem km/evidência vai para revisão, não é aceito silenciosamente.
- [ ] Valor final acima do anunciado sem excesso de tempo/km comprovado fica em revisão.
- [ ] Confirmação manual do mesmo valor deve liberar a corrida; OCR tardio conflitante não pode rebaixar confirmação comprovada.
- [ ] Corrida manual editada não duplica registro nem soma bruto novamente.
- [ ] Km manual do dia nunca é sobrescrito por soma automática de corridas.
- [ ] Particular não contamina R$/km de apps; km de corrida e hodômetro ficam rotulados separadamente.
- [ ] Fechamento diário não soma Particular como bruto de plataformas, nem corridas canceladas/agendadas.
- [ ] Dias sem km ficam no histórico, mas fora de margem/custo/km; não exibir margem artificialmente alta.
- [ ] Custos do carro e combustível derivam da configuração do motorista; aluguel semanal e financiamento mensal convertem sem alterar custo canônico.
- [ ] Limites, arredondamento, valores negativos, zero e entradas acima da faixa precisam de testes.

## Captura, aceite e ciclo

- [ ] Radar Uber ("Selecionar") e lista 99 ("Escolher") não confirmam aceite.
- [ ] Toast isolado, desaparecimento de card ou retorno à tela inicial não provam aceite.
- [ ] Aceite exige evidência positiva; nunca automatizar toque, clique, aceite ou recusa.
- [ ] Uber e 99 simultâneos permanecem isolados; nunca casar oferta de uma plataforma com aceite da outra.
- [ ] Uma oferta imutável é casada por inteiro; não misturar valor de um card com km/tempo de outro.
- [ ] Ofertas concorrentes/ambíguas não são resolvidas escolhendo arbitrariamente a mais recente.
- [ ] Retrato da oferta e ciclo da corrida têm identidades/filas/relógios separados.
- [ ] Corrida encadeada fecha a anterior e cria nova; nunca funde viagens.
- [ ] Eventos repetidos, atrasados, fora de ordem e entregues em lotes não duplicam nem reabrem corrida encerrada.
- [ ] OCR enriquece apenas campos ausentes; conflito não sobrescreve dado confiável.
- [ ] OCR só é acionado quando a árvore não expõe os dados necessários; processamento é local.
- [ ] Valor total do dia, promoções, tarifa do passageiro e telas de missão não viram valor da corrida.
- [ ] Reserva agendada é compromisso, não ganho; ganho só confirma quando a viagem é efetivamente iniciada/realizada.
- [ ] Cronômetro + janelas de observação funcionam com tela desligada; uma notificação por corrida.

## Privacidade e segurança

- [ ] Nenhum nome de passageiro, telefone, placa, endereço completo, nota ou selo pessoal persistido.
- [ ] Somente bairro/cidade/UF validados podem permanecer no registro.
- [ ] Texto bruto e imagens OCR são transitórios; imagem só pode ser enviada no feedback por ação explícita, com expiração.
- [ ] Logs sanitizados, taxonomia de falha fechada e sem PII.
- [ ] Dados locais sem dono não são movidos silenciosamente entre contas.
- [ ] Operações Firebase capturam UID, são ordenadas/idempotentes e usam outbox durável.
- [ ] Falha remota não é apresentada como sucesso; retry com backoff não duplica operações.
- [ ] Exclusão percorre dados locais, nuvem, outbox, caches e dados derivados; falhas parciais são explícitas e retomáveis.
- [ ] Backup é consistente, validado, versionado e restaurável sem sobrescrever dados criados durante a restauração.

## Produto, operação e UX

- [ ] Onboarding legível em menos de um minuto para motorista sem conhecimento de custo/km.
- [ ] Valores de exemplo são explicitamente rotulados e nunca assumidos como configuração real.
- [ ] Telas principais: Hoje, Corridas, Lançamentos, Orçamento, Relatórios, Conta, Dirigindo e Mapa de bairros.
- [ ] Tema claro/escuro, adaptações de legibilidade, daltonismo e alto contraste.
- [ ] Orçamento: rota gratuita, número do imóvel altera geocodificação/rota, pedágio ida e volta calculado na rota escolhida, limitações rotuladas.
- [ ] Voz local pt-BR não pode lançar valor financeiro ambíguo sem confirmação.
- [ ] Exportação CSV separa valor confirmado/provisório/reajuste e só exporta campos geográficos permitidos.
- [ ] Atualização direta e flavor loja têm permissões/gates distintos; release falha sem assinatura de produção.
- [ ] App sobrevive a reinício/atualização; fila não descarta silenciosamente eventos nem bloqueia a UI.

## Prova de rua obrigatória do leitor

- [ ] Pelo menos 30 corridas reais em pelo menos 3 dias.
- [ ] Pelo menos 95% completas com início, fim e valor.
- [ ] Zero duplicadas.
- [ ] Zero PII persistida.
- [ ] Serviço permanece vivo após reinício e atualização.
- [ ] Fixtures, testes simulados e CI não substituem prova em aparelho.

## Histórico de defeitos que não podem voltar

- [ ] R$ 1.234 interpretado como R$ 1,23.
- [ ] Aceite duplicado ou dividido indevidamente em eventos próximos.
- [ ] Taxa de cancelamento contada duas vezes.
- [ ] Valor alto sem distância válida entrando no bruto.
- [ ] Aceite sem prova de card gerando corrida fantasma.
- [ ] Corrida cancelada contaminando próxima oferta.
- [ ] Km manual sobrescrito por atualização automática.
- [ ] Corrida Particular duplicada ao editar.
- [ ] Valor de promoção/missão contaminando destino ou preço.
- [ ] Bairro temporal ("Hoje", "mais tarde") aceito como destino.
- [ ] Endereço completo/nome de passageiro vazando para armazenamento ou feedback.
