# Auditoria fresca v84 — 29/12/2026

Base: main local ebf83d9, v1.78.0+84 não publicada (v82 publicada). Somente leitura, dois olhares independentes (A: segurança/sync/backup/leitor; B: dinheiro/bolinha/semáforo/testes/docs). Nada foi alterado.

## Contagem
- Imediato: 4
- Próximo ciclo: 11
- Fila: 13

## Limitações
Console Firebase/Supabase não conferidos (rules aplicadas em produção: não provado). Sem aparelho/emulador; testes/analyze não executados nesta auditoria (estática). Comportamento em rua não provado. Varredura de segredos por regex, não gitleaks.

## IMEDIATO
1. A1 Depurador de tela nasce LIGADO p/ todo usuário, dump sem máscara (nome/endereço) retido 6 dias — CorridaAccessibilityService.java:390,1371,1771,547-549. Local, fora de backup, só sai por toque; mas autorização foi p/ aparelho do Marcus. Correção: padrão desligado, opt-in na Conta.
2. B-01 Hint contradiz máscara: digitar hint '85' vira 0,85; '120' km vira 12,0 — formatadores.dart:25-51; tela_lancamentos.dart:599-613; tela_orcamento.dart:775. Erro 10-100x no primeiro uso. Correção: hints no formato final.
3. B-02 Semáforo duplicado: Dart testado não roda; Java SemaforoBolinha.java:44-60 decide. Limiares/custo duplicados, sem guarda isFinite. Correção: dono único ou teste de paridade.
4. B-03 MANUAL v83/README v73 atrás da v84 — MANUAL.md:3-4,620; README.md:5. Correção: histórico v84 + cabeçalhos.

## PRÓXIMO CICLO
A2 feedback_avisos: anônimo cria sem limite/campos sem teto — firestore.rules:79-88.
A3 Outbox retry eterno em falha permanente; item malformado some em silêncio — firebase_repository.dart:680-686; outbox_nuvem.dart:200-237.
A4 limparTodosDados não apaga config/raiz; sem exclusão de conta — firebase_repository.dart:1340-1345.
A5 Backup casts crus derrubam importação; sem faixas — backup.dart:155,221-223.
B-04 Bolinha arrastável p/ fora da tela sem volta — BolinhaService.java:207-231.
B-05 Sem bolinha semáforo invisível na decisão; 8s elástico por dedup 2s — SemaforoBolinha.java:61-64,133,169.
B-06 CSV padrão inclui provisório e ignora filtro Corridas — exportacao_csv.dart:202; tela_corridas.dart:289.
B-07 Duas comparações mesmo ciclo, % com réguas diferentes — tela_relatorios.dart:353-451; relatorios.dart:343-344.
B-08 Nativo sem teste real, só string no fonte — test/v84_imediatos_produto_test.dart:119-132.
B-09 Goldens telas antigas, job duplicado, test/failures/ versionado (40 PNGs).
B-10 Jargão na tela (janela/KPIs/nome de coluna) — tela_relatorios.dart:250-375.

## FILA
A6 Subcoleções sem validação esquema/tamanho — firestore.rules:42-51.
A7 allowBackup=true leva SharedPreferences ao backup Google — AndroidManifest.xml:30. Decisão consciente a registrar.
A8 Imagem OCR feedback retida além de 30min se app não abrir — CorridaAccessibilityService.java:4371.
A9 Conflito multi-dispositivo sem política (conhecido).
A10 Janela local→outbox declarada no código.
A11 Atualização aceita qualquer host HTTPS (hash+assinatura protegem) — atualizacao.dart:50-54.
B-11 Código morto de dinheiro — relatorios.dart:126,292.
B-12 Copiloto duplicata de data conta 2x no ritmo — copiloto.dart:77-170.
B-13 Copiar orçamento zerado ativo — orcamento.dart:27-162.
B-14 Removibilidade semáforo toca 7 arquivos, comentário promete menos.
B-15 Bolinha toque longo morto, sem anúncio TalkBack do sinal.
B-16 Changelog v84 genérico, sem A-02 — changelog.dart:303-314.
B-17 Relógio real em 2 testes, risco intermitente CI.

## Verificado OK
Leitor somente-leitura (zero performAction/gesture/clique), escopo só Uber/99/DiDi, registro sem nome/endereço, rules anti-autopromoção corretas no arquivo (produção não provada), A-02/A-03 desenho sólido fail-closed, nenhum segredo/chave no histórico, semáforo off+aviso banimento+só exclusiva, bolinha permissão só ao ligar, CSV RFC4180/anti-injection/BOM, regra única de confirmado.
