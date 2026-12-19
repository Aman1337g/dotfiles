#!/usr/bin/env bash
# tests/backup-fixtures.sh - Asserts under_symlinked_dir() (lib/backup.sh) in a throwaway $HOME.
# Run directly: bash tests/backup-fixtures.sh

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_ROOT="$(cd -P -- "$SCRIPT_DIR/.." && pwd -P)"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

export HOME="$TMP/home"
mkdir -p "$HOME/.config" "$HOME/real/sub" "$TMP/elsewhere"
# What Stow leaves when ~/.config/Code did not exist: one symlink into the repo.
ln -s "$REPO_ROOT/code/.config/Code" "$HOME/.config/Code"
# A symlink that has nothing to do with the repo (e.g. a synced ~/.config).
ln -s "$TMP/elsewhere" "$HOME/synced"

# shellcheck source=lib/backup.sh
source "$SCRIPT_DIR/../lib/backup.sh"

fail=0
# check <expected: 0 = skip (folded), 1 = handle normally> <description> <path>
check() {
  local expected="$1" label="$2" path="$3" actual=0
  under_symlinked_dir "$path" || actual=1
  if [ "$actual" = "$expected" ]; then
    echo "✓ $label"
  else
    echo "✗ $label: expected $expected, got $actual"
    fail=1
  fi
}

check 1 "directly under HOME" "$HOME/.bashrc"
check 1 "under a real directory" "$HOME/real/sub/file"
check 0 "under a Stow fold, one level" "$HOME/.config/Code/settings.json"
check 0 "under a Stow fold, several levels" "$HOME/.config/Code/User/snippets/cpp.json"
check 1 "under a symlink that points outside the repo" "$HOME/synced/starship.toml"

# is_stowed_link: only a relative link that already resolves to the wanted file is left alone.
mkdir -p "$TMP/repo/starship/.config"
echo toml > "$TMP/repo/starship/.config/starship.toml"
echo other > "$TMP/repo/other.toml"
WANT="$TMP/repo/starship/.config/starship.toml"
ln -s "../../repo/starship/.config/starship.toml" "$HOME/.config/starship-rel.toml"
ln -s "$WANT" "$HOME/.config/starship-abs.toml"
ln -s "../../repo/other.toml" "$HOME/.config/starship-wrong.toml"
ln -s "../../repo/missing.toml" "$HOME/.config/starship-dangling.toml"
echo plain > "$HOME/.config/starship-file.toml"
# check_link <expected: 0 = leave alone, 1 = handle normally> <description> <path>
check_link() {
  local expected="$1" label="$2" path="$3" actual=0
  is_stowed_link "$path" "$WANT" || actual=1
  if [ "$actual" = "$expected" ]; then
    echo "✓ $label"
  else
    echo "✗ $label: expected $expected, got $actual"
    fail=1
  fi
}
check_link 0 "relative link to the wanted file is left alone" "$HOME/.config/starship-rel.toml"
check_link 1 "absolute link (made by link) is cleared for Stow" "$HOME/.config/starship-abs.toml"
check_link 1 "relative link to another file is cleared" "$HOME/.config/starship-wrong.toml"
check_link 1 "dangling link is cleared" "$HOME/.config/starship-dangling.toml"
check_link 1 "regular file is not a stowed link" "$HOME/.config/starship-file.toml"
check_link 1 "missing path is not a stowed link" "$HOME/.config/nope.toml"

# CORE_PACKAGES (what `setup` stows) must be exactly the repo dirs that CORE_LINKS draws from.
if [ "${#CORE_PACKAGES[@]}" -eq 0 ]; then
  echo "✗ CORE_PACKAGES is empty"
  fail=1
fi
for pkg in "${CORE_PACKAGES[@]}"; do
  if [ -d "$REPO_ROOT/$pkg" ]; then
    echo "✓ CORE_PACKAGES: $pkg is a package dir"
  else
    echo "✗ CORE_PACKAGES: $pkg is not a directory in the repo"
    fail=1
  fi
done
for pair in "${CORE_LINKS[@]}"; do
  case " ${CORE_PACKAGES[*]} " in
  *" ${pair%%/*} "*) ;;
  *) echo "✗ CORE_LINKS entry '$pair' has no matching CORE_PACKAGES entry"; fail=1 ;;
  esac
done

# A trailing slash on HOME must not push the walk above it.
HOME="$HOME/"
check 1 "trailing-slash HOME, directly under HOME" "$HOME/.bashrc"
check 0 "trailing-slash HOME, under a Stow fold" "$HOME/.config/Code/User/settings.json"

exit "$fail"
