#!/usr/bin/env bash
# PhoneGuard installer — Termux on Android, or any Linux box.
# Downloads guard.sh, puts it in ~/.phoneguard, and adds a `guard` command
# to your shell so you can run it any time by typing one word.
#
#   curl -fsSL https://raw.githubusercontent.com/Alambrator100k/PhoneGuard/main/install.sh | bash
#
# After this, in a new Termux session:
#   guard            full scan
#   guard quick      fast scan
#   guard vt         also check APK hashes on VirusTotal
#
# Set PG_NO_PYTHON=1 before running to skip the python install.

set -u

RAW="${PG_RAW_BASE:-https://raw.githubusercontent.com/Alambrator100k/PhoneGuard/main}"
DEST="${HOME:-/data/data/com.termux/files/home}/.phoneguard"

say() { printf '%s\n' "$*"; }

say "PhoneGuard installer"
say "  target: $DEST/guard.sh"

mkdir -p "$DEST" || { say "cannot create $DEST"; exit 1; }

if command -v curl >/dev/null 2>&1; then
  curl -fsSL -o "$DEST/guard.sh" "$RAW/guard.sh" || { say "download failed (curl)"; exit 1; }
elif command -v wget >/dev/null 2>&1; then
  wget -q -O "$DEST/guard.sh" "$RAW/guard.sh" || { say "download failed (wget)"; exit 1; }
else
  say "no curl and no wget — run: pkg install curl"
  exit 1
fi

chmod +x "$DEST/guard.sh"
SIZE=$(wc -c < "$DEST/guard.sh" 2>/dev/null | tr -d ' ')
say "  downloaded: ${SIZE:-?} bytes"

add_guard() { # rc file
  f="$1"
  [ -e "$f" ] || : > "$f"
  if grep -q 'phoneguard-launcher' "$f" 2>/dev/null; then
    say "  launcher already in $(basename "$f")"
    return 0
  fi
  {
    printf '\n# phoneguard-launcher\nguard() { bash "%s/guard.sh" "$@"; }\n' "$DEST"
  } >> "$f" && say "  added 'guard' to $(basename "$f")"
}

add_guard "${HOME:-/root}/.bashrc"
[ -f "${HOME:-/root}/.zshrc" ] && add_guard "${HOME:-/root}/.zshrc"

if ! command -v python3 >/dev/null 2>&1 && [ "${PG_NO_PYTHON:-0}" != "1" ]; then
  if command -v pkg >/dev/null 2>&1; then
    say "  installing python (needed for VirusTotal hash checks)..."
    if pkg install -y python >/dev/null 2>&1; then
      say "  python installed"
    else
      say "  python install failed — hash checks on VirusTotal will say unavailable until you run: pkg install python"
    fi
  else
    say "  python3 not found — VirusTotal hash checks will say unavailable"
  fi
fi

say ""
say "Done. Now open a new Termux session (or run: source ~/.bashrc), then type:"
say "  guard"
say ""
say "  guard quick   fast scan"
say "  guard vt      also check APK hashes on VirusTotal"
say "  guard --help  all options"
