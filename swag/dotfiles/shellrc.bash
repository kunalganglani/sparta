# shellcheck shell=bash
# sparta: bash setup. ~/.bashrc loads this file (slay adds the lines), and
# ~/.bash_profile loads ~/.bashrc, so login shells get it too.
# Safe to load more than once. API keys go in ~/.secrets, never in here.

# Homebrew on PATH (Apple Silicon or Intel).
if ! command -v brew >/dev/null 2>&1; then
  for _sparta_brew in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -x "$_sparta_brew" ]; then eval "$("$_sparta_brew" shellenv)"; break; fi
  done
  unset _sparta_brew
fi

# Secrets: API keys and tokens, private to this Mac (template: secrets.example).
# shellcheck source=/dev/null
if [ -f "$HOME/.secrets" ]; then . "$HOME/.secrets"; fi

# Node via nvm (from Homebrew). Loaded once, even if this file is loaded twice.
export NVM_DIR="$HOME/.nvm"
if ! type nvm >/dev/null 2>&1 && [ -s "${HOMEBREW_PREFIX:-/opt/homebrew}/opt/nvm/nvm.sh" ]; then
  # shellcheck source=/dev/null
  . "${HOMEBREW_PREFIX:-/opt/homebrew}/opt/nvm/nvm.sh"
fi

# mise is installed but deliberately NOT activated: it fights nvm over Node.
# Use it per command instead, e.g. `mise exec python@3.12 -- python`.

# PATH extras, each added once: pipx/uv tools, and psql (libpq is keg-only).
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) PATH="$PATH:$HOME/.local/bin" ;; esac
_sparta_libpq="${HOMEBREW_PREFIX:-/opt/homebrew}/opt/libpq/bin"
if [ -d "$_sparta_libpq" ]; then
  case ":$PATH:" in *":$_sparta_libpq:"*) ;; *) PATH="$_sparta_libpq:$PATH" ;; esac
fi
unset _sparta_libpq
export PATH

# Google Cloud SDK (gcloud-cli cask): PATH, plus completion in interactive shells.
_sparta_gcloud="${HOMEBREW_PREFIX:-/opt/homebrew}/share/google-cloud-sdk"
# shellcheck source=/dev/null
if [ -f "$_sparta_gcloud/path.bash.inc" ]; then . "$_sparta_gcloud/path.bash.inc"; fi

case $- in *i*)
  # shellcheck source=/dev/null
  if [ -f "$_sparta_gcloud/completion.bash.inc" ]; then . "$_sparta_gcloud/completion.bash.inc"; fi
  # shellcheck source=/dev/null
  if [ -s "${HOMEBREW_PREFIX:-/opt/homebrew}/opt/nvm/etc/bash_completion.d/nvm" ]; then
    . "${HOMEBREW_PREFIX:-/opt/homebrew}/opt/nvm/etc/bash_completion.d/nvm"
  fi

  # atuin is zsh-only here: in bash it needs bash-preexec or ble.sh first,
  # so fzf keeps Ctrl-R.
  command -v fzf >/dev/null && eval "$(fzf --bash)"                # Ctrl-R history, Ctrl-T files, Alt-C folders
  command -v starship >/dev/null && eval "$(starship init bash)"   # prompt

  command -v eza >/dev/null && alias ll='eza -la --git' lt='eza --tree --level=2'
  command -v lazygit >/dev/null && alias lg='lazygit'
  export BAT_THEME="ansi"   # also colours delta, git's pager

  # awake [3h | 45m | 600]: keep the Mac awake with caffeinate; no argument = until Ctrl-C.
  # Locking the screen is fine; closing the lid on battery still sleeps.
  awake() {
    local n unit
    if [ -z "${1:-}" ]; then caffeinate -dims; return; fi
    n=${1%[hms]}; unit=${1#"$n"}
    case "$n" in ''|*[!0-9]*) echo "usage: awake [3h | 45m | 600]  (no argument: until Ctrl-C)" >&2; return 1 ;; esac
    case "$unit" in h) n=$((n * 3600)) ;; m) n=$((n * 60)) ;; esac
    echo "Keeping the Mac awake for $1. Ctrl-C to stop."
    caffeinate -dims -t "$n"
  }

  # zoxide hooks the prompt, so it has to come last.
  if command -v zoxide >/dev/null; then eval "$(zoxide init bash)"; fi   # z <folder>
;; esac
unset _sparta_gcloud
