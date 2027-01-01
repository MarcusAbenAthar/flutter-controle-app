# Auditoria independente do Motor V3 — 2027-01-01

## Escopo e veredito

Base auditada: `v3-antigravity`, commit `8c7b14473b2e7a5ddc018eecf2255e4b112a02dc`, contra `bd961f1`, proposta `MOTOR-V3.md`, ajustes/blindagens documentados e feedbacks 13–18.

**Veredito: NÃO FUNDIR a branch original como está.** A implementação contém correções reais e úteis, mas a arquitetura anunciada não está integralmente conectada ao caminho de produção. O complemento desta branch corrige o vínculo entre a foto escolhida para feedback e a metadata global da captura. Isso não fecha os bloqueadores abaixo.

## Achados por urgência

### Imediato

1. **OlhosV3 não participa do pipeline nativo.**
   - Implementação isolada: `android/app/src/main/kotlin/br/com/marcusaben/controle/OlhosV3.java` (classe e métodos `avaliarUber`, `avaliar99`, `avaliar`).
   - O serviço continua classificando com o caminho legado: `CorridaAccessibilityService.java:3408` (`card99SemBotao`), `:3610–3650` (`faseDaTela`), e o método `tipoOferta` no mesmo arquivo. Não há chamada a `OlhosV3.avaliar` no serviço.
   - Consequência: os testes de `OlhosV3` provam a classe pura, não que Uber/99 em produção usem os dois olhos separados. O transplante V1 da 99 está parcialmente representado em helpers, mas não como a arquitetura declarada.
   - Ação necessária: integrar os dois olhos no ponto único de classificação do serviço, preservando explicitamente as regras de aceite, agendada, Radar/lista e os estados existentes; criar testes de integração que comprovem a chamada real. Não fiz essa troca automaticamente porque substituir a classificação central sem replay nativo de árvores reais pode reintroduzir os defeitos que o V3 pretende eliminar.

2. **Prova do filtro de missão continua incompleta.**
   - `config/regras_leitor_v3.json`, `RegrasV3.java` e `motor_v3_regras.dart` implementam exclusões; o fixture usa linhas sintéticas em `test/fixtures/rua/casos_reais_v3.json`.
   - A própria especificação marca o filtro como `provisorio_aguardando_foto_missao`. Não existe no material auditado a árvore/foto real da tela “7/7 viagens” pedida nos feedbacks 16–18.
   - Consequência: a regressão textual é útil, mas não prova que o layout real não contamine valor/destino nem que uma corrida legítima na mesma tela não seja suprimida.
   - Ação: manter provisório; não declarar missão resolvida até fixture sanitizada com árvore e imagem reais.

3. **Feedback 18 permanece sem pacote técnico aberto.**
   - A reconciliação de rua prova fragmentação e divergência do resultado, mas não fecha o mecanismo do fragmento R$ 5,00 nem a composição das 13 Feitas.
   - Consequência: não se pode declarar resolvida a identidade card→aceite→fecho com base apenas na coincidência 19 registros = 19 corridas.
   - Ação: abrir o pacote sanitizado do id 18 e reconciliar cada captureId com disparo, foto, OCR, transição e pouso.

4. **A proteção de privacidade do CI é estreita.**
   - `.github/workflows/flutter-quality.yml` procura somente padrão de e-mail em `test/fixtures/rua/`.
   - Não detecta nome de passageiro, endereço completo, telefone, token, chave ou segredo; também não varre todo o diff.
   - Consequência: o gate atual não prova a regra de sanitização do repositório público.
   - Ação: ampliar o gate para fixtures e arquivos adicionados/alterados, com padrões de segredo e dados pessoais e exceções explícitas revisadas. A varredura manual desta auditoria não substitui um scanner abrangente.

### Próximo ciclo

5. **Testes dos módulos puros não equivalem a teste de integração nativa.**
   - `MotorV3Test.java` exercita `OlhosV3`, `PortaoColetaV3`, `ContadoresVersaoV3`, política do cofre e deriva isoladamente.
   - `test/motor_v3_paridade_test.dart` exercita parser Dart/JSON e invariantes Dart; não reproduz uma árvore real de acessibilidade passando pelo serviço Android até o lançamento.
   - Ação: adicionar fixtures de árvore/evento sanitizadas e teste de integração para a classificação nativa, retry, OCR tardio e pouso.

