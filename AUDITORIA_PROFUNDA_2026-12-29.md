# Auditoria profunda — Controle

**Data:** 29/12/2026 UTC (28/12/2026 no horário de Brasília)  
**Branch:** `audit/auditoria-profunda-2026-12-28`  
**Base:** `main` em `1f452e035c417ee2fbb65f03be10445832b0a74a`  
**Escopo:** auditoria estática de arquitetura, persistência, sincronização, regras Firebase, leitor Android/Dart, backup, cálculos, atualização, distribuição, CI, testes e documentação.

## Resultado executivo

Foram encontrados **2 problemas críticos/altos de segurança e integridade**, vários defeitos funcionais de severidade alta/média e falhas reais na suíte de CI.

O achado mais grave está em `firestore.rules`: a regra recursiva permite que um usuário altere o próprio documento raiz `usuarios/{uid}`, inclusive o campo `nivel`, apesar das regras explícitas que tentam impedir isso. Como consequência, o usuário pode se promover a nível 3 e ler os avisos globais de feedback que contêm nome, e-mail e relato de outros usuários.

**Importante:** o próprio `MANUAL.md` declara que as regras versionadas ainda não foram aplicadas ao Firebase Console e que o conteúdo atualmente implantado não foi conferido. Portanto, o defeito está comprovado no arquivo versionado, mas esta auditoria **não prova que o banco de produção esteja atualmente exposto**. Não aplicar esse ruleset antes da correção e de testes no emulador.

Também foi confirmado que o repositório local é compartilhado entre contas e que a migração pode enviar dados locais de uma conta anterior para outra conta, além de sobrescrever documentos remotos do mesmo dia. A sincronização normal não possui outbox durável nem confirmação remota antes de considerar a mutação concluída.

## 1. Achados críticos e altos

### A-01 — Bypass de autopromoção nas regras do Firestore

**Severidade: CRÍTICA — corrigir antes de aplicar as regras.**

