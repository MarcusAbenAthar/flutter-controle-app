# Verificação local da Fênix

Na raiz do clone:

```bash
bash fenix/tool/install-git-hooks.sh
```

O hook `pre-push` executa `fenix/tool/verify.sh`, que formata `lib/` e `test/`, confirma que não restou diferença de formatação, roda análise estática e testes Flutter.

Também é possível executar manualmente:

```bash
bash fenix/tool/verify.sh
```

O hook é local ao clone e não é versionado pelo Git. O script e a instrução de instalação são versionados. O GitHub Actions executa o mesmo script para que a validação local e remota não divirjam.

## Regras Firestore

Com Node.js instalado, execute:

```bash
cd fenix
npm ci
npx firebase emulators:exec --only firestore --project demo-controle-fenix "npm test"
```

A suíte testa isolamento entre UIDs, allowlist de campos, limites numéricos e exclusão pelo proprietário. A emulação não substitui testes com o projeto Firebase real nem valida configuração de Auth/Android.
