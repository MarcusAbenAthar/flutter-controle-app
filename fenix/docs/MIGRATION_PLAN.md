# Plano mestre de reescrita — Fênix

## Objetivo
Substituir integralmente a implementação do Controle por uma arquitetura modular, tipada e testável, preservando contratos funcionais e dados dos usuários. Firebase Auth/Firestore será a fonte oficial de dados. Não haverá banco SQLite/Drift próprio.

## Inventário inicial da main
Base examinada: `f1b836d7ae6514a977208f31cf4cb274298df0b0`, em 01/01/2027.
- 519 arquivos versionados.
- 57 arquivos em `lib/`.
- 113 arquivos em `test/`.
- 89 arquivos sob `android/`.
- 76 scripts operacionais.
- Manual de produto/engenharia com 2.980 linhas.

Inventário de árvore não equivale a auditoria linha a linha. Cada módulo será rastreado até contratos, chamadas nativas, formatos persistidos e testes.

## Sequência de migração
### Etapa 0 — Governança e levantamento
- [x] Criar branch `fênix` diretamente de `main`.
- [x] Registrar SHA de base e inventário inicial.
- [x] Ler manual, checklist operacional e regras Firestore legadas.
- [ ] Matriz feature -> tela -> serviço -> modelo -> canal Android -> Firestore -> testes.
- [ ] Capturar contratos de backup, UID, package/signing e flavors.

### Etapa 1 — Domínio puro
- [x] Money em centavos inteiros.
- [x] Distância em metros e instantes em epoch UTC.
- [x] Modelo sem campos para PII de passageiro/endereço completo.
- [x] Política que rejeita botões de oferta, toast e desaparecimento como prova de aceite.
- [x] Métricas que separam km de app e hodômetro.
- [ ] Máquina de estados formal, deduplicação e casamento ambíguo.
- [ ] Portar/adaptar todos os testes de regressão do legado.

### Etapa 2 — Firebase e migração
- [x] Definir Firestore como fonte oficial; remover Drift/SQLite do manifesto de dependências.
- [x] Definir escopo por UID e coleções de domínio.
- [x] Implementar sessão Firebase/Auth inicial e repositórios de corridas, lançamentos, fechamentos e configuração (sem migração ainda).
- [x] Versionar regras Firestore com allowlists/limites e adicionar testes no Emulator Suite ao CI (execução pendente da nova run).
- [x] IDs estáveis e gravação idempotente por documento; observar metadata/cache e usar fila offline nativa do SDK. Recuperação/UX de falha ainda pendente.
- [ ] Importador legado idempotente com relatório de divergência e backup verificado.
- [ ] Backup/restore consistente, retomável e sem troca de UID.
- [ ] Exclusão integral de conta/dados com prova por camada.

### Etapa 3 — Leitor Android
- [ ] Serviço de acessibilidade somente leitura.
- [ ] Contrato nativo/Dart versionado e tolerante a payload inválido.
- [ ] Detector, retrato efêmero de oferta e ciclo de corrida independentes.
- [ ] OCR local somente como fallback.
- [ ] Deduplicação, janelas de observação e watchdog.
- [ ] Notificação única por corrida, sem bloquear toques.
- [ ] Testes nativos e integração com fixtures sanitizadas.

### Etapa 4 — Aplicação e produto
- [ ] Telas: Hoje, Corridas, Lançamentos, Orçamento, Relatórios, Conta, Dirigindo e Mapa de bairros.
- [ ] Tema claro/escuro, paletas e acessibilidade.
- [ ] Voz local e copiloto financeiro com confirmação de entradas ambíguas.
- [ ] Orçamento, geocodificação, rotas e pedágios.
- [ ] CSV, compartilhamento e feedback sanitizado.

### Etapa 5 — Plataforma e distribuição
- [ ] Preservar applicationId `br.com.marcusaben.controle` e assinatura.
- [ ] Flavors `direta` e `loja` com gates distintos.
- [ ] Release sem fallback de assinatura debug.
- [ ] Revisar permissões e política de acessibilidade/Play.
- [ ] CI verde no SHA exato; builds por flavor conforme credenciais disponíveis.

### Etapa 6 — Paridade, prova e corte
- [ ] Testes unitários, integração, widget, nativos, migração, concorrência e falha.
- [ ] Auditoria independente.
- [ ] Prova de rua do leitor: 30 corridas/3 dias, >=95% completas, zero duplicadas/PII e serviço vivo após reinício/atualização.
- [ ] Backup verificável do legado e rollback.
- [ ] Corte para raiz somente após todos os gates.
- [ ] Sem merge/publicação sem autorização.

## Regra de status
"Escrito", "analisado", "testado", "compilado", "validado em aparelho" e "publicado" são estados diferentes. Nenhum será inferido do outro.
