#!/usr/bin/env bash
set -euo pipefail
ROOT="$(git rev-parse --show-toplevel)"
HOOKS="$(git -C "$ROOT" rev-parse --git-path hooks)"
mkdir -p "$HOOKS"
cat > "$HOOKS/pre-push" <<'HOOK'
#!/usr/bin/env bash
set -euo pipefail
ROOT="$(git rev-parse --show-toplevel)"
bash "$ROOT/fenix/tool/verify.sh"
HOOK
chmod +x "$HOOKS/pre-push"
echo "Hook pre-push instalado. O push executará format, analyze e tests."
