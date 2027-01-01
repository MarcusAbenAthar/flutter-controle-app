# Plano mestre de reescrita — Fênix

## Objetivo

Substituir integralmente a implementação do Controle por uma arquitetura modular, tipada, testável e sustentável, preservando contratos funcionais e dados dos usuários. Não é uma simples atualização de dependências.

## Inventário inicial da main

Base examinada: `f1b836d7ae6514a977208f31cf4cb274298df0b0`, em 01/01/2027.

- 519 arquivos versionados.
- 57 arquivos em `lib/`.
- 113 arquivos em `test/`.
- 89 arquivos sob `android/`.
- 76 scripts operacionais.
- Manual de produto/engenharia com 2.980 linhas.
- Há código Dart, Kotlin/Java, integrações Firebase, leitor de acessibilidade/OCR, backup, atualização, voz, orçamento, relatórios e UI.

O inventário é de árvore/arquivos, não auditoria linha a linha concluída. Cada módulo precisa ser rastreado até seus contratos, chamadas nativas, formatos persistidos e testes.

## Sequência de migração

### Etapa 0 — Governança e levantamento
- [x] Criar branch `fênix` diretamente de `main`.
- [x] Registrar SHA de base.
- [x] Inventariar diretórios e responsabilidades principais.
- [x] Ler manual, checklist operacional, padrão de engenharia e auditoria v90.
- [ ] Matriz completa: feature -> tela -> serviço -> modelo -> canal Android -> persistência -> testes -> regra.
- [ ] Capturar contratos de backup/Firestore e package/signing/flavors.

### Etapa 1 — Domínio puro
- [x] Money em centavos inteiros.
- [x] Distância em metros e instantes em epoch UTC.
- [x] Modelo sem campos para PII de passageiro/endereço completo.
- [x] Política que rejeita "Selecionar", "Escolher", toast e desaparecimento como prova de aceite.
- [x] Métricas que separam km de app e hodômetro; dias incompletos fora da margem.
- [ ] Parser pt-BR de toda entrada monetária e limites plausíveis.
- [ ] Máquina de estados formal e tabela de transições.
- [ ] Motor de deduplicação/casamento com score, limiar e estado ambíguo.
- [ ] Catálogo completo de testes portados/adaptados.

### Etapa 2 — Persistência e migração
- [ ] Drift/SQLite com transações, constraints, índices e migrações versionadas.
- [ ] Importador legado isolado, idempotente, com relatório de divergência.
- [ ] Migração de dados locais e Firestore sem perda nem troca de UID.
- [ ] Outbox durável, tombstones, retry/backoff e conflitos multi-dispositivo.
- [ ] Backup/restore consistente e retomável.
- [ ] Exclusão integral de conta/dados com prova por camada.

### Etapa 3 — Leitor Android
- [ ] Serviço de acessibilidade somente leitura, com fila limitada e durável.
- [ ] Contrato de eventos nativo/Dart versionado e tolerante a payload inválido.
- [ ] Detector leve separado do parser completo.
- [ ] Retrato efêmero de oferta e ciclo de corrida independentes.
- [ ] OCR local apenas como fallback; imagens temporárias e descarte garantido.
- [ ] Janelas de observação, cronômetro, watchdog e recuperação após reinício.
- [ ] Notificação única por corrida, sem bloquear toques.
- [ ] Testes nativos e integração com fixtures reais sanitizadas.

### Etapa 4 — Aplicação e produto
- [ ] Navegação/telas: Hoje, Corridas, Lançamentos, Orçamento, Relatórios, Conta, Dirigindo, Mapa de bairros.
- [ ] Tema claro/escuro, paletas/adaptações e acessibilidade.
- [ ] Voz local e copiloto financeiro com confirmação de entradas ambíguas.
- [ ] Orçamento gratuito, geocodificação, rotas, pedágios e limitações explícitas.
- [ ] CSV, compartilhamento, feedback sanitizado e changelog.

### Etapa 5 — Plataforma e distribuição
- [ ] Preservar applicationId `br.com.marcusaben.controle` e assinatura até decisão formal.
- [ ] Flavors `direta` e `loja` com permissões/gates separados.
- [ ] Release sem fallback de assinatura debug.
- [ ] Revisar backup Android, permissões e política de acessibilidade/Play.
- [ ] CI verde no SHA exato; build debug e release flavor conforme credenciais disponíveis.

### Etapa 6 — Paridade, prova e corte
- [ ] Testes unitários, integração, widget, nativos, migração, concorrência e falha.
- [ ] Auditoria independente da branch.
- [ ] Prova de rua do leitor: 30 corridas/3 dias, >=95% completas, zero duplicadas/PII e serviço vivo após reinício/atualização.
- [ ] Backup verificável do legado e plano de rollback.
- [ ] Corte para raiz só após todos os gates e revisão.
- [ ] Sem merge/publicação sem autorização.

## Regra de status

"Escrito", "analisado", "testado", "compilado", "validado em aparelho" e "publicado" são estados diferentes. Nenhum será inferido do outro.
