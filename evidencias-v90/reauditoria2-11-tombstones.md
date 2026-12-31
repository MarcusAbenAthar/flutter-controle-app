# Reauditoria 2 — item 11: tombstones vivos

Cenário GPT: teto 5.000 removia tombstone vivo mais antigo;
rajada >5.000 decisões vivas ressuscitava retrato.

Correção: teto virou limiar de poda só de expirados. Vivo
nunca sai pelo teto; poda roda quando a próxima expiração
venceu. Limitação declarada: rajada viva é retida até expirar
(janela de validade limita a vida; memória cresce com a rajada).

Prova: grupo 11 do teste novo — 5.500 vivos simultâneos todos
retidos e o mais antigo presente; após expiração, poda deixa só
o novo.
