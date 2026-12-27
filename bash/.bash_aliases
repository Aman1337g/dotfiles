# ==========================================
# ~/.bash_aliases - Complete Toolkit
# ==========================================

# --- Helpers ---
_has() { command -v "$1" >/dev/null 2>&1; }

# ==========================================
# Core Overrides & Fallbacks
# ==========================================
if _has eza; then
  alias ls='eza -al --color=always --group-directories-first'
  alias la='eza -a --color=always --group-directories-first'
  alias lt='eza -aT --color=always --group-directories-first'
  alias l.='eza -a | grep "^\."'
  alias l..='eza -al --color=always --group-directories-first ../../'
  alias l...='eza -al --color=always --group-directories-first ../../../'
else
  alias ls='ls --color=auto'
  alias ll='ls -alF'
  alias la='ls -A'
fi

if _has batcat; then
  alias cat='batcat'
elif _has bat; then
  alias cat='bat'
fi

alias grep='grep --color=auto'
alias cp='cp -vi'
alias mv='mv -vi'
alias cpv='rsync -avh --info=progress2'

# ==========================================
# Navigation & Basics
# ==========================================
alias home='cd ~'
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias .....='cd ../../../..'
alias c='clear'
alias e='exit'
# Cross-platform open: macOS=open, Linux/WSL=xdg-open, Git Bash=explorer.exe
case "$OSTYPE" in
  darwin*)               alias o='open' ;;
  linux-android*)        alias o='termux-open' ;;
  msys*|cygwin*)         alias o='explorer.exe' ;;
  *)                     alias o='xdg-open' ;;
esac
md() { mkdir -p "$1" && cd "$1" || return 1; }

# ==========================================
# Config & Editors (Uses $EDITOR fallback)
# ==========================================
dotfiles() {
  local url="https://github.com/Aman1337g/dotfiles"

  if _has brave-browser; then
    brave-browser --profile-directory=Default "$url" >/dev/null 2>&1 & disown
  elif _has xdg-open; then
    xdg-open "$url" >/dev/null 2>&1 & disown
  elif _has open; then
    open "$url" >/dev/null 2>&1 & disown
  elif _has wslview; then
    wslview "$url" >/dev/null 2>&1 & disown
  elif _has powershell.exe; then
    powershell.exe -NoProfile -Command "Start-Process '$url'" >/dev/null 2>&1 & disown
  elif _has cmd.exe; then
    cmd.exe /C start "" "$url" >/dev/null 2>&1 & disown
  else
    echo "$url"
    return 1
  fi
}
alias bedit='$EDITOR ~/.bashrc'
alias aedit='$EDITOR ~/.bash_aliases'
alias pedit='$EDITOR ~/.profile'
alias gedit='$EDITOR ~/.gitconfig'
alias mint='source ~/.bashrc'
alias v='$EDITOR'
sv() { sudo -E $EDITOR "$@"; }

# ==========================================
# Package Management
# ==========================================
if _has apt; then
  alias uu='sudo apt update && sudo apt upgrade -y'
  alias ai='apt info'
  alias i='sudo apt install'
  alias purge='sudo apt purge'
  alias atrm='sudo apt autoremove -y'
  alias dp='apt rdepends --installed'
fi

# ==========================================
# Git Workflow (Aliases)
# ==========================================
alias s='git status'
alias a='git add'
alias au='git add -u'
alias a.='git add .'
alias br='git branch'
alias co='git checkout'
alias ci='git commit -m'
alias fetch='git fetch'
alias push='git push origin'
alias gd='git diff'
alias sw='git switch'
alias gl='git log --graph --oneline --decorate'
alias gla='git log --graph --oneline --decorate --all'
alias lg="git log --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit"
alias lga="git log --graph --all --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit"
alias lo='git log --oneline'
alias gll='git log --oneline -n 10'
alias amend='git commit --amend'
alias ane='git commit --amend --no-edit'
alias pcf='git push --force-with-lease'
alias clone='git clone'

