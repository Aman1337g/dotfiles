# ==========================================
# ~/.profile - Environment & Paths
# ==========================================

# AWS credential paths: only set on WSL where the Windows filesystem is mounted.
# On native Linux / macOS these default to ~/.aws/* which is correct.
# Derived dynamically (no hardcoded Windows username) — if it can't be resolved,
# falls back to leaving these unset so AWS CLI uses its own ~/.aws/* default.
if [[ -z "${AWS_SHARED_CREDENTIALS_FILE:-}" && -r /proc/version && "$(< /proc/version)" == *[Mm]icrosoft* ]]; then
  # Asking Windows (cmd.exe) is slow and this runs for every login shell, so the answer is cached.
  _win_userprofile=""
  _win_cache="${XDG_CACHE_HOME:-$HOME/.cache}/win-userprofile"
  [ -r "$_win_cache" ] && _win_userprofile="$(<"$_win_cache")"
  if [ ! -d "$_win_userprofile" ] && command -v wslpath >/dev/null 2>&1; then
    _win_userprofile_raw="$(cmd.exe /c "echo %USERPROFILE%" 2>/dev/null | tr -d '\r')"
    _win_userprofile=""
    [ -n "$_win_userprofile_raw" ] && _win_userprofile="$(wslpath "$_win_userprofile_raw" 2>/dev/null)"
    if [ -d "$_win_userprofile" ]; then
      mkdir -p "${_win_cache%/*}" 2>/dev/null && printf '%s\n' "$_win_userprofile" >"$_win_cache" 2>/dev/null
    fi
  fi

  if [ -n "$_win_userprofile" ] && [ -d "$_win_userprofile/.aws" ]; then
    export AWS_SHARED_CREDENTIALS_FILE="$_win_userprofile/.aws/credentials"
    export AWS_CONFIG_FILE="$_win_userprofile/.aws/config"
  fi

  unset _win_userprofile _win_userprofile_raw _win_cache
fi

# --- Idempotent Path Appender ---
_append_path() {
  case ":$PATH:" in
  *":$1:"*) ;; # Already in PATH
  *) [ -d "$1" ] && export PATH="$1:$PATH" ;;
  esac
}

# --- XDG Base Directories ---
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_STATE_HOME="$HOME/.local/state"
export XDG_CACHE_HOME="$HOME/.cache"

# --- Core Variables ---
# Only upgrade a missing/plain TERM; kitty (xterm-kitty) and tmux (tmux-256color) set better ones.
case "${TERM:-}" in
'' | xterm) export TERM="xterm-256color" ;;
esac
export GTK_A11Y=none
export GTK_THEME="Nordic-darker"

# --- Build PATH Dynamically (DO THIS FIRST) ---
_append_path "$HOME/bin"
_append_path "$HOME/.local/bin"
_append_path "$HOME/scripts"
_append_path "/opt/nvim-linux64/bin"
_append_path "$HOME/.cargo/bin"
_append_path "$HOME/.local/share/mise/shims"
_append_path "$HOME/AppData/Local/mise/shims"

# --- Language Toolchains ---
export PYENV_ROOT="$HOME/.pyenv"
_append_path "$PYENV_ROOT/bin"

# --- Smart Editor Detection (Now PATH-Aware) ---
# 1. Main System Editor (Prefers Neovim)
if command -v nvim >/dev/null 2>&1; then
  export EDITOR="nvim"
elif command -v vim >/dev/null 2>&1; then
  export EDITOR="vim"
elif command -v vi >/dev/null 2>&1; then
  export EDITOR="vi"
elif command -v nano >/dev/null 2>&1; then
  export EDITOR="nano"
else
  export EDITOR="ed" # Ultimate POSIX fallback
fi
export VISUAL="$EDITOR"

# 2. Git Editor Override (Prefers classic Vim for quick commits)
if command -v vim >/dev/null 2>&1; then
  export GIT_EDITOR="vim"
elif command -v nvim >/dev/null 2>&1; then
  export GIT_EDITOR="nvim"
elif command -v nano >/dev/null 2>&1; then
  export GIT_EDITOR="nano"
else
  export GIT_EDITOR="vi" # The ultimate POSIX safety net
fi

# --- Cleanup ---
unset -f _append_path

# --- Load Bashrc if interactive ---
# (Ensures aliases and prompt load for login shells). Skipped when .bashrc itself sourced this file:
# it is already running, and sourcing it back made the whole of .bashrc run twice.
if [ -n "$BASH_VERSION" ] && [ -z "${_BASHRC_SOURCING_PROFILE:-}" ] && [ -f "$HOME/.bashrc" ]; then
  export PROFILE_LOADED=1
  . "$HOME/.bashrc"
fi

if [ -f "$HOME/.local/bin/env" ]; then
  . "$HOME/.local/bin/env"
fi
