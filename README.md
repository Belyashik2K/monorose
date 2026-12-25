<div align="center">

# monorose

**Warm-monochrome terminal environment with a single pastel-rose accent (`#f5849a`) for macOS and Linux.**

[![CI](https://github.com/Belyashik2K/monorose/actions/workflows/ci.yml/badge.svg)](https://github.com/Belyashik2K/monorose/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/Belyashik2K/monorose?label=release&labelColor=171716&color=f5849a)](https://github.com/Belyashik2K/monorose/releases/latest)
![Platforms](https://img.shields.io/badge/platforms-macOS%20%7C%20Linux%20%7C%20WSL2-222220?labelColor=171716&color=a8a8a2)
![Shell](https://img.shields.io/badge/shell-Zsh%20%2B%20Starship-222220?labelColor=171716&color=a8a8a2)
[![License: MIT](https://img.shields.io/badge/license-MIT-222220?labelColor=171716&color=a8a8a2)](LICENSE)

<br />

<img src="assets/preview.gif" alt="monorose terminal preview" width="880" />

</div>

## Highlights

- **90% warm monochrome + 10% single accent:** charcoal surfaces (`#0e0e0e`), warm off-white text (`#f2f2ee`), and one pastel-rose accent (`#f5849a`) — no RGB rainbow and no fragile Powerline rounded caps.
- **Automatic OS icons:** detects macOS, Debian, Ubuntu, Arch, Fedora, Alpine, NixOS, FreeBSD, OpenBSD, and more out of the box, with a `nf-md-rodent` fallback and instant override via `MONOROSE_MARK`.
- **Two install modes, one config:** `--user` (default on macOS and non-root Linux, preserves your existing `~/.zshrc` and `~/.gitconfig`) and `--system` (all users on Linux servers, including `root`, plus `--offline` for rootfs / image builds).
- **Offline by design:** zero network calls after installation — no Oh My Zsh, no plugin managers downloading code on shell startup.
- **SSH status banner:** colored Braille rose (`24×9`) with memory/disk progress bars, load, IP, previous `last` login, Docker counts, and system alerts (`reboot required`, failed systemd units). Shown automatically on SSH login only (silences default MOTD via `~/.hushlogin`), and anytime manually via `ff`.

## Quick Start

> **Font requirement:** install and select any **Nerd Font** in your terminal emulator (recommended: **JetBrainsMono Nerd Font** or **MesloLGS NF**).

### macOS (Homebrew, user-level)

```sh
curl -fsSL https://raw.githubusercontent.com/Belyashik2K/monorose/main/install.sh | bash -s -- --user
```

### Linux (Debian 12–13, Ubuntu 22.04–26.04, Arch Linux, WSL2)

```sh
# System-wide for all users (including root)
curl -fsSL https://raw.githubusercontent.com/Belyashik2K/monorose/main/install.sh | sudo bash -s -- --system

# User-level only (no system-wide shell/gitconfig changes)
curl -fsSL https://raw.githubusercontent.com/Belyashik2K/monorose/main/install.sh | bash -s -- --user
```

### From a local clone (including offline mode)

```sh
git clone https://github.com/Belyashik2K/monorose.git
cd monorose

./install.sh --user                   # macOS or Linux user-level
sudo ./install.sh --system            # Linux system-wide
sudo ./install.sh --system --offline  # copy configs only, no network / package manager
```

### Installer flags

| Flag | Description |
| --- | --- |
| `--user` | Install into `~/.config/monorose/` and `~/.local/bin/`, hook `~/.zshrc` and `~/.gitconfig` (with timestamped backups). |
| `--system` | Install system-wide on Linux (`/etc/zsh/zshrc`, `/etc/starship.toml`, `/etc/monorose/gitconfig`, `/usr/local/bin/monorose-banner`, `/etc/skel/`). |
| `--offline` | Copy configs only from local `config/` without touching the network or package managers (implies `--no-packages` and `--no-chsh`). |
| `--no-packages` | Skip `brew` / `apt` / `pacman` package installation. |
| `--mark <value>` | Set a persistent host badge override (`~/.config/monorose/mark` or `/etc/monorose-mark`). |
| `--keep-motd` | Do not create `~/.hushlogin` (keep the default system MOTD). |
| `--no-chsh` | Do not change the login shell to `zsh`. |
| `--dry-run` | Print planned actions without modifying files. |

To re-apply updated configs later without reinstalling packages:

```sh
./install.sh --user --offline        # or: sudo ./install.sh --system --offline
```

## Supported Systems

| System | Package source | Notes |
| --- | --- | --- |
| **macOS** (Apple Silicon & Intel) | Homebrew (`--user`) | Preserves existing `~/.zshrc` and `~/.gitconfig` via backups and non-destructive hooks. |
| **Debian 13** (`trixie`) | `apt` | All tools available directly from `apt`. |
| **Debian 12** (`bookworm`) | `apt` + pinned GitHub binaries | Missing `starship`, `eza`, `git-delta` are installed with **SHA-256 verification** (`x86_64` & `aarch64`). |
| **Ubuntu 26.04 LTS** | `apt` | All tools available directly from `apt`. |
| **Ubuntu 24.04 LTS** | `apt` + pinned `starship` | `starship` installed with **SHA-256 verification** (`x86_64` & `aarch64`); all other tools from `apt`. |
| **Ubuntu 22.04 LTS** | `apt` + pinned GitHub binaries | `starship`, `eza`, `git-delta` installed with **SHA-256 verification** (`x86_64` & `aarch64`). |
| **Arch Linux** | `pacman` | All tools available from official repositories. |

## Included Toolset & Shortcuts

| Tool | Alias / Key | Role |
| --- | --- | --- |
| `starship` | prompt | Two-line frame (`╭─` / `╰─❯`), OS badge, Git counters (`~1 ?1 +1`), active `.venv`, exit code, right-aligned clock. |
| `eza` | `ls`, `ll`, `lla`, `lt` | Warm-monochrome file lists and trees with Nerd Font icons and Git status. |
| `bat` | `bat` | Syntax-highlighted file viewer (`TwoDark`, no paging). |
| `fd` / `ripgrep` | `fd`, `rg` | Fast file and text search (`fdfind` aliased to `fd` on Debian/Ubuntu). |
| `fzf` | `Ctrl+R`, `Ctrl+T` | Monochrome fuzzy history and file search with `#f5849a` highlights. |
| `zoxide` | `z <dir>` | Smart directory jumper. |
| `git-delta` | `gd`, `gs`, `gl` | Clean dark syntax-highlighted Git diffs (only linked when `delta` is installed). |
| `duf` / `btop` | `df`, `btop` | Disk usage overview and system monitor. |
| `monorose-banner` | `ff` | Colored Braille rose + system/memory/disk/net/last/docker/alerts banner (collapses cleanly below 100 columns). |
| `zsh-autosuggestions` & `zsh-syntax-highlighting` | automatic | Muted inline suggestions (`#5e5b55`) and calm command highlighting. |

## Customization

### Host badge override

Precedence: `MONOROSE_MARK` env var > `~/.config/monorose/mark` > `/etc/monorose-mark` > automatic OS icon > `nf-md-rodent` fallback.

```sh
# Temporary override in the current session (updates prompt immediately)
export MONOROSE_MARK="prod"
unset MONOROSE_MARK

# Persistent override
printf 'prod\n' > ~/.config/monorose/mark     # user-level
echo prod | sudo tee /etc/monorose-mark       # system-wide
```

### Banner visibility

```sh
export MONOROSE_BANNER=auto    # default: once on fresh SSH login shells
export MONOROSE_BANNER=always  # show once on every fresh local terminal too
export MONOROSE_BANNER=never   # disable automatic banner (manual `ff` still works)
```

### Color palette

| Role | Hex |
| --- | --- |
| Background / surfaces | `#0e0e0e` · `#171716` · `#222220` |
| Borders / dividers | `#2b2b29` · `#3a3a37` · `#47453f` |
| Text (primary / secondary / muted / quiet) | `#f2f2ee` · `#a8a8a2` · `#7a7a73` · `#5e5b55` |
| Accent (pastel rose) | `#f5849a` |
| Status (success / error & `root`) | `#9be15d` · `#ff6b6b` / `#e54856` |

## Try it in Docker

Requires Docker with Compose v2 (works on macOS, Linux, and Windows). The `demo/` setup builds real **Debian**, **Ubuntu**, and **Arch Linux** sandboxes through `install.sh` with a sample Git repo, `.venv`, and pre-seeded `zoxide` history.

```sh
# Interactive shell preview
docker compose -f demo/compose.yaml run --rm -u demo debian zsh -l
docker compose -f demo/compose.yaml run --rm -u demo ubuntu zsh -l
docker compose -f demo/compose.yaml run --rm -u demo arch zsh -l
```

*(Select other base images with `DEBIAN_IMAGE=debian:12-slim`, `UBUNTU_IMAGE=ubuntu:22.04`, `UBUNTU_IMAGE=ubuntu:26.04`, or `ARCH_IMAGE=archlinux:latest` on `x86_64`.)*

Start persistent SSH sandboxes (`127.0.0.1` ports `2222` Debian, `2223` Ubuntu, `2224` Arch; user/password `demo`/`demo`):

```sh
docker compose -f demo/compose.yaml up -d --build
docker compose -f demo/compose.yaml down
```

### Development & tests

```sh
# Automated installer test suite (local isolated HOME + all 6 Docker distros)
./tests/test-install.sh all   # or: local | debian12 | debian13 | ubuntu22 | ubuntu24 | ubuntu26 | arch

# Regenerate assets/preview.gif (requires charmbracelet/vhs)
vhs demo/preview.tape
```

Optional [Task](https://taskfile.dev/) shortcuts are available in `Taskfile.yml` (`task install`, `task update`, `task demo:debian`, `task demo:ubuntu`, `task demo:arch`, `task test`).

## Repository structure

- `install.sh` — cross-platform installer for macOS and Linux (`--user`, `--system`, `--offline`, SHA-256 verification)
- `config/` — unified terminal configuration (`starship.toml`, `zshrc`, `gitconfig`, `bin/monorose-banner`)
- `demo/` — multi-distro Docker sandbox (`Dockerfile`, `compose.yaml`, `setup-demo.sh`) and reproducible `preview.tape`
- `tests/` — automated local and multi-distro Docker test suite (`test-install.sh`)
- `.github/workflows/ci.yml` — parallel GitHub Actions CI (`shellcheck`, syntax/TOML checks, 6 Linux distros + macOS)
- `Taskfile.yml` — optional local shortcuts

## License

[MIT](LICENSE)
