# shellcheck shell=bash
# shellcheck disable=SC2034  # variables below are consumed by the scripts that source this lib
# lib/backup.sh - Shared backup-before-link logic + target list for `setup` and `link`.
#
# Single source of truth for "which dotfiles does this repo manage" so setup's
# Stow runway-clearing and link's manual fallback can never drift apart.

BACKUP_ROOT="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/backups"
KEEP_BACKUPS="${DOTFILES_KEEP_BACKUPS:-5}"
TIMESTAMP="${TIMESTAMP:-$(date +%Y%m%d_%H%M%S)}"

# Core dotfiles, managed on every platform setup/link support.
# Format: "<package-relative-source>|<home-relative-dest>"
CORE_LINKS=(
  "bash/.bashrc|.bashrc"
  "bash/.bash_aliases|.bash_aliases"
  "bash/.profile|.profile"
  "git/.gitconfig|.gitconfig"
  "git/.ssh/config|.ssh/config"
  "nvim/.config/nvim|.config/nvim"
  "tmux/.tmux.conf|.tmux.conf"
  "starship/.config/starship.toml|.config/starship.toml"
  "fastfetch/.config/fastfetch|.config/fastfetch"
  "scripts/scripts|scripts"
  "mise/.config/mise|.config/mise"
)

# Stow packages for the core set, derived from CORE_LINKS (first path component, de-duplicated)
# so `setup`'s `stow` call can never drift from what `link` and the runway-clearing manage.
CORE_PACKAGES=()
for _core_pair in "${CORE_LINKS[@]}"; do
  _core_pkg="${_core_pair%%/*}"
  case " ${CORE_PACKAGES[*]:-} " in
  *" $_core_pkg "*) ;;
  *) CORE_PACKAGES+=("$_core_pkg") ;;
  esac
done
unset _core_pair _core_pkg

# GUI/desktop dotfiles. Stow-only: `link` (Windows Git Bash fallback) never links these.
GUI_TARGETS=(
  ".config/qutebrowser"
  ".config/kitty"
  ".config/sway"
  ".config/yazi"
  ".config/zathura"
  # `code` is stowed per-file (not the whole ~/.config/Code, which holds VS Code's own state).
  ".config/Code/User/settings.json"
  ".config/Code/User/keybindings.json"
  ".config/Code/User/snippets"
)

# Repo root (this file lives in <repo>/lib), resolved once with symlinks followed.
_DOTFILES_REPO="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"

# True when a directory between $HOME and $1 is a symlink that points into this repo. Stow folds a
# missing directory into one such symlink, so $1 is then the repo's own file and must never be
# backed up or removed. Symlinks that point elsewhere (e.g. a synced ~/.config) are not folds.
under_symlinked_dir() {
  local home="${HOME%/}" dir resolved
  dir="$(dirname "$1")"
  while [ "$dir" != "$home" ] && [ "$dir" != "/" ] && [ "$dir" != "." ]; do
    if [ -L "$dir" ]; then
      resolved="$(cd -P -- "$dir" 2>/dev/null && pwd -P)" || resolved=""
      case "$resolved/" in "$_DOTFILES_REPO"/*) return 0 ;; esac
    fi
    dir="$(dirname "$dir")"
  done
  return 1
}

# True when $1 is a relative symlink that already resolves to $2, i.e. what Stow itself creates and
# will leave alone. `setup` must not remove such a link before running `stow`: the gap between the
# removal and the re-link is where an early Ctrl+C used to leave a config missing. Absolute links
# (made by `link`) stay false on purpose: Stow treats those as foreign and would report a conflict.
is_stowed_link() {
  local link="$1" want="$2" have wanted
  [ -L "$link" ] && [ -e "$link" ] || return 1
  case "$(readlink -- "$link")" in /*) return 1 ;; esac
  have="$(readlink -f -- "$link" 2>/dev/null)" || return 1
  wanted="$(readlink -f -- "$want" 2>/dev/null)" || return 1
  [ -n "$have" ] && [ "$have" = "$wanted" ]
}

backup_dest_for() {
  local dest="$1"
  local rel

  if [[ "$dest" == "$HOME"/* ]]; then
    rel="${dest#"$HOME"/}"
  else
    rel="${dest#/}"
    rel="${rel//:/_}"
  fi

  printf '%s/%s' "$BACKUP_ROOT/$TIMESTAMP" "$rel"
}

backup_existing() {
  local dest="$1"
  local backup_dest

  backup_dest="$(backup_dest_for "$dest")"
  mkdir -p "$(dirname "$backup_dest")"

  echo "  📦 Backing up $dest to $backup_dest"
  mv "$dest" "$backup_dest"
}

prune_old_backups() {
  local keep="$1"
  local backup_count=0
  local old_backups=()
  local backup_dir

  [ -d "$BACKUP_ROOT" ] || return 0

  while IFS= read -r backup_dir; do
    backup_count=$((backup_count + 1))
    if [ "$backup_count" -gt "$keep" ]; then
      old_backups+=("$backup_dir")
    fi
  done < <(find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d | sort -r)

  if [ "${#old_backups[@]}" -eq 0 ]; then
    return 0
  fi

  echo "🧹 Pruning old backup runs (keeping newest $keep)..."
  for backup_dir in "${old_backups[@]}"; do
    echo "  🗑️  Removing $backup_dir"
    rm -rf "$backup_dir"
  done
}