Arquivo: [firestore.rules, linhas 23–39](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/firestore.rules#L23-L39)

O arquivo declara `rules_version = '2'`. Dentro de `match /usuarios/{uid}`, as linhas 30–35 restringem criação/atualização do documento raiz e proíbem sua exclusão. Porém, o bloco interno:

```
match /{document=**} {
  allow read, write: if ownsUserData(uid);
}
```

também corresponde ao documento `usuarios/{uid}` em Rules v2: o curinga recursivo pode corresponder a **zero segmentos**. As permissões de blocos que correspondem ao mesmo caminho são combinadas por OR; basta uma condição permitir para a operação ser aceita.

Consequência concreta:
1. O usuário autenticado pode criar/atualizar o próprio documento raiz e definir `nivel: 3`.
2. Também pode apagar o próprio documento raiz, apesar do `allow delete: if false` específico.
3. A função `nivelDoSolicitante()` passa a ler o nível 3 desse documento.
4. A regra de `feedback_avisos` libera `get/list/update/delete` para nível 3.
5. Os avisos contêm `uid`, `nome`, `email`, versão e relato do usuário que enviou o feedback.

Fontes oficiais que confirmam a semântica:
- [Firebase — Rules v2: curinga recursivo corresponde a zero ou mais segmentos](https://firebase.google.com/docs/firestore/security/rules-structure#recursive_wildcards).
- [Firebase — regras sobrepostas são combinadas por OR](https://firebase.google.com/docs/firestore/security/rules-structure#overlapping_match_statements).

O teste atual em [test/v81_test.dart, linhas 157–166](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/test/v81_test.dart#L157-L166) apenas verifica se determinados textos existem no arquivo. Não executa autorização real e não detecta o bypass.

**Correção necessária:** restringir a regra recursiva a documentos de subcoleções, sem permitir que ela corresponda ao documento raiz; preferir regras explícitas para as coleções existentes. Criar testes de emulador para: usuário A não alterar o próprio nível, não excluir o documento raiz, não ler avisos globais, usuário nível 3 autorizado, usuário B negado, usuário sem autenticação negado. Só depois comparar e aplicar no Console com autorização expressa.

### A-02 — Migração mistura dados locais entre contas e pode sobrescrever a nuvem

**Severidade: ALTA — risco de privacidade e perda de dados.**

Arquivos:
- [firebase_repository.dart, linhas 191–208](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/lib/services/firebase_repository.dart#L191-L208)
- [firebase_repository.dart, linhas 258–305](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/lib/services/firebase_repository.dart#L258-L305)
- [preferencias.dart, chave única uidMigrado](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/lib/services/preferencias.dart#L20-L28)

O armazenamento local não identifica a qual UID cada lançamento/corrida pertence. Há apenas uma chave global `firestore_uid_migrado_v56`, que guarda um único UID.

Quando o usuário troca para um UID diferente, `trocarUsuario()` chama `_restaurarSeLocalVazioInterno()`. Se já existem dados locais e o marcador não corresponde ao UID de destino, o método envia todo o conteúdo local para a nova conta. Ele não baixa primeiro a nuvem dessa conta nem faz uma mesclagem por registro.

Além da mistura entre contas, os lançamentos são gravados por data com `.doc(l.data).set(...)`. Se a conta de destino já tiver um lançamento para a mesma data, o documento remoto é substituído pelo conteúdo local. Fechamentos também são gravados por data com `set`.

Cenário reproduzível pela lógica:
- Conta A deixa histórico local no aparelho.
- O usuário sai e entra na conta B, que já possui histórico remoto.
- A migração identifica dados locais e os envia para B.
- Dias coincidentes podem sobrescrever os documentos de B.
- Os dados locais de A passam a integrar a conta B.

O manual reconhece que não existe política de conflito multi-dispositivo. O problema é mais amplo: hoje nem sequer há identificação de proprietário dos dados locais.

**Correção necessária:** definir identidade/proprietário do conjunto local, política explícita de troca de conta e estratégia de merge por entidade/versão. Nunca migrar automaticamente um conjunto local de proprietário desconhecido para uma conta existente. Testar A→B, B→A, logout, login em conta existente e dois dispositivos com alterações no mesmo dia.

### A-03 — Sincronização Firestore sem outbox durável; falhas remotas podem ficar permanentes

**Severidade: ALTA — risco de divergência e perda de backup remoto.**

Arquivo: [firebase_repository.dart, linhas 166–178 e 211–235](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/lib/services/firebase_repository.dart#L166-L235)

As mutações locais são confirmadas sem esperar a gravação remota. `_espelharApos()` agenda a operação em `_filaNuvem` e captura erros apenas para escrever no log. O próprio comentário das linhas 211–213 admite que a fila não é durável após encerramento do processo.

O marcador `uidMigrado` evita reenvio integral nas próximas aberturas. Depois que ele é gravado, uma falha em uma gravação normal não dispara uma migração corretiva automática. Não existe outbox persistida, estado pendente por entidade, retry com backoff ou reconciliação periódica.

Há ainda gravações remotas de múltiplos documentos feitas em sequência, sem batch/transaction: por exemplo, corrida e lançamento diário. Se a primeira escrita funcionar e a segunda falhar, a nuvem fica parcialmente atualizada.

**Impacto:** o dado local pode parecer salvo, mas a nuvem permanecer desatualizada indefinidamente. Uma reinstalação, troca de aparelho ou restauração pode perder o que não chegou ao Firestore.

**Correção necessária:** outbox persistente no armazenamento local, estados pendente/sincronizado/falhou, retry idempotente, reconciliação e batch para operações que atualizam corrida + lançamento + fechamento. A UI deve distinguir “salvo no aparelho” de “sincronizado”.

### A-04 — Falha de inicialização do Firebase não é recuperada no mesmo processo

**Severidade: MÉDIA/ALTA — login pode aparentar sucesso sem sincronização.**

Arquivos:
- [firebase_repository.dart, linhas 100–153](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/lib/services/firebase_repository.dart#L100-L153)
- [conta.dart, linhas 120–133 e 183–213](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/lib/services/conta.dart#L120-L213)

Se `Firebase.initializeApp()` falhar/estourar o timeout durante `criarRepository()`, o método retorna `LocalRepository` e não cria `FirestoreRepository`.

Mais tarde, a tela de Conta pode inicializar Firebase novamente e autenticar o usuário. Porém, `criarConta()` e `entrar()` apenas chamam `firestoreRepo?.trocarUsuario(...)`. Se a referência global continua nula, a chamada vira no-op. Não há reconstrução/substituição do repositório local por um repositório Firestore.

**Impacto:** o usuário pode estar autenticado, mas as operações continuam apenas locais até reiniciar/recriar o repositório. O estado visual de autenticação não prova que o espelhamento esteja ativo.

**Correção necessária:** tornar a inicialização/reconexão do repositório um fluxo explícito e observável; após autenticação bem-sucedida, garantir que o repositório ativo esteja ligado ao UID atual ou informar claramente que a sincronização permanece indisponível.

## 2. Leitor Android e fila de eventos

### A-05 — Evento malformado pode bloquear permanentemente a drenagem da fila

**Severidade: ALTA/MÉDIA — pode impedir que eventos posteriores sejam processados.**

Arquivo: [leitura_servico.dart, linhas 1185–1225 e 1319–1335](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/lib/services/leitura_servico.dart#L1185-L1335)

O Dart lê o lote inteiro, faz casts diretos (`e as Map<String,dynamic>`, `m['textos'] as List<dynamic>?`) e só chama `confirmarFila` depois de processar todo o lote e salvar os resultados.

Se um único item tiver estrutura/tipo inválido, a exceção interrompe o lote. O catch externo registra erro e não confirma a fila. O mesmo evento continua armazenado e será relido na próxima drenagem; se continuar inválido, impede que os eventos seguintes avancem.

O catch também grava `pkg: '99'` fixo. Erros ocorridos durante processamento Uber ficam classificados como 99, contaminando o diagnóstico.

**Correção necessária:** validar cada evento isoladamente, colocar evento inválido em dead-letter/quarentena com motivo e permitir que os demais sejam processados; derivar pacote real no diagnóstico.

### A-06 — Limite nativo de 300 eventos ainda pode descartar eventos fortes

**Severidade: MÉDIA — perda possível em backlog prolongado.**

Arquivo: [CorridaAccessibilityService.java, linhas 2976–3021](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/android/app/src/main/kotlin/br/com/marcus/aben/controle/CorridaAccessibilityService.java#L2976-L3021)

A fila é limitada a 300. O algoritmo remove primeiro eventos de menor prioridade, mas, quando só restam eventos de prioridade alta, também descarta eventos fortes. Os contadores são registrados no diagnóstico, portanto não é correto chamar o descarte atual de totalmente silencioso; porém, não há recuperação dos eventos descartados nem garantia de preservar todos os aceites em um backlog longo.

**Correção necessária:** monitorar idade/tamanho do backlog, priorizar aceite com retenção garantida, persistir dead-letter e alertar o usuário quando um evento forte for perdido.

## 3. Agendamentos, backup e integridade financeira

### A-07 — Data de agendamento sem ano pode cair no ano errado; datas inválidas são normalizadas

**Severidade: MÉDIA.**

Arquivo: [leitura_parser.dart, linhas 1033–1054](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/lib/services/leitura_parser.dart#L1033-L1054)

Para texto `dd/MM HH:mm` sem ano, o parser usa sempre `base.year`. Não verifica se a data já passou para decidir o próximo ano. Exemplo: em 31/12, um card com `01/01 06:00` vira 01/01 do mesmo ano, quase doze meses no passado, em vez do próximo dia 1º de janeiro.

Além disso, `DateTime(ano, mês, dia...)` normaliza datas impossíveis em vez de rejeitá-las; por exemplo, uma combinação inválida de dia/mês pode avançar para o mês seguinte.

O fallback de hora solta tem regra de “passou mais de uma hora, amanhã”, mas esse tratamento não é aplicado ao ramo explícito dd/MM.

**Correção necessária:** validar calendário, escolher próxima ocorrência quando o ano estiver ausente e cobrir virada de ano, fevereiro/leap year e datas inválidas em testes.

### A-08 — Compatibilidade de backup compara o resumo do dia, não a identidade das corridas

**Severidade: MÉDIA — pode anexar corridas diferentes no mesmo dia.**

Arquivo: [backup.dart, linhas 262–319](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/lib/services/backup.dart#L262-L319)

A decisão de considerar um dia compatível usa os totais do lançamento diário. Se dois conjuntos diferentes de corridas tiverem o mesmo resumo diário, o dia pode entrar em `diasCompativeis`; em seguida, corridas do backup com IDs/chaves diferentes das locais são anexadas.

A verificação não compara o conjunto completo de corridas do dia nem uma versão/hash do snapshot. Isso abre uma janela para duplicar corridas e fazer a soma das corridas divergir do lançamento diário.

**Correção necessária:** comparar identidade e conteúdo das corridas por dia, ou usar snapshot/versionamento consistente; não inferir equivalência de corridas apenas por igualdade de totais agregados.

### A-09 — Backup valida formato/data, mas não valida limites numéricos financeiros

**Severidade: MÉDIA.**

Arquivos:
- [backup.dart, linhas 161–190](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/lib/services/backup.dart#L161-L190)
- [lancamento.dart, desserialização de Lancamento/Corrida](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/lib/models/lancamento.dart)

O analisador rejeita estrutura/listas e datas inválidas, mas não impõe limites não negativos ou plausibilidade para valores, km, despesas, consumo e tarifas. Os factories convertem `num` diretamente para `double`. O estado confirmado da corrida verifica finitude, mas não exige valor não negativo.

Um backup editado/corrompido pode introduzir valor negativo, km negativo ou custo/tarifa fora de faixa e contaminar bruto, km, líquido e R$/km.

**Correção necessária:** validar cada campo por domínio, rejeitar valores não finitos/negativos quando não fizerem sentido e validar invariantes entre corrida, lançamento e fechamento. Adicionar testes de backup com valores negativos e extremos.

### A-10 — Importação de backup não é transacional por inteiro

**Severidade: MÉDIA/BAIXA — risco documentado, parcialmente mitigado.**

Arquivo: [backup.dart, linhas 246–350](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/lib/services/backup.dart#L246-L350)

A importação grava lançamentos, corridas, fechamentos e preferências em operações sequenciais. Uma interrupção pode deixar uma restauração parcial. As funções `SeAusente` e a lógica de retomada reduzem duplicação em nova tentativa, mas não existe uma transação única nem um estado explícito de importação em andamento.

O próprio MANUAL registra que a importação é retomável, mas não transacional. Não é uma falha nova, mas permanece uma limitação real.

**Correção necessária:** manter um identificador de importação/progresso, validar o backup inteiro antes de tocar no estado e oferecer retomada explícita; avaliar snapshots atômicos para os dados locais.

## 4. Privacidade, assinatura e distribuição

### A-11 — Backup automático Android inclui o SharedPreferences com os dados financeiros

**Severidade: MÉDIA — decisão de privacidade precisa ser explícita.**

Arquivos:
- [AndroidManifest.xml, linhas 22–29](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/android/app/src/main/AndroidManifest.xml#L22-L29)
- [backup_rules.xml](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/android/app/src/main/res/xml/backup_rules.xml)
- [MainActivity.java, linhas 28–29](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/android/app/src/main/kotlin/br/com/marcusaben/controle/MainActivity.java#L28-L29)

O app define `allowBackup=true` e armazena o repositório local no SharedPreferences `controle`. As regras de backup excluem arquivos de log/imagem, mas não excluem o domínio `sharedpref`. As regras de extração também excluem apenas `domain="file"`.

Assim, os dados financeiros e preferências armazenados em SharedPreferences ficam elegíveis para backup em nuvem/transferência de dispositivo do Android.

**Decisão necessária:** se isso é intencional, documentar na política de privacidade e no Data Safety. Se não for, excluir explicitamente o domínio SharedPreferences ou migrar os dados sensíveis para armazenamento com política de backup deliberada. O backup manual do app não substitui essa decisão.

### A-12 — A chave histórica de distribuição é atribuída também ao build Debug

**Severidade: MÉDIA/ALTA — risco de higiene de assinatura.**

Arquivo: [android/app/build.gradle.kts, linhas 73–102](https://github.com/MarcusAbenAthar/flutter-controle-app/blob/audit/auditoria-profunda-2026-12-28/android/app/build.gradle.kts#L73-L102)

Quando existe `build/manual-release/debug.keystore`, o bloco `getByName("debug")` substitui a assinatura Debug pela mesma chave descrita como usada nos APKs manuais históricos, com alias/senhas padrão de debug. Isso significa que APKs Debug locais podem ser assinados com o certificado de distribuição.

O Release do Gradle exige outra configuração, mas o caminho manual v82 assina o APK com esse mesmo arquivo.

Não encontrei a chave privada no repositório; este achado **não é vazamento da chave**. O problema é reutilizar o certificado de distribuição no tipo Debug e misturar o papel das duas assinaturas.

**Correção necessária:** manter a chave histórica exclusivamente no signingConfig Release/fluxo de distribuição; Debug deve usar a chave Debug gerada pelo Android. Conferir o fingerprint do APK publicado antes de qualquer migração.

## 5. CI, build e testes

### A-13 — CI da main está vermelho: 803 testes passaram e 23 falharam

**Severidade: ALTA — bloqueia o pipeline de qualidade.**

Execução da main no commit-base exato:
[GitHub Actions run #52423541368](https://github.com/MarcusAbenAthar/flutter-controle-app/actions/runs/52423541368)

Resultado:
- `Analyze`: sucesso.
- `Test`: falha.
- **803 testes passaram; 23 falharam.**
- Builds Debug direta e loja foram ignorados porque a etapa Test falhou.
- Não houve validação de Release nessa workflow.

As 23 falhas são:

**Uma falha funcional de teste (fixture dependente da data):**
- `test/v75_cancelamento_exclusao_test.dart`: “confirmada: diálogo diz o impacto, exclui e Desfazer restaura bruto e registro”.
- A fixture grava uma corrida em 28/12/2026, mas `TelaCorridas` inicia no filtro “Hoje” e calcula a data com `DateTime.now()`. O runner executou em 29/12 UTC; por isso a corrida não apareceu e `find.byType(ListTile)` encontrou zero widgets. O teste deve fixar `hojeIso` ou selecionar “Tudo”. É falha de determinismo do teste, não prova de defeito na exclusão.

**22 falhas Golden:**

| Preview | Tema | Diferença |
|---|---|---:|
| v13 orçamento | escuro | 0,17% — 553 px |
| v13 dirigindo | escuro | 0,21% — 719 px |
| v13 conta | escuro | 3,32% — 11.112 px |
| v13 orçamento | claro | 0,16% — 549 px |
| v13 dirigindo | claro | 0,21% — 713 px |
| v13 conta | claro | 3,30% — 11.053 px |
| v16 lançamentos | escuro | 0,94% — 3.164 px |
| v16 relatórios | escuro | 0,27% — 914 px |
| v16 lançamentos | claro | 0,94% — 3.160 px |
| v16 relatórios | claro | 0,27% — 889 px |
| v14 onboarding | escuro | 0,73% — 2.432 px |
| v14 conta-leitura-backup | escuro | 38,80% — 129.923 px |
| v14 onboarding | claro | 0,71% — 2.389 px |
| v14 conta-leitura-backup | claro | 39,67% — 132.845 px |
| v15 lançamentos | escuro | 0,94% — 3.164 px |
| v15 relatórios | escuro | 0,27% — 914 px |
| v15 lançamentos | claro | 0,94% — 3.160 px |
| v15 relatórios | claro | 0,27% — 889 px |
| v17 lançamentos | escuro | 0,94% — 3.164 px |
| v17 dirigindo | escuro | 0,21% — 719 px |
| v17 lançamentos | claro | 0,94% — 3.160 px |
| v17 dirigindo | claro | 0,21% — 713 px |

As diferenças idênticas entre previews antigos sugerem desatualização de baselines ou alteração compartilhada de renderização. A tela Conta leitura/backup da v14 tem diferença muito alta e precisa de inspeção visual antes de atualizar qualquer Golden. O workflow não publica as imagens de diff como artifact, dificultando diagnóstico posterior.

O Flutter é configurado como `channel: stable`, sem versão exata fixada; a execução usou Flutter 3.50.4/Dart 3.14.4. Isso reduz a reprodutibilidade dos Goldens.

### A-14 — Fluxo de Release da main está desatualizado para v83

**Severidade: MÉDIA/ALTA — risco de gerar versão errada.**

- `pubspec.yaml` e `MANUAL.md` apontam para v83 / 1.77.0.
- `README.md` ainda declara v73 / 1.67.0.
- A última rotina manual versionada na raiz é `manual_build_release_v82.sh`.
- Esse script fixa `--version-code 82`, `--version-name 1.76.0` e gera `controle-release-v82.apk`.
- Não existe `manual_build_release_v83.sh` na main.
- A workflow `flutter-quality.yml` executa builds Debug, não Release.
- O workflow de qualidade só dispara em uma lista fechada de branches; esta branch de auditoria não está na lista.

**Impacto:** seguir a instrução genérica do manual sem perceber a defasagem pode gerar o APK v82 a partir de uma árvore cujo pubspec é v83, ou deixar o Release sem validação no pipeline principal.

**Correção necessária:** centralizar o versionamento no pubspec/Gradle, substituir scripts versionados por um único script parametrizado ou pipeline reproduzível e adicionar build Release sem credenciais históricas (assinatura descartável) à CI da main.

## 6. Redundâncias e riscos estruturais

### A-15 — Scripts de build históricos duplicados

**Severidade: BAIXA/MÉDIA — manutenção e risco de divergência.**

Inventário da main:
- 81 scripts `manual_build_release_vN.sh` na raiz.
- 72 cópias em `scripts/legacy_build/`.
- A cópia v73 da raiz e a cópia legacy são byte a byte idênticas (159 linhas, 10.377 bytes).
- Existem duas cópias de `prepare_firebase.py` (147 linhas cada), com diferenças de caminho-base.

A duplicação não agrega valor operacional quando o mesmo script é mantido em dois locais. Pode levar a corrigir uma cópia e executar outra.

**Correção necessária:** preservar o histórico necessário em uma única pasta/arquivo de arquivo imutável e manter apenas um fluxo atual parametrizado.

### A-16 — Hotspots grandes e fortemente acoplados

**Severidade: BAIXA/MÉDIA — custo de manutenção e risco de regressão.**

Tamanhos observados:
- `CorridaAccessibilityService.java`: 208.629 bytes.
- `leitura_filas.dart`: 115.334 bytes.
- `tela_conta.dart`: 93.966 bytes.
- `leitura_servico.dart`: 51.124 bytes.
- `leitura_parser.dart`: 38.840 bytes.

O leitor concentra grande parte do comportamento em um serviço Java monolítico e em arquivos Dart ligados por `part`, compartilhando namespace privado. Isso facilita compartilhar estado, mas não cria fronteiras reais de módulo nem isolamento de testes. A regra de “dono único do leitor” deve continuar, porém a lógica pura de fila, parsing, política de transição e persistência pode ser extraída para unidades testáveis sem duplicar a propriedade do serviço.

O repositório local também mantém conjuntos de dados em JSON dentro de SharedPreferences. Cada mutação reserializa conjuntos inteiros; não há benchmark de crescimento de histórico. É risco de escala/performance, não falha medida nesta auditoria.

### A-17 — Rate limiter de serviços públicos não é seguro contra chamadas concorrentes

**Severidade: BAIXA/MÉDIA — pode violar o intervalo pretendido.**

Arquivos: `lib/services/rota.dart` e `lib/services/pedagios.dart`.

O helper `_respeitarIntervalo` calcula a espera usando o último timestamp global recebido como argumento e só atualiza o timestamp depois do `Future.delayed`. Duas chamadas concorrentes podem ler o mesmo timestamp anterior, esperar o mesmo intervalo e disparar juntas. O espaçamento funciona em chamadas sequenciais, mas não constitui uma fila/lock global.

O mesmo padrão aparece na consulta Overpass. Sob chamadas concorrentes, o app pode exceder o intervalo que pretende respeitar nos serviços públicos.

**Correção necessária:** reservar o próximo slot antes do await ou serializar chamadas por provedor.

### A-18 — Documentação contraditória

**Severidade: BAIXA, mas precisa ser corrigida para evitar operação errada.**

- `README.md` declara v73, enquanto o código e MANUAL apontam v83.
- O início do `MANUAL.md` ainda afirma que `firestore.rules` não está versionada; a seção 9.4 afirma corretamente que o arquivo está na raiz, mas não foi aplicado/testado.
- A documentação de Release descreve um script `manual_build_release_vNN.sh` genérico, mas a main só tem script até v82.

A seção de estado atual deve ser a única fonte da versão corrente; remover afirmações históricas contraditórias ou marcá-las explicitamente como histórico.

## 7. Pontos verificados que não foram classificados como defeito

- A exportação CSV já protege campos textuais contra formula injection (prefixos `=`, `+`, `-`, `@` e tabulação).
- O flavor `loja` remove `REQUEST_INSTALL_PACKAGES` por manifest merger.
- A validação da atualização exige HTTPS, versionCode maior e SHA-256 bem-formado; a instalação continua dependente de confirmação do Android.
- A captura/OCR é descrita como local e temporária; esta auditoria não encontrou evidência de envio automático da imagem ou do nome/endereço do passageiro nos fluxos examinados.
- A fila nativa registra contadores de descartes; o problema é ausência de recuperação, não invisibilidade absoluta.
- A regra do Firestore não foi aplicada nem testada no Console, conforme o próprio manual. Nenhuma afirmação sobre o estado remoto atual foi feita.

## 8. Plano de correção recomendado — ordem

1. **Bloquear a aplicação de `firestore.rules` até corrigir A-01.** Criar testes com Firebase Emulator; validar autopromoção, exclusão do root e leitura dos avisos globais.
2. Resolver propriedade dos dados locais e migração entre contas (A-02); estabelecer política de conflito multi-dispositivo.
3. Implementar outbox durável e reconciliação para o Firestore (A-03); operações relacionadas devem ser atômicas.
4. Tornar recuperação de Firebase após timeout explícita (A-04).
5. Tornar drenagem tolerante a evento inválido e preservar aceites (A-05/A-06).
6. Corrigir parser de datas agendadas e validar calendários (A-07).
7. Fortalecer validação e merge do backup (A-08/A-09/A-10).
8. Definir política de backup Android e separar chave Debug/Release (A-11/A-12).
9. Corrigir fixture de data e investigar os 22 Goldens; fixar versão Flutter e publicar artifacts de diff (A-13).
10. Corrigir scripts/documentação e reduzir duplicações (A-14 a A-18).

## 9. Limites da auditoria

- A auditoria foi feita sobre a árvore GitHub da main no SHA informado, com leitura estática dos módulos críticos e inventário dos 465 arquivos rastreados.
- Foi consultada a execução real do GitHub Actions da main no mesmo SHA. Não executei Flutter localmente neste ambiente.
- Não tive acesso ao Firebase Console, ao projeto remoto, ao emulador Firestore nem a um aparelho físico. Portanto, não validei regras implantadas, sincronização real, OCR em rua, desempenho em turno ou instalação de APK.
- Não alterei código de produto, regras Firebase, scripts de build ou configurações de produção. Esta branch contém somente este relatório.
- Nenhuma outra branch foi alterada ou usada como base.

**Conclusão:** a main não deve receber uma nova publicação antes de resolver o bypass de segurança do ruleset, definir a migração segura entre contas e corrigir a sincronização sem outbox. A suíte de CI também está vermelha no commit auditado; a falha funcional de teste é determinística por data, mas os 22 Goldens precisam de inspeção antes de qualquer atualização automática.
