#!/usr/bin/env bash
set -euo pipefail

rex_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

# Only adopt identical copies. Rex stores other local state alongside its files.
link_rex_file() {
  local src="$1" dest="$2"
  if [[ ! -f "$src" ]]; then
    printf 'Missing Rex config %s\n' "$src" >&2
    return 1
  fi
  if [[ "$dest" -ef "$src" ]]; then
    return
  fi
  if [[ -L "$dest" || -e "$dest" ]]; then
    if [[ -L "$dest" || ! -f "$dest" ]] || ! cmp -s "$src" "$dest"; then
      printf 'Keeping existing %s. Compare with %s before linking.\n' "$dest" "$src" >&2
      return
    fi
  fi
  mkdir -p "$(dirname "$dest")"
  ln -sf "$src" "$dest"
  printf 'Linked %s → %s\n' "$dest" "$src"
}

if command -v rex >/dev/null 2>&1; then
  rex config check "$rex_dir/init.lua" >/dev/null
fi

link_rex_file "$rex_dir/init.lua" "${REX_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/rex/init.lua}"
if [[ "$(uname -s)" == Darwin ]]; then
  link_rex_file "$rex_dir/macos/shortcuts.json" \
    "$HOME/Library/Application Support/com.superlogical.rex/Shortcuts/shortcuts.json"
fi
