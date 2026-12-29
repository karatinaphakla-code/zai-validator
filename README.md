# zai-validator

Single-file interactive tool (`a.mjs`) that checks Z.ai accounts (`email:password`) and
sorts them into `valid.txt`, `invalid.txt`, `blocked.txt`, `other.txt`.

- Node 22+ (built-in `fetch` / `WebSocket`), no npm packages.
- Drives an already-running Chrome/Chromium over remote debugging (`127.0.0.1:9222`).
- Windows, macOS and Linux.

## Quick start on InstaBox (one command)

Create a sandbox on the default **`agent-browser`** template (it ships Node 22, Chromium,
Xvfb and xdotool). Then in the box terminal / exec run:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/karatinaphakla-code/zai-validator/refs/heads/main/start.sh)
```

or, if your shell does not support `<(...)`:

```bash
curl -fsSL https://raw.githubusercontent.com/karatinaphakla-code/zai-validator/refs/heads/main/start.sh | bash
```

The script:

1. downloads/updates `a.mjs` into `~/zai-validator/` (and updates itself from this repo each run);
2. reuses a Chromium already listening on `127.0.0.1:9222`, otherwise starts one with a private profile;
3. uses `$DISPLAY` if present, otherwise starts a private `Xvfb` display;
4. launches the interactive tool.

Everything it produces stays in `~/zai-validator/`:
`valid.txt`, `invalid.txt`, `blocked.txt`, `other.txt`, `accounts.txt`, `logs/`, `chrome-profile/`.

You do not need to open the InstaBox desktop for this — it works on a fresh box with no
desktop running. (If you do have the desktop open, it simply reuses its display/browser
when they are already on port 9222.)

Useful overrides: `WORK=/some/dir`, `CDP_PORT=9223`, `CHROME_BIN=/path/to/chromium`.

## Menu

```
[1] Validate accounts          paste email:password lines, blank line to start
[2] Paste accounts -> accounts.txt   bulk paste: one per line or space/comma separated,
                               duplicates skipped, appended to accounts.txt
[3] Show valid.txt
[4] Show all lists
[0] Exit
```

- `[1]` with an empty paste uses the saved `accounts.txt` (saved via `[2]` or written by hand).
- `[2]` accepts bulk-pasted text even if newlines get lost (it extracts every `email:password` pair).
- Results: valid accounts go to `valid.txt` (plain `email:password`), everything else is
  logged with its status.

## Windows quick start

```powershell
powershell -ExecutionPolicy Bypass -File .\start.ps1
```

or run `node a.mjs` yourself against any Chrome started with a debugging port:

```powershell
& "$env:ProgramFiles\Google\Chrome\Application\chrome.exe" --remote-debugging-port=9222 --user-data-dir="$env:USERPROFILE\chrome-debug" --no-first-run --no-default-browser-check about:blank
node a.mjs
```

The browser must run with `--remote-debugging-port=9222` and a **non-default**
`--user-data-dir` (Chrome refuses remote debugging on the default profile).

## macOS / Linux manually

```bash
# Linux (headless server)
Xvfb :99 -screen 0 1280x900x24 & export DISPLAY=:99
chromium --no-sandbox --remote-debugging-port=9222 --user-data-dir="$HOME/chrome-debug" --no-first-run about:blank &
node a.mjs
```

## Files written

| file | contents |
|---|---|
| `valid.txt` | `email:password` for confirmed logins |
| `invalid.txt` | `email:password INVALID_CREDENTIALS` |
| `blocked.txt` | `email:password USER_BLOCKED ...` |
| `other.txt` | `email:password <reason>` (captcha timeout, page error, etc.) |
| `accounts.txt` | saved account list used by menu `[1]` |

## Notes

- One instance per machine (guarded by a lock file in the OS temp directory).
- Only one tab is used; the tool opens/closes its own tab per batch.
- Captcha attempts retry automatically (new image after each failed drag; up to 40 drags per account).
- The captcha pass rate depends heavily on the sandbox/network IP; a clean InstaBox IP works far
  better than flagged ones.
