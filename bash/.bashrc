# Safely load .profile variables ONLY once to prevent infinite PATH growth
if [ -z "$PROFILE_LOADED" ] && [ -f "$HOME/.profile" ]; then
  export PROFILE_LOADED=1
  _BASHRC_SOURCING_PROFILE=1 # .profile ends by sourcing this file; this tells it not to
  source "$HOME/.profile"
  unset _BASHRC_SOURCING_PROFILE
fi

# ── Startup profiler (set BASH_PROFILE=1 in env to enable) ──────────────────
# BASH_PROFILE=1 bash -i -c exit
# Guard: only fork `date` when actually profiling, not on every startup
[[ -n "$BASH_PROFILE" ]] && {
  _S0=$(date +%s%3N)
  _S_LAST=$_S0
}
_bench() {
  if [[ -n "$BASH_PROFILE" ]]; then
    local now delta total
    now=$(date +%s%3N)
    delta=$((now - _S_LAST))
    total=$((now - _S0))
    printf '[startup] %-18s +%4dms  total=%4dms\n' "$1" "$delta" "$total" >&2
    _S_LAST=$now
  fi
}

# ==========================================
# ~/.bashrc - Interactive Shell
# ==========================================

# CI/CD Guard: Exit immediately if not running interactively
[[ $- != *i* ]] && return

# --- Yazi Integration (POSIX safe mktemp wrapper) ---
z() {
  local tmp cwd
  tmp="$(mktemp -t yazi-cwd.XXXXXX)" || return 1
  yazi "$@" --cwd-file="$tmp"
  if cwd="$(cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
    cd -- "$cwd" || return 1
  fi
  rm -f -- "$tmp"
}

# ── Container/CI Minimalist Mode ────────────────────────────────────────────
# Set CONTAINER_ENV=1 in CI or lightweight containers for instant startup:
# skips all styling, prompt engines, and non-essential aliases.
if [[ -n "${CONTAINER_ENV:-}" ]]; then
  [[ -f "$HOME/.bash_aliases" ]] && . "$HOME/.bash_aliases"
  export PS1='\u@\h:\w\$ '
  return
fi

# Source global definitions
[ -f /etc/bashrc ] && . /etc/bashrc

# Enable programmable completions
for completion in /usr/share/bash-completion/bash_completion /etc/bash_completion; do
  [ -f "$completion" ] && . "$completion" && break
done

# ==========================================
# 1. Shell Options & History
# ==========================================
export HISTCONTROL=ignoreboth:erasedups
export HISTSIZE=10000
export HISTFILESIZE=50000
shopt -s histappend checkwinsize cdspell extglob
PROMPT_COMMAND='history -a'

set -o vi
bind "set bell-style none"

# Safely bind custom scripts
[ -f "$HOME/scripts/motivation" ] && bind '"\em":"'$HOME'/scripts/motivation\n"'
[ -f "$HOME/scripts/define" ] && bind '"\ee":"'$HOME'/scripts/define\n"'

# ==========================================
# 2. SSH Agent (Universal Env-File Pattern)
# ==========================================
export SSH_ENV="$HOME/.ssh/agent.env"

# 🛑 Prevent collision with Windows Native OpenSSH in Git Bash
_AGENT_BIN="ssh-agent"
_ADD_BIN="ssh-add"
if [[ "$OSTYPE" == "msys" || "$OSTYPE" == "cygwin" ]]; then
  _AGENT_BIN="/usr/bin/ssh-agent"
  _ADD_BIN="/usr/bin/ssh-add"
fi

_ssh_load_keys() {
  # Load keys silently (id_work is the older name of id_ed25519_work, which git/.ssh/config uses)
  local key
  for key in ~/.ssh/id_ed25519 ~/.ssh/id_ed25519_work ~/.ssh/id_work ~/.ssh/id_ed25519_amandev; do
    [ -f "$key" ] && "$_ADD_BIN" "$key" >/dev/null 2>&1
  done
}

