#!/usr/bin/env bash
# Install a GitHub Actions self-hosted runner on this (always-on) Linux device
# and register it as a system service, so CI/CD runs here 24/7.
#
# Usage:
#   1. Get a registration token (valid ~1 hour):
#        GitHub → repo Settings → Actions → Runners → New self-hosted runner
#      (copy the value after --token), or with the gh CLI:
#        gh api -X POST repos/syahronirizki/syahronirizki/actions/runners/registration-token --jq .token
#   2. Run as a normal user with sudo rights (not as root):
#        RUNNER_TOKEN=<token> bash scripts/runner/setup-linux.sh
#
# Re-running is safe: an existing install in $RUNNER_DIR is replaced.

set -euo pipefail

REPO_URL="${REPO_URL:-https://github.com/syahronirizki/syahronirizki}"
RUNNER_DIR="${RUNNER_DIR:-$HOME/actions-runner}"
RUNNER_NAME="${RUNNER_NAME:-$(hostname)}"
RUNNER_LABELS="${RUNNER_LABELS:-always-on}"
RUNNER_TOKEN="${RUNNER_TOKEN:-${1:-}}"

die() { echo "error: $*" >&2; exit 1; }

[ "$(id -u)" -ne 0 ] || die "run as a normal user, not root (the runner refuses root)"
[ -n "$RUNNER_TOKEN" ] || die "set RUNNER_TOKEN (see the header of this script)"
for cmd in curl tar python3 git sudo; do
  command -v "$cmd" >/dev/null || die "missing '$cmd' — install it first"
done

case "$(uname -m)" in
  x86_64|amd64)  ARCH=x64 ;;
  aarch64|arm64) ARCH=arm64 ;;
  armv7l|armv6l) ARCH=arm ;;
  *) die "unsupported CPU: $(uname -m)" ;;
esac

VERSION="${RUNNER_VERSION:-$(curl -fsSL https://api.github.com/repos/actions/runner/releases/latest \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["tag_name"].lstrip("v"))')}"
TARBALL="actions-runner-linux-${ARCH}-${VERSION}.tar.gz"

echo "==> runner v${VERSION} (${ARCH}) → ${RUNNER_DIR}"

if [ -f "$RUNNER_DIR/svc.sh" ]; then
  echo "==> removing previous service"
  (cd "$RUNNER_DIR" && sudo ./svc.sh stop || true; sudo ./svc.sh uninstall || true)
fi
if [ -f "$RUNNER_DIR/.runner" ]; then
  (cd "$RUNNER_DIR" && ./config.sh remove --token "$RUNNER_TOKEN" || true)
fi

mkdir -p "$RUNNER_DIR"
cd "$RUNNER_DIR"
curl -fsSL -o "$TARBALL" "https://github.com/actions/runner/releases/download/v${VERSION}/${TARBALL}"
tar xzf "$TARBALL"
rm -f "$TARBALL"

# Runner's own OS dependencies (libicu etc.).
sudo ./bin/installdependencies.sh || echo "warn: could not auto-install dependencies; continuing"

./config.sh --unattended --replace \
  --url "$REPO_URL" \
  --token "$RUNNER_TOKEN" \
  --name "$RUNNER_NAME" \
  --labels "$RUNNER_LABELS" \
  --work _work

# Start on boot and restart if it crashes.
sudo ./svc.sh install "$(id -un)"
sudo ./svc.sh start
sudo ./svc.sh status || true

echo
echo "==> done. '${RUNNER_NAME}' should show as Idle under"
echo "    ${REPO_URL}/settings/actions/runners"
