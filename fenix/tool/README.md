# Verificação local da Fênix

Na raiz do clone, instale o hook:

```bash
bash fenix/tool/install-git-hooks.sh
```

Antes de criar o commit, formate os arquivos:

```bash
bash fenix/tool/format.sh
git add fenix/lib fenix/test
git commit -m "..."
```

O hook `pre-push` executa `fenix/tool/verify.sh`: verifica formatação sem modificar arquivos, roda análise estática e testes Flutter. Se algum arquivo precisar de formatação, o push é bloqueado; execute `format.sh`, faça novo stage/commit e tente novamente. Assim o hook não deixa o push passar com alterações de formatação apenas no working tree.

O hook é local ao clone e não é versionado pelo Git. O script e a instrução de instalação são versionados. O GitHub Actions executa o mesmo `verify.sh` para que a validação local e remota não divirjam.

## Regras Firestore

Com Node.js instalado:

```bash
cd fenix
npm install
npx firebase-tools@13.29.2 emulators:exec --only firestore --project demo-controle-fenix "npm test"
```

A suíte testa isolamento entre UIDs, allowlist de campos, limites numéricos e exclusão pelo proprietário. A emulação não substitui testes com o projeto Firebase real nem valida configuração de Auth/Android.