_start_agent() {
  # Start agent, strip the echo commands, and save to a file
  "$_AGENT_BIN" -s | sed 's/^echo/#echo/' >"$SSH_ENV"
  chmod 600 "$SSH_ENV"
  . "$SSH_ENV" >/dev/null
  _ssh_load_keys
}

# If the env file exists, source it to get the socket paths
if [ -f "$SSH_ENV" ]; then
  . "$SSH_ENV" >/dev/null

  # Guard: skip the slow ssh-add probe entirely if the socket file is gone.
  # After a WSL restart /tmp is wiped, leaving a stale path in agent.env.
  # Calling ssh-add against a missing socket causes a ~10 s TCP timeout.
  if [ -z "$SSH_AUTH_SOCK" ] || [ ! -S "$SSH_AUTH_SOCK" ]; then
    _start_agent
  else
    # ssh-add -l exits 0 (keys loaded), 1 (agent alive but empty) or 2 (cannot reach the agent).
    # Only 2 needs a new agent; with 1 just load keys, else every new shell on a machine
    # without key files would start (and leak) another ssh-agent.
    "$_ADD_BIN" -l >/dev/null 2>&1
    case $? in
    0) ;;
    1) _ssh_load_keys ;;
    *) _start_agent ;;
    esac
  fi
else
  _start_agent
fi
_bench "ssh-agent"

# ==========================================
# 3. Tool Initialization & Wrappers
# ==========================================

# --- NVM Lazy Load (Git Bash Safe) ---
detect_nvm() {
  for nvm_candidate in "$HOME/.nvm" "${XDG_CONFIG_HOME:-$HOME/.config}/nvm"; do
    [ -d "$nvm_candidate" ] && {
      export NVM_DIR="$nvm_candidate"
      return 0
    }
  done
  return 1
}

