# Motores de leitura — índice e comparação

Este diretório organiza os motores de leitura de card do controle-app para
qualquer agente (GPT, Claude, Antigravity ou outro) identificar **qual motor
está em uso**, comparar feedback × motor e trabalhar no próximo sem recomeçar
do zero. O manual único do projeto continua sendo o [MANUAL.md](../../MANUAL.md);
aqui fica só o recorte dos motores e do histórico de feedback sanitizado.

## Motor em uso hoje

**V2** — publicado na **v93 (1.87.0, versionCode 93, 31/12/2026)**.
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
| **V3** | **Fusão do V1 com o V2** — melhor dos dois mundos, definitivo; a criar | ainda não existe | [MOTOR-V3.md](MOTOR-V3.md) |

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