# git-token [-h host] [-u username]  → view stored credential
# git-token-erase [-h host] [-u username]  → erase stored credential
_git_cred_input() {
  local host="github.com" user=""
  while [[ $# -gt 0 ]]; do
    case "$1" in -h|--host) host="$2"; shift 2 ;; -u|--user) user="$2"; shift 2 ;; esac
  done
  { printf "protocol=https\nhost=%s\n" "$host"; [ -n "$user" ] && printf "username=%s\n" "$user"; printf "\n"; }
}
git-token()       { _git_cred_input "$@" | git credential fill 2>/dev/null; }
git-token-erase() { _git_cred_input "$@" | git credential reject && echo "✓ Erased"; }

# ==========================================
# Git Workflow (Functions)
# ==========================================
_get_current_branch() {
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || {
    echo "❌ Not a git repo" >&2
    return 1
  }
  local branch
  branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null)
  [ "$branch" = "HEAD" ] && {
    echo "❌ Detached HEAD" >&2
    return 1
  }
  echo "$branch"
}

_get_ado_ticket() {
  local branch
  branch=$(_get_current_branch) || return 1
  if [[ "$branch" =~ (ADO-[0-9]+) ]]; then
    echo "${BASH_REMATCH[1]}"
  fi
}

dc() {
  set -f
  local ticket type msg body commit_format

  ticket=$(_get_ado_ticket) || {
    set +f
    return 1
  }

  if [ $# -gt 0 ]; then
    type="$1"
    shift
  else
    type="fix"
  fi

  # If exactly 2 arguments remain, treat them as "Subject" and "Body"
  if [ $# -eq 2 ]; then
    msg="$1"
    # Safely translate literal '\n' and '\t' into real Bash newlines and tabs
    body="${2//\\n/$'\n'}"
    body="${body//\\t/$'\t'}"
  else
    # Legacy behavior: combine all remaining words into the subject
    msg="${*:-dummy commit}"
    body=""
  fi

  if [ -n "$ticket" ]; then
    commit_format="${type}(${ticket}): ${msg}"
  else
    commit_format="${type}: ${msg}"
  fi

  # Git natively separates multiple -m flags with a blank line
  if [ -n "$body" ]; then
    git commit -m "$commit_format" -m "$body"
  else
    git commit -m "$commit_format"
  fi

  set +f
}

pc() {
  local branch
  branch=$(_get_current_branch) || return 1
  git push -u "${1:-origin}" "$branch"
}

pl() {
  local branch
  branch=$(_get_current_branch) || return 1
  git pull "${1:-origin}" "$branch"
}

# Delete local branches whose remote branch is gone. Squash-merged PRs never show up in
# `git branch --merged`, so that was no use here. Lists them and asks before deleting (-D).
gbc() {
  local gone cur ans b
  git fetch --prune --quiet || return 1
  cur="$(git branch --show-current)"
  gone="$(git for-each-ref --format='%(refname:short) %(upstream:track)' refs/heads |
    awk -v cur="$cur" '$2 == "[gone]" && $1 != cur && $1 !~ /^(main|master|develop)$/ {print $1}')"
  if [ -z "$gone" ]; then
    echo "Nothing to clean."
    return 0
  fi
  printf 'Local branches whose remote branch is gone:\n%s\n' "$gone"
  read -r -p "Delete them? [y/N] " ans
  [[ "$ans" =~ ^[Yy]$ ]] || return 0
  while IFS= read -r b; do
    git branch -D -- "$b"
  done <<<"$gone"
}

gtog() {
  local mode="${1:-toggle}"
  local name="Aman Kumar Gupta"
  local personal_email="97891757+Aman1337g@users.noreply.github.com"
  local work_cfg="$HOME/.gitconfig-work"

  [ -f "$work_cfg" ] || { echo "❌ ~/.gitconfig-work not found." >&2; return 1; }
  local work_email work_name
  work_email=$(git config -f "$work_cfg" user.email)
  work_name=$(git config -f "$work_cfg" user.name 2>/dev/null || echo "$name")

  local in_repo=0
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 && in_repo=1

  # ── helpers ───────────────────────────────────────────────────────────
  _has_wi() { git config "${1:---local}" --get-all include.path 2>/dev/null | grep -qF "$work_cfg"; }
  _add_wi() { _has_wi "$1" || git config "${1:---local}" --add include.path "$work_cfg"; }
  _rm_wi() {
    local s="${1:---local}" saved
    saved=$(git config "$s" --get-all include.path 2>/dev/null || true)
    git config "$s" --unset-all include.path 2>/dev/null || true
    while IFS= read -r p; do
      [[ -z "$p" || "$p" == "$work_cfg" ]] && continue
      git config "$s" --add include.path "$p"
    done <<<"$saved"
  }
  _rewrite_origin() {
    local t="$1" o repo
    o=$(git remote get-url origin 2>/dev/null) || return 0
    case "$t:$o" in
      https:git@work:spglobal-innersource/*)
        repo="${o#git@work:spglobal-innersource/}"; repo="${repo%.git}"
        git remote set-url origin "https://github.com/spglobal-innersource/${repo}.git" ;;
      https:git@github.com:spglobal-innersource/*)
        repo="${o#git@github.com:spglobal-innersource/}"; repo="${repo%.git}"
        git remote set-url origin "https://github.com/spglobal-innersource/${repo}.git" ;;
      ssh:https://github.com/spglobal-innersource/*)
        repo="${o#https://github.com/spglobal-innersource/}"; repo="${repo%.git}"
        git remote set-url origin "git@github.com:spglobal-innersource/${repo}.git" ;;
      ssh:git@work:spglobal-innersource/*)
        repo="${o#git@work:spglobal-innersource/}"; repo="${repo%.git}"
        git remote set-url origin "git@github.com:spglobal-innersource/${repo}.git" ;;
      *) return 0 ;;
    esac
    echo "🔁 origin → $(git remote get-url origin)"
  }
  _set_work_env() {
    export GIT_AUTHOR_NAME="$work_name"   GIT_AUTHOR_EMAIL="$work_email" \
           GIT_COMMITTER_NAME="$work_name" GIT_COMMITTER_EMAIL="$work_email"
  }
  _clear_git_env() { unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL GIT_SSH_COMMAND; }

  # ── toggle resolution ─────────────────────────────────────────────────
  if [[ "$mode" == toggle ]]; then
    if { [ "$in_repo" -eq 1 ] && _has_wi --local; } || [[ "${GIT_AUTHOR_EMAIL:-}" == "$work_email" ]]; then
      mode="personal"
    else
      mode="work"
    fi
  fi

  # ── dispatch ──────────────────────────────────────────────────────────
  case "$mode" in
  work|w|work-https|wh)
    if [ "$in_repo" -eq 1 ]; then
      echo "🏢 WORK profile → local repo (HTTPS)..."
      git config --local --unset-all user.email      2>/dev/null || true
      git config --local --unset-all user.name       2>/dev/null || true
      git config --local --unset-all commit.gpgsign  2>/dev/null || true
      git config --local --unset     core.sshCommand 2>/dev/null || true
      git config --local credential.useHttpPath true
      _add_wi --local; _rewrite_origin https
    else
      echo "🏢 WORK profile → env vars (no git repo)..."
      _set_work_env
    fi ;;
  work-ssh|ws)
    # git/.ssh/config uses id_ed25519_work; id_work is the older name, kept as a fallback.
    local ssh_key="~/.ssh/id_ed25519_work"
    [ -f "$HOME/.ssh/id_ed25519_work" ] || ssh_key="~/.ssh/id_work"
    local ssh_cmd="ssh -i $ssh_key -o IdentitiesOnly=yes"
    if [ "$in_repo" -eq 1 ]; then
      echo "🏢 WORK profile → local repo (SSH)..."
      git config --local --unset-all user.email      2>/dev/null || true
      git config --local --unset-all user.name       2>/dev/null || true
      git config --local --unset-all commit.gpgsign  2>/dev/null || true
      git config --local core.sshCommand "$ssh_cmd"
      _add_wi --local; _rewrite_origin ssh
    else
      echo "🏢 WORK profile → env vars (SSH, no git repo)..."
      _set_work_env; export GIT_SSH_COMMAND="$ssh_cmd"
    fi ;;
  work-global|wg)
    echo "🌐 WORK profile → global config..."
    _add_wi --global ;;
  personal|p)
    echo "👤 PERSONAL profile..."
    _clear_git_env
    if [ "$in_repo" -eq 1 ]; then
      _rm_wi --local
      git config --local user.email "$personal_email"
      git config --local user.name  "$name"
      git config --local --unset-all commit.gpgsign        2>/dev/null || true
      git config --local --unset     core.sshCommand       2>/dev/null || true
      git config --local --unset     credential.useHttpPath 2>/dev/null || true
      _rewrite_origin https
    fi ;;
  personal-global|pg)
    echo "🌐 PERSONAL profile → global (work include removed)..."
    _rm_wi --global; _clear_git_env ;;
  status|s)
    local eff_name="${GIT_AUTHOR_NAME:-$(git config user.name 2>/dev/null)}"
    local eff_email="${GIT_AUTHOR_EMAIL:-$(git config user.email 2>/dev/null)}"
    echo "👤 ${eff_name} <${eff_email}>"
    echo "🔗 origin:              $(git remote get-url origin 2>/dev/null || echo N/A)"
    echo "🔐 sshCommand:          $(git config --local core.sshCommand 2>/dev/null || echo '(global/default)')"
    echo "🖥️  GIT_AUTHOR_EMAIL:    ${GIT_AUTHOR_EMAIL:-(unset)}"
    printf "🧩 local  include(work): %s\n" "$(_has_wi --local  && echo enabled || echo disabled)"
    printf "🌐 global include(work): %s\n" "$(_has_wi --global && echo enabled || echo disabled)"
    return 0 ;;
  *)
    echo "Usage: gtog [work|work-https|work-ssh|work-global|personal|personal-global|toggle|status]"
    return 1 ;;
  esac

  local eff_name="${GIT_AUTHOR_NAME:-$(git config user.name 2>/dev/null)}"
  local eff_email="${GIT_AUTHOR_EMAIL:-$(git config user.email 2>/dev/null)}"
  echo "✅ ${eff_name} <${eff_email}>"
}

# ==========================================
# Disk, Mem & System Monitoring
# ==========================================
alias ds="du -Sh | sort -h -r | less"
alias fss='du -h --max-depth=1 | grep -E -v "^\." | sort -rh'
alias df='df -hT'
alias free='free -m'
alias psa="ps auxf"
alias psgrep="ps aux | grep -v grep | grep -i -e VSZ -e"
alias psmem='ps auxf | sort -nr -k 4'
alias pscpu='ps auxf | sort -nr -k 3'
alias topcpu="/bin/ps -eo pcpu,pid,user,args | sort -k 1 -r | head -10"

# ==========================================
# Searching
# ==========================================
alias fp='fzf --preview="bat --color=always {}"'
alias f="find . | grep "
fstr() {
  if [ -z "$1" ]; then
    echo "Usage: fstr <search_term>"
    return 1
  fi
  grep -IHrn --color=always "$1" . | less -r
}
cnt() {
  echo "Files: $(find . -maxdepth 1 -type f 2>/dev/null | wc -l)"
  echo "Dirs:  $(find . -maxdepth 1 -type d 2>/dev/null | wc -l)"
  echo "Links: $(find . -maxdepth 1 -type l 2>/dev/null | wc -l)"
}

# ==========================================
# Network
# ==========================================
alias openports='netstat -nape --inet'
connect() {
  if [ -z "$1" ]; then
    echo "Usage: connect <network_name> [password]"
    return 1
  fi
  nmcli device wifi connect "$1" ${2:+password "$2"}
}
ipaddr() {
  echo "Internal IP: $(hostname -I 2>/dev/null | awk '{print $1}')"
  echo "External IP: $(curl -s --max-time 3 ifconfig.me 2>/dev/null || echo "Unavailable")"
}

# ==========================================
# Docker, Python & Terraform
# ==========================================
alias dk='docker'
alias dps='docker ps'
alias dpsa='docker ps -a'
alias dimages='docker images'
alias dbuild='docker build'
alias dstopall='docker stop $(docker ps -aq 2>/dev/null) 2>/dev/null'
alias drmi='docker rmi'
alias dclean='docker system prune -af'
alias dcompose='docker-compose'
alias p='python'
alias venv='python -m venv'
alias t='terraform'
alias tfmt='terraform fmt --recursive'

# ==========================================
# Desktop & Media (Kitty/GNOME/Etc)
# ==========================================
alias icat="kitten icat"
alias d="kitten diff"
alias kd="git difftool --no-symlinks --dir-diff"
kr() { kill -SIGUSR1 $(pidof kitty 2>/dev/null) 2>/dev/null; }
alias T='icat ~/Desktop/Time\ table\ 7th\ semester.png'
alias favset='dconf write /org/gnome/shell/favorite-apps "['\''brave-browser.desktop'\'', '\''google-chrome.desktop'\'', '\''code.desktop'\'', '\''libreoffice-writer.desktop'\'', '\''org.gnome.Nautilus.desktop'\'']"'
alias dmk='dconf dump /org/gnome/settings-daemon/plugins/media-keys/ > "$HOME/.dotfiles/debian-custom-keybindings.ini"'
alias dwmk='dconf dump /org/gnome/desktop/wm/keybindings/ > "$HOME/.dotfiles/debian-wm-keybindings.ini"'
alias l='light -S'
alias m='mocp'
alias anime='ani-cli -d '

# ==========================================
# tmux Sessions (key bindings stay stock; .tmux.conf is appearance-only)
# ==========================================
alias tl='tmux ls'
# tm [name]: attach to session `name`, creating it if needed. Without a name it uses the git repo
# (or current directory) name and starts in the repo root; `tm name` starts in $PWD.
# Inside tmux it switches client instead of nesting a session.
tm() {
  _has tmux || { echo "❌ tmux is not installed"; return 1; }
  local name="${1:-}" dir="$PWD" spath
  if [[ -z "$name" ]]; then
    dir="$(git rev-parse --show-toplevel 2>/dev/null)" || dir="$PWD"
    name="${dir##*/}"
  fi
  name="${name//[.:]/_}" # '.' and ':' are tmux target separators: such a session can't be targeted
  name="${name:-main}"   # $PWD=/ leaves nothing
  if ! tmux has-session -t "=$name" 2>/dev/null; then
    tmux new-session -d -s "$name" -c "$dir" || return 1
  elif [[ -z "${1:-}" ]]; then
    # Two repos with the same basename share a name: don't silently drop into the other one.
    spath="$(tmux display-message -p -t "=$name:" '#{session_path}')"
    if [[ "$spath" != "$dir" ]]; then
      echo "❌ Session '$name' belongs to $spath: 'tm $name' attaches anyway, 'tm <other-name>' makes a new one"
      return 1
    fi
  fi
  # $TMUX alone can be inherited (e.g. an editor started from a pane); only switch when this
  # terminal really is that pane, otherwise switch-client would hijack another terminal.
  if [[ -n "${TMUX:-}" && -n "${TMUX_PANE:-}" &&
    "$(tmux display-message -p -t "$TMUX_PANE" '#{pane_tty}' 2>/dev/null)" == "$(tty)" ]]; then
    tmux switch-client -t "=$name"
  else
    env -u TMUX -u TMUX_PANE tmux attach-session -t "=$name"
  fi
}
# Quote each name ourselves: compgen -W would expand $(...) in a session name and split on spaces.
_tm_complete() {
  ((COMP_CWORD == 1)) || return 0
  local s q cur="${COMP_WORDS[COMP_CWORD]}"
  while IFS= read -r s; do
    [[ "$s" == "$cur"* ]] || continue
    printf -v q '%q' "$s"
    COMPREPLY+=("$q")
  done < <(tmux list-sessions -F '#S' 2>/dev/null)
}
complete -F _tm_complete tm

# ==========================================
# WSL Interop Recovery
# ==========================================
# wslfix: restore Windows interop after "cannot execute binary file: Exec format error" on *.exe.
# Another distro's systemd shutdown can wipe the shared binfmt_misc entries (WSL bug, fixed in
# WSL 3.0.5). Explicit command only: it asks for sudo, so it never runs at shell startup.
wslfix() {
  local bf=/proc/sys/fs/binfmt_misc entry state="" fix
  if [[ ! -r /proc/version || "$(</proc/version)" != *[Mm]icrosoft* ]]; then
    echo "❌ Not running inside WSL"
    return 1
  fi
  if [[ ! -e "$bf/register" ]]; then
    echo "❌ binfmt_misc is not mounted at $bf"
    return 1
  fi
  # The wipe leaves status enabled; "disabled" means someone switched off every handler on purpose.
  if [[ "$(<"$bf/status")" != enabled ]]; then
    echo "❌ binfmt_misc is disabled globally ($bf/status); not re-enabling every handler"
    return 1
  fi
  for entry in "$bf/WSLInterop" "$bf/WSLInterop-late"; do # some WSL builds use the -late name
    [[ -e "$entry" ]] && break
    entry=""
  done
  if [[ -n "$entry" ]]; then
    read -r state <"$entry"
    if [[ "$state" == enabled ]]; then
      echo "✅ ${entry##*/} is already registered and enabled"
      return 0
    fi
    fix="echo 1 > $entry"
  else
    entry="$bf/WSLInterop"
    fix="echo ':WSLInterop:M::MZ::/init:P' > $bf/register"
  fi
  local -a priv=(sudo)
  ((EUID == 0)) && priv=()
  echo "→ ${priv[*]:+${priv[*]} }sh -c \"$fix\""
  if ! "${priv[@]}" sh -c "$fix"; then
    echo "❌ Could not restore WSLInterop (sudo or write failed)"
    return 1
  fi
  { read -r state <"$entry"; } 2>/dev/null || state=""
  if [[ "$state" == enabled ]]; then
    echo "✅ ${entry##*/} restored"
  else
    echo "❌ ${entry##*/} is still not enabled"
    return 1
  fi
}

# ==========================================
# Utilities & Maintenance
# ==========================================
alias mx='chmod a+x'
alias permit='sudo chown -R "${USER}:${USER}"'
alias da='date'
alias ms='syncthing --no-browser'
alias dt='com.github.amezin.ddterm'
alias ff='fastfetch'
alias nr='sudo nextdns restart'
alias rmshop='sudo rm -f /etc/xdg/autostart/io.elementary.appcenter-daemon.desktop 2>/dev/null'
alias qu='cd "$HOME/qutebrowser/" && scripts/mkvenv.py --update && exit'
# Windows-to-Linux Line Ending Converter. Writes back into the same file (not mv over it) so the
# executable bit, owner and symlinks survive: scripts from Windows are exactly what this is for.
wtl() {
  if [ $# -eq 0 ]; then
    echo "Usage: wtl <file1> [file2...]"
    return 1
  fi
  local file tmp
  for file in "$@"; do
    if [ -f "$file" ]; then
      tmp="$(mktemp)" || return 1
      if tr -d '\r' <"$file" >"$tmp" && cat "$tmp" >"$file"; then
        echo "✅ Cleaned CRLF from: $file"
      else
        echo "❌ Could not clean: $file"
      fi
      rm -f -- "$tmp"
    else
      echo "❌ File not found: $file"
    fi
  done
}

# System Maintenance Scripts
alias upgrade='~/scripts/upgrade'
alias clean='~/scripts/cleanup'
alias update-all='upgrade && clean'
alias deploy='~/.dotfiles/setup' # Windows "GitOps" Deployment

# ==========================================
# Complex Functions (Pomodoro, Clipboard, Extract)
# ==========================================

# Last N (default 10) completed Pomodoro sessions from the log `pomo` writes.
unalias pomo-stats 2>/dev/null || true # was an alias; a live alias would break this definition on re-source
pomo-stats() {
  local log_file="$HOME/pomodoro_log.md"
  [[ -f "$log_file" ]] || { echo "No Pomodoro sessions logged yet ($log_file)"; return 0; }
  if _has column; then
    grep '^- \[x\]' "$log_file" | tail -n "${1:-10}" | column -t -s '|'
  else
    grep '^- \[x\]' "$log_file" | tail -n "${1:-10}"
  fi
}

# Pomodoro timer: pomo ["Task"] [work_min] [break_min] [cycles] [long_break_min]
# A subshell function `( )`: Ctrl-C ends only the timer, and its helpers don't leak into the shell.
pomo() (
  if [[ "${1:-}" == -h || "${1:-}" == --help ]]; then
    echo "Usage: pomo [\"Task\"] [work_min=25] [break_min=5] [cycles=4] [long_break_min=15]"
    echo "  p/Space pauses or resumes, Enter skips the current countdown, Ctrl-C stops."
    echo "  Log: ~/pomodoro_log.md (pomo-stats)"
    exit 0
  fi
  task="${1:-General Focus}" work="${2:-25}" break_duration="${3:-5}" cycles="${4:-4}" long_break="${5:-15}"
  for n in "$work" "$break_duration" "$cycles" "$long_break"; do
    [[ "$n" =~ ^[1-9][0-9]*$ ]] || { echo "❌ pomo: '$n' is not a positive whole number (see pomo --help)"; exit 1; }
  done
  log_file="$HOME/pomodoro_log.md"

  GREEN='\033[0;32m' YELLOW='\033[1;33m' CYAN='\033[0;36m' BOLD='\033[1m' RESET='\033[0m'
  # read -s turns echo off; Ctrl-C mid-read would leave the terminal that way, so restore it.
  tty_state=""
  [[ -t 0 ]] && tty_state=$(stty -g 2>/dev/null)
  trap '[[ -n "$tty_state" ]] && stty "$tty_state" 2>/dev/null; printf "\n⏹  Pomodoro stopped.\n"; exit 130' INT

  # Live countdown: $1 minutes in colour $2. p/Space pauses (the clock stops), Enter skips the rest.
  countdown() {
    local secs=$(($1 * 60)) paused=0 key
    while ((secs > 0)); do
      if ((paused)); then
        printf "\r%b⏸  %02d:%02d%b  [p resume · Enter skip] " "$2" $((secs / 60)) $((secs % 60)) "$RESET"
      else
        printf "\r%b⏳ %02d:%02d%b  [p pause · Enter skip]  " "$2" $((secs / 60)) $((secs % 60)) "$RESET"
      fi
      if [[ -t 0 ]]; then
        # -n1: react to a single key; a timeout (no key) returns nonzero and just ticks the clock.
        if IFS= read -rsn1 -t 1 key; then
          case "$key" in
            '') printf "\r%-50s\r" " "; return 0 ;; # Enter
            p | P | ' ') paused=$((!paused)); continue ;;
            *) continue ;; # other keys: ignore, and don't count the partial second
          esac
        fi
      else
        sleep 1 # no terminal to read keys from; read would return at once and race the timer
      fi
      ((paused)) || ((secs--))
    done
    printf "\r%-50s\r\n" " "
  }

  # Cross-platform alert wrapper
  send_alert() {
    local title="$1"
    local msg="$2"

    if command -v notify-send >/dev/null 2>&1; then
      notify-send "$title" "$msg" >/dev/null 2>&1
    elif command -v osascript >/dev/null 2>&1; then
      osascript -e "display notification \"$msg\" with title \"$title\"" >/dev/null 2>&1
    fi

    if grep -qi microsoft /proc/version 2>/dev/null; then
      # BUG FIX: notify.wav is absent on modern Windows; probe common paths and
      # fall back to a built-in SystemSounds alert so sound always plays.
      (powershell.exe -NoProfile -WindowStyle Hidden -c "\$f=@('C:\Windows\Media\Windows Notify.wav','C:\Windows\Media\notify.wav','C:\Windows\Media\Windows Ding.wav') | Where-Object{Test-Path \$_} | Select-Object -First 1; if(\$f){(New-Object System.Media.SoundPlayer(\$f)).PlaySync()}else{[System.Media.SystemSounds]::Exclamation.Play();Start-Sleep -Seconds 1}" >/dev/null 2>&1 &)
    elif [[ "$OSTYPE" == "darwin"* ]]; then
      (afplay /System/Library/Sounds/Glass.aiff >/dev/null 2>&1 &)
    elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
      if command -v paplay >/dev/null 2>&1 && [ -f /usr/share/sounds/freedesktop/stereo/complete.oga ]; then
        (paplay /usr/share/sounds/freedesktop/stereo/complete.oga >/dev/null 2>&1 &)
      elif command -v aplay >/dev/null 2>&1 && [ -f /usr/share/sounds/alsa/Front_Center.wav ]; then
        (aplay /usr/share/sounds/alsa/Front_Center.wav >/dev/null 2>&1 &)
      fi
    fi
  }

  clear
  printf '%b🍅 Pomodoro: %s%b\n' "${BOLD}${CYAN}" "$task" "$RESET"
  echo -e "   ${CYAN}$cycles × ${work}m work / ${break_duration}m break | Long break: ${long_break}m${RESET}\n"

  start_epoch=$(date +%s)

  for ((i = 1; i <= cycles; i++)); do
    echo -e "${BOLD}── Cycle $i / $cycles ──────────────────────────${RESET}"
    echo -e "${GREEN}🔥 Focus! ($work min)${RESET}"
    send_alert "Pomodoro – Cycle $i/$cycles" "Focus for $work minutes on: $task"
    countdown "$work" "$GREEN"

    if ((i < cycles)); then
      echo -e "${YELLOW}☕ Short break — $break_duration min${RESET}"
      send_alert "Pomodoro – Break" "Short break: $break_duration min. Cycle $((i + 1)) up next."
      countdown "$break_duration" "$YELLOW"
    else
      echo -e "${BOLD}${GREEN}🎉 All $cycles cycles complete!${RESET}"
      send_alert "Pomodoro Done" "Session complete: $task"

      if [ ! -f "$log_file" ]; then
        echo "# 🍅 Pomodoro Session Log" >"$log_file"
        echo "A record of completed focus cycles." >>"$log_file"
        echo "" >>"$log_file"
      fi

      timestamp=$(date +'%Y-%m-%d %I:%M %p')
      total_mins=$((work * cycles))
      elapsed=$((($(date +%s) - start_epoch) / 60))

      echo "- [x] **$timestamp** | ⏱️ $total_mins min ($cycles cycles) | **Task:** $task" >>"$log_file"

      echo -e "\n${BOLD}📊 Session Summary${RESET}"
      printf "   %-16s %s\n" "Task:" "$task"
      printf "   %-16s %d min\n" "Planned focus:" "$total_mins"
      printf "   %-16s %d min (incl. pauses/away)\n" "Wall clock:" "$elapsed"
      printf "   %-16s %d\n" "Cycles:" "$cycles"
      echo -e "${CYAN}📝 Logged → $log_file${RESET}"

      echo -e "\n${CYAN}🌿 Long break — $long_break min. Well deserved!${RESET}"
      send_alert "Pomodoro – Long Break" "Take $long_break minutes off. You earned it!"
      countdown "$long_break" "$CYAN"
    fi
  done
)

