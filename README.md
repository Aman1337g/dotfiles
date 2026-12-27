# 💻 Aman's Dotfiles

A production-grade, cross-platform collection of dotfiles and environment configurations. Built for speed, portability, and robust fallback handling across Debian/Ubuntu, Fedora, Arch Linux (and derivatives: Manjaro, EndeavourOS, CachyOS, Garuda, ArcoLinux), Void Linux, macOS, Alpine, Windows (WSL/Git Bash), Android (Termux), and Ephemeral Containers (Docker/devcontainers).

> AI assistants: see [AGENTS.md](AGENTS.md).

## ✨ Features
* **Mise-First Architecture:** Relegates native package managers (`apt`, `brew`) to basic lifelines, relying entirely on `mise` to dynamically provision exact versions of CLI tools (Neovim, Starship, Eza, FZF, Zoxide, Yazi, Bat, Node.js, Python, Terraform, kubectl, Helm) across every OS via environment-specific `config.toml` files.
* **Corporate Proxy Immune:** Features a custom Windows-to-Linux interop script (`sync_certs`) that automatically extracts Zscaler Root CAs from the Windows registry and injects them into the WSL trust store to prevent SSL handshake failures without disabling TLS verification globally.
* **Zero-Touch & Interactive Bootstrapper:** A single `setup` script orchestrates repository cloning, linking, and tool installation. Run it interactively via a CLI menu, or fully unattended using flags (`--auto`, `--env=container`). A piped-execution guard automatically applies `--auto` when stdin is not a tty (e.g., `curl | bash`), and both `setup` and `install_tools` run in strict mode to fail fast on bootstrap errors.
* **The Ultimate Editor:** A fully customized, transparent [LazyVim](https://github.com/LazyVim/LazyVim) setup featuring the Nordic theme, pre-configured for DevOps workflows (Terraform, Python, YAML, JSON).
* **Smart Environment Detection:** Uses a 3-tier detection system (Flags → Interactive Prompt → Wayland/X11 Heartbeat) to automatically decide whether to stow heavy GUI desktop apps (Kitty, Sway, Qutebrowser, Zathura) or keep the environment headless.
* **Idempotent Stow Runway:** Safely clears the runway for GNU Stow by detecting existing physical configurations and moving them to timestamped backup directories under `~/.local/state/dotfiles/backups/`, keeping only the 5 most recent runs.
* **Git Identity Switcher:** The `gtog` shell function handles seamless switching between personal and work Git identities — including SSH key selection, remote URL mode (SSH vs. HTTPS), and credential routing — without leaving the terminal.
* **Stock tmux Keys, Nord Look:** tmux (installed by the native package manager) keeps every default key binding and the `C-b` prefix, with no plugins. `.tmux.conf` only changes how it looks (plus `monitor-activity`, which feeds the activity dots, and a 24-bit colour hint for `xterm-256color` terminals): a Nord status bar with a session pill (yellow while the prefix is pressed, purple in copy mode), window activity dots, a zoom icon, a SYNC badge and a clock. It uses JetBrainsMono Nerd Font glyphs, with a plain-text fallback line in the file. `tm [name]` attaches to or creates a session named after the current git repo or directory (switching client instead of nesting when already inside tmux); `tl` lists sessions.
* **Pomodoro Timer:** `pomo ["Task"] [work] [break] [cycles] [long_break]` (minutes; defaults 25/5/4/15) runs a foreground countdown with desktop notifications or a Windows sound on WSL. `p`/Space pauses or resumes (the clock stops), Enter skips a countdown, Ctrl-C stops it; finished sessions go to `~/pomodoro_log.md`, and `pomo-stats [n]` shows the last ones.
* **WSL Interop Recovery:** `wslfix` re-registers the `WSLInterop` binfmt entry when `*.exe` calls fail with `Exec format error` (another distro's shutdown can wipe it on WSL < 3.0.5). It runs only when invoked, asks for `sudo` only if a fix is needed, and is a no-op when interop is healthy.
* **Nord Everywhere:** Unified Nord color palette applied consistently across Kitty, Sway WM, Qutebrowser, Starship prompt, Neovim, Yazi, and Zathura.

---

## 📁 Repository Structure

```
~/.dotfiles/
├── setup                        # Bootstrap orchestrator (interactive + --auto/--env flags)
├── install_tools                # Universal tool installer (apt/dnf/pacman/xbps/apk/brew/pkg/winget + Mise)
├── link                         # Manual symlink fallback when GNU Stow is unavailable
├── lib/                         # Shared shell libs sourced by setup/install_tools/link
│   ├── detect.sh                #   ENV_TYPE + PKG_MGR detection (single source of truth)
│   └── backup.sh                #   Backup-before-link + the shared core/GUI target list
├── packages/                    # Declarative package manifests (one file per manager)
│   ├── packages.apt / .dnf / .pacman / .xbps / .apk / .termux   # plain text, one package per line
│   ├── Brewfile                 #   native Homebrew Bundle format
│   └── winget.json              #   native winget import/export format
├── os/                          # Platform-exclusive assets that aren't full Stow packages
│   └── wsl/sysctl.conf          #   clipboard-hang fix (moved from etc-copy-paste-hang-sol/)
├── tilingshell-settings.txt     # GNOME TilingShell extension config (dconf export)
├── debian-custom-keybindings.ini # 34 GNOME custom shortcuts (dconf export)
├── debian-wm-keybindings.ini    # GNOME window manager keybindings
│
├── bash/                        # .profile, .bashrc, .bash_aliases
├── code/                        # VS Code settings.json, keybindings.json, snippets/
├── fastfetch/                   # Fastfetch system info configuration
├── fonts/                       # JetBrainsMono Nerd Font + NotoColorEmoji TTFs
├── git/                         # .gitconfig (delta, SSH signing, work includeIf) + .ssh/config
├── kitty/                       # Kitty terminal - Nord theme, splits, custom kittens
├── mise/                        # Mise config.toml per environment (linux/container/windows/mac)
├── nvim/                        # LazyVim + Nordic theme, DevOps extras
├── qutebrowser/                 # config.py (JS-off-by-default, Nord theme) 
├── scripts/                     # 21 utility scripts (sync_certs, upgrade, cleanup, define, …)
├── starship/                    # starship.toml - Nord powerline prompt
├── sway/                        # Sway WM config (Nord, gaps, floating rules, wofi)
├── tmux/                        # .tmux.conf (Nord look only; stock keys; `tm`/`tl` helpers in bash)
├── windows-terminal/            # settings.json (copied, not symlinked)
├── yazi/                        # Yazi file manager config, theme, keymap, plugins
└── zathura/                     # zathurarc PDF viewer config
```

---

## 🧰 Tools Managed by Mise

| Tool | Environment |
|---|---|
| Neovim, Starship, FZF, Zoxide, Eza, Bat, Yazi, Node.js, Python, `usage`, Topgrade | All (universal) |
| ripgrep, fd, Python 3.12 | Linux |
| Terraform, kubectl, Helm, AWS CLI | Container |
| Neovim, Eza, FZF (disabled — use winget) | Windows |
| Python, Node.js, `usage` (disabled — Python and Node.js come from `pkg`: mise has no Android build and would compile them from source; `usage` has no Android build) | Termux |

---

## 🧪 Testing

- `bash tests/detect-fixtures.sh` — asserts `detect_pkg_mgr()` against fixture `/etc/os-release` files (debian, ubuntu, fedora, void, alpine, arch, manjaro, endeavouros, and an unrecognized distro).
- `bash tests/backup-fixtures.sh` — asserts the Stow-fold guard (`under_symlinked_dir`) and that the stowed core packages match `CORE_LINKS`, in a throwaway `$HOME`.
- `bash tests/tmux-fixtures.sh` — asserts `.tmux.conf` is appearance-only: it loads cleanly, key bindings and the `C-b` prefix equal stock tmux, and only display options change (private tmux sockets, so running sessions are untouched).
- `bash tests/define-fixtures.sh` — runs `define` against canned dictionary responses from a local mock server (`tests/fixtures/define`; needs `python3`, no real network): case and "form of" redirects (multi-hop, ambiguous, failed), sense cleanup, both fallbacks, the clipboard/zenity keybinding path, terminal colour/wrapping, exit codes, caching.
- `bash tests/local-matrix.sh` — shellcheck + the fixture tests + a full `setup --auto --env=container` dry-run (run twice, to catch non-idempotent steps) across debian:12, ubuntu:24.04, fedora:40, and archlinux:latest, via whichever of `podman`/`docker` is installed. Same checks CI runs in `.github/workflows/ci.yml`.

**Out of scope:** AUR/`yay` (or any AUR helper) is intentionally not installed or supported on Arch — `packages.pacman`/`gui.pacman` only draw from the official repos. Void Linux isn't in the CI matrix (untested whether `voidlinux/voidlinux`'s glibc image is compatible with `actions/checkout`'s Node runtime in a container job) — it's still fully supported by `install_tools`/`detect_pkg_mgr`, just not continuously tested.

---

## 🧑‍💼 Work vs. Personal Context

Machine-specific identity (work email, work SSH key, work signing policy) is **never committed** — it lives in a local, git-ignored `~/.gitconfig-work` that [git/.gitconfig](git/.gitconfig)'s `includeIf` rules pull in automatically whenever you're inside a `spglobal-innersource` remote or a `/mnt/c/Users/` path (Windows-mounted repos). A commented-out template for that file is included at the bottom of `git/.gitconfig` — copy it out, fill in your work email/key, and save it as `~/.gitconfig-work`. The `gtog` shell function switches the active identity, SSH key, and remote URL mode on demand.

This is the sanctioned pattern for any other work-only config too: keep it as a local, git-ignored overlay file rather than adding a `work/` directory to the repo.

---

## 🚀 Installation & Setup

### Option 1: The Zero-Touch Bootstrapper (Recommended)
If you are on a fresh machine, VM, or DevContainer, you don't even need to clone the repository manually. Just run this single command.

It will securely download the setup engine, automatically clone the repo to `~/.dotfiles`, install all `mise` toolchains, and link your configurations in one shot:

```bash
curl -sL https://raw.githubusercontent.com/Aman1337g/dotfiles/main/setup | bash
```

> **No `curl` on this machine?** You can't fetch-and-run `setup` this way without it — but `git` links `libcurl` internally, so it doesn't need the `curl` binary at all. If you have `git` (or can install it), use [Option 2](#option-2-manual-installation) below instead: `git clone` the repo and run `./setup` locally. `setup` itself installs `curl` (and `git`, if that's missing too) before anything that needs them runs. If you have neither `curl` nor `git`, install one of them manually first (`sudo apt-get install -y git`, or use `wget -qO- <url> | bash` if `wget` is present) — there's no way around needing at least one of the three to get started.

**Automated / CI Mode:**

To bypass the interactive GUI prompts (perfect for devcontainer `postCreateCommand` hooks), pass the automation flags directly to the piped script:

```bash
curl -sL https://raw.githubusercontent.com/Aman1337g/dotfiles/main/setup | bash -s -- --auto --env=container
```

### Option 2: Manual Installation

If you prefer to review the scripts and run the pipeline manually, follow this exact order. **(Note: You must link your dotfiles *before* installing tools so Mise can read your `config.toml`).**

**1. Clone the Repository**

```bash
git clone https://github.com/Aman1337g/dotfiles.git ~/.dotfiles
cd ~/.dotfiles
```

**2. Link the Configurations**

```bash
# Standard Linux / macOS / WSL (Requires GNU Stow)
# Core (headless-safe):
stow bash git nvim tmux starship fastfetch mise scripts yazi zathura code fonts

# GUI extras (only on a machine with a display):
stow kitty sway qutebrowser

# Alternative: Windows Git Bash Fallback (No Stow Required)
./link
```

**3. Install Core Tools & Dependencies**
Runs the universal installer to grab system lifelines (`curl`, `git`), sync corporate certificates (if on WSL), and trigger `mise` to build the polyglot toolchain. The installer now relies on proper certificate trust instead of any global insecure curl bypass, so bootstrap failures surface immediately if trust is not configured correctly.

```bash
./install_tools
```

For desktop Linux setups, install the optional GUI packages as part of the same step:

```bash
./install_tools --gui
```

**4. Reload Your Shell**

```bash
source ~/.profile && source ~/.bashrc
```

After reload:

```bash
z <dir>   # zoxide directory jump
yz        # launch Yazi in the current directory
```

> **Note on Windows Terminal:**
> `windows-terminal/settings.json` is **copied** (not symlinked) by the `link` script to:
> `%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json`
> because UWP apps break symlinks on auto-save.

-----

## ❓ FAQs (GNU Stow Guide)

<details>
<summary><b>Q1 - What does "stow --adopt" do?</b></summary>

The `--adopt` option in `GNU Stow` handles existing files in the target directory that would conflict with symlinks Stow is trying to create. Instead of failing or overwriting, it moves those files into the Stow package directory—effectively “adopting” them.

### How it works

**Scenario** You already have `~/.bashrc`, and you want Stow to manage your Bash config. Normally, Stow would refuse to overwrite it.

**Using `--adopt`**

When you run:

```bash
cd ~/.dotfiles
stow --adopt bash
````

Stow will:

1. Move `~/.bashrc` → `~/.dotfiles/bash/.bashrc`
2. Create a symlink:
   `~/.bashrc` → `~/.dotfiles/bash/.bashrc`

This preserves your existing config while bringing it under Stow management.

</details>

<br>

<details>
<summary><b>Q2 - If I run "stow --adopt bash", will my existing .bashrc overwrite my desired config?</b></summary>

Yes. `stow --adopt` moves the existing file into your package directory, replacing whatever is already there. So your current system config will overwrite your repo version.

You’ll need to manually merge or restore your preferred configuration afterward.

### Suggested workflow

1. **Back up your current config**

```bash
cp ~/.bashrc ~/.bashrc.bak
```

2. **Adopt existing file**

```bash
cd ~/.dotfiles
stow --adopt bash
```

3. **Restore or merge your desired config**

```bash
cp ~/.bashrc.bak ~/.dotfiles/bash/.bashrc
rm ~/.bashrc.bak
stow -R bash
```

For more complex setups, consider using a diff/merge tool instead of overwriting.

</details>

<br>

<details>
<summary><b>Q3 - Why use "stow -R" if symlinks already reflect changes automatically?</b></summary>

You're right: if a symlink exists, editing the source file updates the target automatically. However, `stow -R` (restow) is useful in several situations:

### When to use `stow -R`

1. **Repository restructuring**
   If you move files or directories, restowing updates the symlinks.

2. **Fixing broken or missing symlinks**
   Recreates links that were deleted or corrupted.

3. **Adding new files**
   Ensures all files in the package are properly linked.

4. **Ensuring consistency**
   Rebuilds symlinks based on the current repo state.

### Command

```bash
cd ~/.dotfiles
stow -R bash
```

This removes existing symlinks and recreates them cleanly.

</details>

<br>

<details>
<summary><b>Q4 - What if I add a new file and run "stow" instead of "stow -R"?</b></summary>

Running `stow bash` (without `-R`) will still create symlinks for any **new files**.

### Behavior comparison

* **`stow bash`**

  * Creates symlinks only for files that don’t already have them
  * Leaves existing symlinks untouched

* **`stow -R bash`**

  * Removes all symlinks for the package
  * Recreates them from scratch

### Conclusion

* Use `stow` → when adding new files
* Use `stow -R` → when restructuring or fixing issues

In most cases, plain `stow` is sufficient.

</details>
