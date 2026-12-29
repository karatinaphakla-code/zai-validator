#!/usr/bin/env bash
# Z.ai account login validator — one-command launcher for InstaBox / Linux.
#
#   bash <(curl -fsSL https://raw.githubusercontent.com/karatinaphakla-code/zai-validator/refs/heads/main/start.sh)
#
# or (works even without process substitution, e.g. inside `sh -c`):
#   curl -fsSL https://raw.githubusercontent.com/karatinaphakla-code/zai-validator/refs/heads/main/start.sh | bash
#
# What it does:
#   1. downloads/updates a.mjs into ~/zai-validator/
#   2. makes sure Chromium is serving CDP on 127.0.0.1:9222 (reuses one if already up)
#   3. makes sure there is an X display (starts a private Xvfb if needed)
#   4. opens the interactive tool; results are saved in ~/zai-validator/
set -u

REPO_RAW="${REPO_RAW:-https://raw.githubusercontent.com/karatinaphakla-code/zai-validator/refs/heads/main}"
WORK="${WORK:-$HOME/zai-validator}"
CDP_PORT="${CDP_PORT:-9222}"
CDP="http://127.0.0.1:${CDP_PORT}"
CHROME_PROFILE="${CHROME_PROFILE:-$WORK/chrome-profile}"
LOG_DIR="${LOG_DIR:-$WORK/logs}"

mkdir -p "$WORK" "$LOG_DIR" || exit 1
cd "$WORK" || exit 1

say() { printf '\033[1;32m[start]\033[0m %s\n' "$*"; }
err() { printf '\033[1;31m[start]\033[0m %s\n' "$*" >&2; }

# 1. Node
if ! command -v node >/dev/null 2>&1; then
  err "node not found — create the InstaBox sandbox with the 'agent-browser' template (ships Node 22+)"
  exit 1
fi

# 2. Latest tool from GitHub
say "downloading latest a.mjs ..."
TMP_TOOL="$WORK/a.new.mjs" # keep .mjs extension so `node --check` parses it as an ES module
if ! curl -fsSL --max-time 30 "$REPO_RAW/a.mjs?ts=$(date +%s)" -o "$TMP_TOOL"; then
  err "download failed: $REPO_RAW/a.mjs"
  exit 1
fi
if ! node --check "$TMP_TOOL" 2>/dev/null; then
  rm -f "$TMP_TOOL"
  err "downloaded a.mjs failed syntax check"
  exit 1
fi
mv "$TMP_TOOL" "$WORK/a.mjs"

# 3. Chromium with remote debugging on CDP_PORT
cdp_up() { curl -fsS --max-time 2 "$CDP/json/version" >/dev/null 2>&1; }

if cdp_up; then
  say "reusing Chromium already listening on port $CDP_PORT"
else
  CHROME_BIN="${CHROME_BIN:-}"
  if [ -z "$CHROME_BIN" ]; then
    for c in chromium chromium-browser google-chrome google-chrome-stable; do
      if command -v "$c" >/dev/null 2>&1; then CHROME_BIN="$(command -v "$c")"; break; fi
    done
  fi
  if [ -z "$CHROME_BIN" ]; then
    err "no Chromium/Chrome found — create the InstaBox sandbox with the 'agent-browser' template"
    exit 1
  fi

  # X display: reuse $DISPLAY if its socket exists, otherwise start a private Xvfb
  DISP_OK=0
  if [ -n "${DISPLAY:-}" ]; then
    case "$DISPLAY" in
      :*) [ -S "/tmp/.X11-unix/X${DISPLAY#:}" ] && DISP_OK=1 ;;
    esac
  fi
  if [ "$DISP_OK" = 1 ]; then
    say "using existing display $DISPLAY"
  else
    if ! command -v Xvfb >/dev/null 2>&1; then
      err "no DISPLAY and Xvfb is not installed — create the InstaBox sandbox with the 'agent-browser' template"
      exit 1
    fi
    n=99
    while [ -e "/tmp/.X11-unix/X$n" ] || [ -e "/tmp/.X$n-lock" ]; do n=$((n + 1)); done
    nohup Xvfb ":$n" -screen 0 1280x900x24 -nolisten tcp >"$LOG_DIR/xvfb.log" 2>&1 &
    for _ in $(seq 1 50); do [ -S "/tmp/.X11-unix/X$n" ] && break; sleep 0.1; done
    if [ ! -S "/tmp/.X11-unix/X$n" ]; then
      err "Xvfb failed to start (see $LOG_DIR/xvfb.log)"
      exit 1
    fi
    export DISPLAY=":$n"
    say "started virtual display $DISPLAY"
  fi

  say "starting Chromium with remote debugging on port $CDP_PORT ..."
  nohup "$CHROME_BIN" \
    --no-sandbox --disable-gpu --disable-dev-shm-usage \
    --disable-features=PasswordLeakDetection \
    --remote-debugging-port="$CDP_PORT" \
    --user-data-dir="$CHROME_PROFILE" \
    --no-first-run --no-default-browser-check \
    --window-size=1280,860 --window-position=0,0 \
    --password-store=basic \
    about:blank >"$LOG_DIR/chrome.log" 2>&1 &
  for _ in $(seq 1 80); do cdp_up && break; sleep 0.25; done
  if ! cdp_up; then
    err "Chromium did not open CDP on port $CDP_PORT (see $LOG_DIR/chrome.log)"
    exit 1
  fi
  say "Chromium ready"
fi

# 4. Run the interactive tool.
# If the script was piped in from curl (stdin is not a terminal) but a terminal is
# available, hand the terminal to node so the menu stays interactive.
say "work dir: $WORK   (valid.txt / invalid.txt / blocked.txt / other.txt are written here)"
if [ ! -t 0 ] && (exec </dev/tty) 2>/dev/null; then
  exec node "$WORK/a.mjs" < /dev/tty
else
  exec node "$WORK/a.mjs"
fi
