#!/usr/bin/env bash
set -euo pipefail
umask 077

# For an independently authorized PERSONAL ChatGPT Plus/Pro account only.
# Run interactively on the Kubernetes controller via SSH from the Mac.
# Never reuse ~/.codex/auth.json from another app or an organization account.
# This helper performs a fresh one-time device-code login and installs the
# resulting credentials into Hindsight's private, persistent Codex home.

NAMESPACE=hindsight
AUTH_DIR=/home/hindsight/.hindsight/chatgpt/private/codex
CODEX_CLI_VERSION=0.156.1

for program in kubectl node npm npx mktemp; do
  if ! command -v "$program" >/dev/null 2>&1; then
    echo "Missing required command: $program" >&2
    exit 1
  fi
done

echo "Hindsight Codex OAuth: personal-development login"
echo "Use ONLY a separate account that is allowed to authorize this usage."
echo "Do not select the organization account that denied Hindsight access."
echo "OpenRouter remains the active provider until a later configuration review."
read -r -p "Type PERSONAL to confirm this is an allowed personal account: " answer
if [[ "$answer" != PERSONAL ]]; then
  echo "Cancelled: no credentials created."
  exit 1
fi

kubectl -n "$NAMESPACE" exec deploy/hindsight-api -- \
  sh -c "test -d '$AUTH_DIR' && test -w '$AUTH_DIR' && test ! -e '$AUTH_DIR/auth.json'"

state_home="$HOME/.local/state/hindsight"
mkdir -p "$state_home"
chmod 700 "$state_home"
tmp_home="$(mktemp -d "$state_home/codex-login.XXXXXXXX")"
cleanup() {
  # Only delete the directory this script just created.
  if [[ -n "${tmp_home:-}" && "$tmp_home" == "$state_home"/codex-login.* ]]; then
    rm -rf -- "$tmp_home"
  fi
}
trap cleanup EXIT
chmod 700 "$tmp_home"
printf 'cli_auth_credentials_store = "file"\n' > "$tmp_home/config.toml"

echo "Starting a fresh, isolated Codex device-code sign-in."
echo "Use the printed URL/code on your Mac, with the explicitly allowed account."
CODEX_HOME="$tmp_home" npx --yes "@openai/codex@$CODEX_CLI_VERSION" login --device-auth
CODEX_HOME="$tmp_home" npx --yes "@openai/codex@$CODEX_CLI_VERSION" login status
if [[ ! -s "$tmp_home/auth.json" ]]; then
  echo "Codex login did not create a file-backed auth.json; nothing transferred." >&2
  exit 1
fi

echo "Copying the freshly authorized session directly into the Hindsight PVC."
# Transfer via kubectl stdin; do not print or log the credential file.
# Reject an existing target rather than overwriting another session.
kubectl -n "$NAMESPACE" exec -i deploy/hindsight-api -- sh -c '
  set -eu
  umask 077
  d=/home/hindsight/.hindsight/chatgpt/private/codex
  test -d "$d" && test -w "$d"
  test ! -e "$d/auth.json"
  test ! -e "$d/.auth.json.pending"
  cat > "$d/.auth.json.pending"
  chmod 600 "$d/.auth.json.pending"
  test -s "$d/.auth.json.pending"
  mv "$d/.auth.json.pending" "$d/auth.json"
  test -r "$d/auth.json"
  echo "Isolated Hindsight Codex credential installed (content not displayed)."
' < "$tmp_home/auth.json"

echo "Success: the credentials are stored only in the persistent Hindsight home."
echo "The isolated temporary login directory will now be deleted."
echo "Codex is NOT active in Hindsight until the provider is separately enabled."
