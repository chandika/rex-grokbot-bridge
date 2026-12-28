#!/bin/sh
# First install from this checkout. Stop before installing if prerequisites are missing.
set -eu
cd "$(dirname "$0")/.."
umask 077
node -e 'if (Number(process.versions.node.split(".")[0]) < 22) throw Error("Node 22+ required")'
rex api call server.version >/dev/null
launchctl print "gui/$(id -u)" >/dev/null || {
  echo "Run this in Terminal in your logged-in macOS desktop session." >&2
  exit 1
}
tailscale status --json | node -e '
  let state;
  try { state = JSON.parse(require("node:fs").readFileSync(0, "utf8")); } catch {}
  if (state?.BackendState !== "Running" || !state.Self?.DNSName) {
    console.error("Open Tailscale, sign in and check MagicDNS before continuing.");
    process.exit(1);
  }'
if command -v rex-grokbot >/dev/null 2>&1 || [ -e "$HOME/.config/rex-grokbot-bridge" ]; then
  echo "Existing bridge found. This helper is for a first install only." >&2
  exit 1
fi
if [ "${1:-}" != "--resume" ]; then
  npm audit --omit=dev
  if [ "${1:-}" = "--check" ]; then exit 0; fi
  npm ci --ignore-scripts --no-audit
  npm run typecheck
  npm run build
  npm test
fi
serve_port=$(node --input-type=module <<'JS'
import { makeCtx } from "./dist/context.js";
import { firstFreeServePort } from "./dist/tailscale.js";
try {
  console.log(await firstFreeServePort(makeCtx().tailscale));
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
JS
)
echo "Using Tailscale HTTPS port $serve_port. Existing mappings will be left alone."
npm link --offline --ignore-scripts --no-audit
./dist/cli/rex-grokbot.js config set servePort "$serve_port"
./dist/cli/rex-grokbot.js setup --mode shared --no-skills
./dist/cli/rex-grokbot.js doctor
./dist/cli/rex-grokbot.js url