nvm_init() {
  # 1. Use unalias instead of unset -f to cleanly remove the tripwires
  unalias nvm node npm npx 2>/dev/null
  [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
  [ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"
}

if detect_nvm; then
  # 2. nvm is a shell function, so we drop 'command' here
  alias nvm='nvm_init; nvm'

  # node, npm, and npx are real binaries, so 'command' is perfect
  alias node='nvm_init; command node'
  alias npm='nvm_init; command npm'
  alias npx='nvm_init; command npx'
fi

_bench "nvm setup"

# --- FZF Keybindings (Cross-Platform & Windows Safe) ---
if command -v fzf >/dev/null 2>&1; then
  # 1. Check for our universal downloaded copy first (Fixes Git Bash / Mise)
  if [ -f "$HOME/.fzf-key-bindings.bash" ]; then
    source "$HOME/.fzf-key-bindings.bash"
  # 2. Arch/Void etc.
  elif [ -f /usr/share/fzf/key-bindings.bash ]; then
    source /usr/share/fzf/key-bindings.bash
  # 3. Debian/Ubuntu apt location
  elif [ -f /usr/share/doc/fzf/examples/key-bindings.bash ]; then
    source /usr/share/doc/fzf/examples/key-bindings.bash
  # 4. Homebrew location (ARM Mac)
  elif [ -f /opt/homebrew/opt/fzf/shell/key-bindings.bash ]; then
    source /opt/homebrew/opt/fzf/shell/key-bindings.bash
  # 5. Homebrew location (Intel Mac)
  elif [ -f /usr/local/opt/fzf/shell/key-bindings.bash ]; then
    source /usr/local/opt/fzf/shell/key-bindings.bash
  # 6. Standard git clone fallback
  elif [ -f ~/.fzf.bash ]; then
    source ~/.fzf.bash
  fi
fi

# --- Mise Integration (Dynamically manages toolchains) ---
if command -v mise >/dev/null 2>&1 || [ -f "$HOME/.local/bin/mise.exe" ]; then
  # 1. Precise Environment Detection
  if [ -n "${TERMUX_VERSION:-}" ]; then
    export MISE_ENV="termux"
  elif [ -f /.dockerenv ] || [ -f /run/.containerenv ]; then
    export MISE_ENV="container"
  elif [[ -r /proc/version && "$(</proc/version)" == *[Mm]icrosoft* ]]; then
    export MISE_ENV="linux" # Treat WSL exactly like native Linux
  elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
    export MISE_ENV="linux"
  elif [[ "$OSTYPE" == "darwin"* ]]; then
    export MISE_ENV="mac"
  elif [[ "$OSTYPE" == "msys" || "$OSTYPE" == "cygwin" ]]; then
    export MISE_ENV="windows"
  fi

  # 2. Activate or Shim Map
  if [[ "$OSTYPE" == "msys" || "$OSTYPE" == "cygwin" ]]; then
    # Native Windows mise.exe uses semicolons, which breaks Git Bash.
    # We bypass 'activate' and manually inject both possible Windows shim locations.
    export PATH="$HOME/AppData/Local/mise/shims:$HOME/.local/share/mise/shims:$PATH"
  else
    # Lazy-load mise: add shims to PATH immediately (tools usable at once),
    # but defer the expensive 'mise activate bash' until first cd or mise call.
    # Fixes ~35 s WSL startup caused by mise scanning the filesystem on activate.
    export PATH="$HOME/.local/share/mise/shims:$PATH"
    _mise_lazy_activate() {
      unset -f _mise_lazy_activate
      # Drop `cd` only when it is our wrapper below; with zoxide it is zoxide's function and must stay.
      if [[ -n "${_mise_cd_wrapped:-}" ]]; then
        unset -f cd
        unset _mise_cd_wrapped
      fi
      unalias mise 2>/dev/null
      eval "$(command mise activate bash)"
    }
    alias mise='_mise_lazy_activate; command mise'
    # Without zoxide, activate on the first cd. With zoxide, which defines its own `cd` later in this
    # file, a wrapper here would just be overwritten, so only the first `mise` call activates.
    if ! command -v zoxide >/dev/null 2>&1; then
      _mise_cd_wrapped=1
      cd() {
        _mise_lazy_activate
        builtin cd "$@"
      }
    fi
  fi
fi
_bench "mise activate"

# ==========================================
# 4. Aliases (Must be loaded BEFORE Zoxide)
# ==========================================
[ -f "$HOME/.bash_aliases" ] && . "$HOME/.bash_aliases"
_bench "bash_aliases"

# ==========================================
# ⚡ TOOL INITIALIZATION (Cross-platform clean)
# ==========================================

# Detect Windows (Git Bash / MSYS / Cygwin)
if [[ "$OSTYPE" == msys* || "$OSTYPE" == cygwin* ]]; then
  # 🪟 WINDOWS: ultra-fast native prompt (Git-Aware)

  # Ensure the native Git prompt script is loaded
  if [ -f /etc/profile.d/git-prompt.sh ]; then
    . /etc/profile.d/git-prompt.sh
  fi

  # Configure the native Git prompt indicators
  export GIT_PS1_SHOWDIRTYSTATE=1     # Shows '*' for unstaged, '+' for staged changes
  export GIT_PS1_SHOWUNTRACKEDFILES=1 # Shows '%' for untracked files
  export GIT_PS1_SHOWUPSTREAM="auto"  # Shows '<', '>', or '=' relative to remote

  # Construct a multi-line, colored prompt
  # Line 1: user@host: ~/current/dir (branch *%)
  # Line 2: $
  # Construct a multi-line, colored prompt AND preserve synchronous history
  PROMPT_COMMAND='history -a; __git_ps1 "\[\033[36m\]\u\[\033[0m\]@\[\033[32m\]\h: \[\033[33;1m\]\w" "\[\033[0m\]\n\$ "'

  # --- Zoxide ---
  if command -v zoxide >/dev/null 2>&1; then
    eval "$(zoxide init --cmd cd bash)"
  fi

else
  # 🐧 LINUX / WSL / MAC / TERMUX / CONTAINERS

  # --- Starship (fully deferred — zero startup AND zero first-prompt overhead) ---
  # Each mise shim invocation costs ~300ms on WSL. The init script triggers two:
  #   1. `starship --version`    → replaced with real-binary mtime check (pure syscall)
  #   2. `starship session-key`  → replaced with $BASHPID+$RANDOM   (bash builtin)
  # Cache is regenerated only when the real binary (not the shim) is newer.
  if command -v starship >/dev/null 2>&1; then
    export STARSHIP_CONFIG="$HOME/.config/starship.toml"
    _starship_deferred_init() {
      PROMPT_COMMAND="${PROMPT_COMMAND//_starship_deferred_init;/}"
      PROMPT_COMMAND="${PROMPT_COMMAND//_starship_deferred_init/}"
      unset -f _starship_deferred_init

      local _cache="$HOME/.cache/starship-init.bash"

      # Walk mise's installs dir to find the real binary (not the shim).
      # Glob + bash -nt operator = pure kernel stat calls, no subprocess at all.
      local _real_bin="" _f _inst_dir="$HOME/.local/share/mise/installs/starship"
      if [[ -d "$_inst_dir" ]]; then
        for _f in "$_inst_dir"/*/bin/starship; do
          [[ -x "$_f" ]] || continue
          [[ -z "$_real_bin" || "$_f" -nt "$_real_bin" ]] && _real_bin="$_f"
        done
      fi
      [[ -z "$_real_bin" ]] && _real_bin=$(command -v starship)

      # Regenerate only when cache is absent or starship was upgraded.
      if [[ ! -f "$_cache" ]] || [[ "$_real_bin" -nt "$_cache" ]]; then
        mkdir -p "$HOME/.cache"
        # Patch: make the session-key call conditional so our pre-set value wins, skipping the shim.
        # Piped through sed (not `sed -i`): BSD sed on macOS needs a suffix argument after -i.
        starship init bash | sed 's|^STARSHIP_SESSION_KEY=.*|STARSHIP_SESSION_KEY="${STARSHIP_SESSION_KEY:-$(starship session-key)}"|' >"$_cache"
        # A failed `starship init` must not leave an empty cache that is never regenerated.
        [[ -s "$_cache" ]] || rm -f -- "$_cache"
      fi
      [[ -f "$_cache" ]] || return 0 # starship init failed: plain prompt this time, retry next shell

      # Session key via bash builtins — no shim, no fork.
      # $BASHPID (unique per shell) + $RANDOM gives per-session uniqueness.
      export STARSHIP_SESSION_KEY="${BASHPID}${RANDOM}${RANDOM}${RANDOM}"
      source "$_cache"
      declare -f starship_precmd >/dev/null 2>&1 && starship_precmd
    }
    PROMPT_COMMAND="_starship_deferred_init;${PROMPT_COMMAND:+$PROMPT_COMMAND}"
  fi
  _bench "starship init"

  # --- Zoxide (cached init) ---
  if command -v zoxide >/dev/null 2>&1; then
    _zoxide_cache="$HOME/.cache/zoxide-init.bash"
    _zoxide_bin="$(command -v zoxide)"
    if [ ! -s "$_zoxide_cache" ] || [ "$_zoxide_bin" -nt "$_zoxide_cache" ]; then
      mkdir -p "$HOME/.cache"
      # A failed init (disk full, unwritable ~/.cache) must not leave an empty cache that is never regenerated.
      zoxide init --cmd cd bash >|"$_zoxide_cache" || rm -f -- "$_zoxide_cache"
    fi
    if [ -s "$_zoxide_cache" ]; then
      source "$_zoxide_cache"
      bind -x '"\C-f": cdi' 2>/dev/null
    fi
    unset _zoxide_cache _zoxide_bin
  fi
  _bench "zoxide init"
fi

unset -f _bench 2>/dev/null
unset _S0 _S_LAST 2>/dev/null

if [ -f "$HOME/.local/bin/env" ]; then
  . "$HOME/.local/bin/env"
fi
