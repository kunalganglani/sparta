# sparta: zsh setup. ~/.zshrc loads this file (slay adds the lines).
# Safe to load more than once. API keys go in ~/.secrets, never in here.

# Homebrew on PATH, unless ~/.zprofile already did it (Apple Silicon or Intel).
if ! command -v brew >/dev/null 2>&1; then
  for _sparta_brew in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -x "$_sparta_brew" ]; then eval "$("$_sparta_brew" shellenv)"; break; fi
  done
  unset _sparta_brew
fi

# Secrets: API keys and tokens, private to this Mac (template: secrets.example).
if [ -f "$HOME/.secrets" ]; then . "$HOME/.secrets"; fi

# Node via nvm (from Homebrew). Loaded once, even if this file is loaded twice.
export NVM_DIR="$HOME/.nvm"
if ! type nvm >/dev/null 2>&1 && [ -s "${HOMEBREW_PREFIX:-/opt/homebrew}/opt/nvm/nvm.sh" ]; then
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
if [ -f "$_sparta_gcloud/path.zsh.inc" ]; then . "$_sparta_gcloud/path.zsh.inc"; fi

if [[ -o interactive ]]; then
  if [ -f "$_sparta_gcloud/completion.zsh.inc" ]; then . "$_sparta_gcloud/completion.zsh.inc"; fi

  # Order matters: atuin comes after fzf, so Ctrl-R is atuin's.
  command -v fzf >/dev/null && source <(fzf --zsh)                          # Ctrl-T files, Alt-C folders
  command -v zoxide >/dev/null && eval "$(zoxide init zsh)"                  # z <folder>
  command -v atuin >/dev/null && eval "$(atuin init zsh --disable-up-arrow)" # Ctrl-R history search
  command -v starship >/dev/null && eval "$(starship init zsh)"             # prompt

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
fi
unset _sparta_gcloud
