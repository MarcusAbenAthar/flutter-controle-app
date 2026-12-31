# Reauditoria 2 — item 2: exclusiva Dart

Cenário GPT: `leitura_parser.dart` aceitava um botão Aceitar
como `exclusivaProvada`, dispensando margem; Java já exigia selo.

Correção: Dart igual ao nativo — `exclusivaProvada` só com selo
Exclusivo explícito + valor + tempo/km, sem lista/radar/
Selecionar/vários cards/agendada. Um Aceitar = `desconhecida`,
nunca dispensa margem (`sequenciaProvada` só com selo).

Prova: `leitor_reauditoria2_v90_test.dart` grupo 2 (Aceitar
sozinho desconhecida; dois Aceitar em sequência sem selo =
aceite-ambiguo; selo prova). Legados v56/v61 atualizados:
oferta só-Aceitar é desconhecida, continua oferta.

Merge com frente paralela (636fa22..407020d, que provava por um
Aceitar — o bypass reprovado): resolução por conjunção mais
forte que as duas: selo + exatamente um CTA Aceitar + valor +
tempo/km. Selo isolado (banner) também não prova; teste da
frente paralela invertido para o cenário GPT.
