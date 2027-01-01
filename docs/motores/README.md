# Motores de leitura — índice e comparação

Este diretório organiza os motores de leitura de card do controle-app para
qualquer agente (GPT, Claude, Antigravity ou outro) identificar **qual motor
está em uso**, comparar feedback × motor e trabalhar no próximo sem recomeçar
do zero. O manual único do projeto continua sendo o [MANUAL.md](../../MANUAL.md);
aqui fica só o recorte dos motores e do histórico de feedback sanitizado.

## Motor em uso hoje

**V2** — publicado na **v93 (1.87.0, versionCode 93, 31/12/2026)**. O V3 está em auditoria nas branches `v3-antigravity` e `audit/motor-v3-complemento-20270101`; não altera o motor em uso.
Dois olhos separados (Uber e 99, vocabulário/categoria/estado próprios) +
cérebro único de dinheiro, identidade `captureId` desde o nascimento do card,
coleta obrigatória com card na tela, diagnóstico invisível. **Sem IA**
(descartada pelo Marcus em 31/12/2026). Prova de rua pendente: o feedback 16
(v93) relatou falha no mesmo dia; análise do pacote em andamento.

## Os três motores

| Motor | O que é | Versões | Documento |
|---|---|---|---|
| **V1** | Motor antigo, evolutivo, um pipeline só para Uber/99 com correções acumuladas | até v92 (1.86.0) | [MOTOR-V1.md](MOTOR-V1.md) |
| **V2** | Motor novo desenhado em 31/12/2026 a partir da prova visual dos feedbacks | v93 (1.87.0) em diante, até o V3 | [MOTOR-V2.md](MOTOR-V2.md) |
| **V3** | **Fusão do V1 com o V2** — implementação inicial em auditoria, ainda não aprovada para merge/publicação | branch `v3-antigravity` + complemento `audit/motor-v3-complemento-20270101` | [MOTOR-V3.md](MOTOR-V3.md) |

Auditoria independente do V3 e complemento: [AUDITORIA-V3-20270101.md](AUDITORIA-V3-20270101.md).

Histórico sanitizado de todos os feedbacks conhecidos:
[HISTORICO-FEEDBACK.md](HISTORICO-FEEDBACK.md).

## Como identificar o motor pelo feedback

Todo feedback da caixa central carrega `versao_app` e `versao_codigo`
(versionCode). A versão diz o motor:

| versionCode | Versão | Motor |
|---|---|---|
| ≤ 92 | até 1.86.0 | **V1** |
| 93 | 1.87.0 | **V2** |
| ≥ 94 | a definir | conferir aqui antes de presumir — atualizar esta tabela na publicação do V3 |

Regra: **nunca compare um feedback com o motor errado.** Feedback de v91/v92
é evidência sobre o V1; feedback de v93 é evidência sobre o V2. Defeito que
aparece nos dois é defeito de desenho comum ou de coleta; defeito que só
aparece num deles aponta para o que mudou entre os motores.

## Onde está o código de cada motor

- **V1**: tags `v91` e `v92` (e anteriores). Último estado do V1 = tag `v92`.
- **V2**: tag `v93` / main a partir de `606e3d0`.
- **V3**: nascerá em branch separada; quem funde é o Piloto (maestro), depois
  de CI verde no SHA exato. Agente externo produz em branch, não funde nem
  publica.

## Regras que valem para qualquer motor

1. **Prova visual antes do desenho**: sem print/pacote do feedback aberto, não
   se desenha nem se corrige leitor. Sem dado visual é chute, e chute vira bug.
2. **Desenho antes de código**, explicado e aprovado pelo Marcus.
3. **Sem IA** no motor (decisão 31/12/2026).
4. Leitor somente leitura: nunca toca nos apps, nunca aceita/recusa/clica.
   Valor nasce no card e confirma só no aceite; Radar/"Selecionar" e lista
   99/"Escolher" nunca registram sozinhos; agendada confirma ganho só no
   embarque.
5. Sem nome de passageiro nem endereço completo gravados; só bairro/cidade/UF.
6. **Só a rua prova**: ≥30 corridas, ≥3 dias, ≥95% completas, zero
   duplicadas, zero nomes. CI verde não é prova de rua nem de aparelho.
7. Este repositório é público: nada de nome, e-mail, endereço, imagem, pacote
   bruto ou segredo em documento, commit ou teste.

## Linha do tempo do motor (o porquê de cada mudança)

| Quando | Versão | Mudança | Por quê (evidência) |
|---|---|---|---|
| até 27/12/2026 | v19–v73 | V1 evolutivo: acessibilidade + OCR, casamento pontuado | Leitor nascendo; card 99 já detectava (relato Marcus) |
| 28/12/2026 | v78–v80 | Caixa central de feedback; onboarding legível | Sem canal de evidência não há diagnóstico (id 1) |
| 28/12/2026 | v82 | Portões pré-OCR por pacote, segunda foto | id 2: OCR Uber estrangulado por throttle/teto |
| 28–29/12/2026 | v83–v85 | Ligado≠conectado; v84 quebrada, rollback, conferir APK por dentro | id 4; APK sem leitor publicado olhando só assinatura/tamanho |
| 30/12/2026 | v88–v90 | 5 telas, orçamento com número, feedback num botão só, total rotulado | id 5; testador travando em tela; pacote completo num toque |
| 30/12/2026 | v91 | Integridade de casamento + captura/aceite, plausibilidade em toda fonte | ids 10–12 + divergência inversa: identidade se perdia, total do dia virava valor |
| 31/12/2026 | v92 | Fusão fragmento×card, OCR tardio pelo captureId | id 13: dois registros R$ 0 da mesma corrida |
| 31/12/2026 | v93 = **V2** | Dois olhos + cérebro único, captureId ponta a ponta, coleta obrigatória, diagnóstico invisível, favoritos/recentes | ids 13–15 com prova visual aberta: ausência de coleta, imagem de outra corrida, confirmação ressuscitando, estado preso recusando atualizar |
| 31/12/2026 noite | **V3** (a criar) | Fusão V1+V2, transplante detecção 99 | id 16: V2 falhou no primeiro dia; 99 funcionava no V1 (hipótese Marcus) |

Leitura da linha: cada mudança nasceu de um feedback com evidência, e o
defeito seguinte quase sempre era o fundo que o remendo anterior não tocou
— identidade. O V3 não recomeça: funde o que provou funcionar nos dois.