6. **Contadores ainda precisam de reconciliação semântica.**
   - O clamp evita número negativo e o reset recongela a base. Isso não torna contadores de unidades diferentes uma partição matemática: aparições, tentativas OCR, OCR com valor, falhas e pousos continuam sendo eventos de naturezas distintas.
   - Ação: manter cada métrica nomeada pela unidade e publicar a cadeia por captureId sem afirmar que somas de categorias diferentes devem fechar.

7. **Detector de deriva não é detector de mudança visual completo.**
   - Há chamadas de `registrarTentativaCard` no serviço, mas o contador depende da definição de “tentativa” e do resultado de extração. Falha de coleta/throttle anterior à tentativa pode não alimentar a métrica.
   - Ação: medir também captura recusada/throttle por app e distinguir “sem texto”, “OCR falhou” e “valor não extraído”.

### Fila

8. **Comparação histórica V92 × V93 para 99.** O código conserva sinais de 99 sem botão, mas não há replay pareado da mesma árvore real nas duas implementações. Não afirmar superioridade até essa comparação.
9. **Prova de rua e aparelho.** Exigir ≥30 corridas, ≥3 dias, ≥95% completas, zero duplicadas e zero nomes. Build/CI verde não substitui instalação e rua.
10. **Revisão do limite e retenção do cofre.** Os quatro slots e o limite de 240 KB estão implementados; validar em aparelho rotação de slots, falta de espaço, falha de chave/Keystore e limpeza pós-feedback.

## Complemento realizado nesta branch

### Defeito corrigido: foto de feedback podia não corresponder ao captureId da metadata

Antes do complemento:
- `guardarImagemFeedback` gravava a foto em um slot e atualizava metadata global de `captureId`/`cycleId` e tipo/slot.
- `arquivoImagemFeedback` selecionava o primeiro arquivo pela prioridade fixa do pacote, sem consultar o slot da metadata global.
- Se existisse um slot prioritário antigo, o pacote podia anexar a imagem antiga enquanto a metadata identificava a captura mais recente. Isso viola a regra de identidade da foto.

Mudança:
- `PoliticaCofreFotosV3.slotDaDescricao` extrai e valida o slot declarado na metadata.
- `CorridaAccessibilityService.arquivoImagemFeedback` tenta primeiro o slot identificado pela metadata da última foto; só usa a prioridade antiga como fallback de compatibilidade quando a metadata não identifica um slot válido ou o arquivo atual não existe.
- `MotorV3Test` ganhou regressões para slot válido, inválido e metadata ausente.

Arquivos alterados:
- `android/app/src/main/kotlin/br/com/marcusaben/controle/PoliticaCofreFotosV3.java`
- `android/app/src/main/kotlin/br/com/marcusaben/controle/CorridaAccessibilityService.java`
- `android/app/src/test/java/br/com/marcusaben/controle/MotorV3Test.java`

Também foi adicionada esta branch ao gatilho do workflow `flutter-quality.yml`, para que o CI execute sobre o complemento, e o índice README foi corrigido para não declarar simultaneamente que V3 “não existe” e que já há implementação.

## Limitações da auditoria

- Auditoria baseada no diff e nos arquivos públicos no SHA informado; não tive acesso a APK instalado, árvore bruta sanitizada do feedback 18, tela real da missão, nem execução física em aparelho.
- Não foi feita publicação, merge, alteração de `main` nem comentário/review no PR 31.
- O CI do complemento precisa terminar no SHA final desta branch. Até esse resultado existir, não há alegação de CI verde.
- Mesmo com CI verde, não há validação de rua. O V3 não deve ser tratado como definitivo nem liberado para publicação por este relatório.


Ponta documental desta auditoria: os commits de complemento estão nesta branch; o CI precisa ser lido no SHA final, não em um commit intermediário.