crp() {
  local path
  path=$(realpath "$1" 2>/dev/null) || {
    echo "❌ Invalid path"
    return 1
  }
  if _has pbcopy; then
    echo "$path" | pbcopy
  elif _has wl-copy; then
    echo "$path" | wl-copy
  elif _has xclip; then
    echo "$path" | xclip -selection clipboard
  elif _has termux-clipboard-set; then
    echo "$path" | termux-clipboard-set
  else
    echo "❌ No clipboard utility found."
    return 1
  fi
}

pdf() {
  local file
  # Set your preferred viewer here: "evince" or "zathura"
  local VIEWER="evince"

  # Find and select the PDF (case-insensitive, hiding permission errors)
  file=$(find . -maxdepth 5 -iname "*.pdf" 2>/dev/null | fzf -e -i --prompt="Open PDF ($VIEWER)> ")

  if [ -n "$file" ]; then
    if [ "$VIEWER" = "evince" ]; then
      if ! command -v evince &>/dev/null; then
        echo "Error: evince is not installed."
        return 1
      fi
      (evince --fullscreen "$file" >/dev/null 2>&1 &)
    elif [ "$VIEWER" = "zathura" ]; then
      if ! command -v zathura &>/dev/null; then
        echo "Error: zathura is not installed."
        return 1
      fi
      (zathura --mode fullscreen --config-dir="$HOME/.config/zathura" "$file" >/dev/null 2>&1 &)
    else
      echo "Error: Unknown viewer set in the function."
    fi
  fi
}

extract() {
  if [ $# -eq 0 ]; then
    echo "Usage: extract <archive_file>"
    return 1
  fi
  for file in "$@"; do
    if [ ! -f "$file" ]; then
      echo "❌ '$file' does not exist."
      continue
    fi
    case "$file" in
    *.tar.bz2 | *.tbz2) tar xvjf "$file" ;;
    *.tar.gz | *.tgz) tar xvzf "$file" ;;
    *.tar.xz | *.txz) tar xvJf "$file" ;;
    *.tar) tar xvf "$file" ;;
    *.bz2) bunzip2 "$file" ;;
    *.rar) unrar x "$file" ;;
    *.gz) gunzip "$file" ;;
    *.zip | *.cbz) unzip "$file" ;;
    *.Z) uncompress "$file" ;;
    *.7z) 7z x "$file" ;;
    *) echo "❌ '$file' - unknown archive method" ;;
    esac
  done
}
