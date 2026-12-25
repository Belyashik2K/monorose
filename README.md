# monorose

Warm-monochrome terminal environment with a single pastel-rose accent (`#f5849a`) for **macOS** and **Linux** (Debian, Ubuntu, and other Unix-like systems).

Built on **Zsh + Starship + Rust CLI tools** (`eza`, `bat`, `fd`, `ripgrep`, `fzf`, `zoxide`, `git-delta`, `duf`, `btop`), supporting both user-level (`--user`, default on macOS) and system-wide (`--system`, Linux servers / offline image builds) installation, working offline after setup, and staying crisp across terminals without fragile Powerline glyphs.

## Visual design

- **Base palette (90%):** warm charcoal (`#0e0e0e` / `#222220`), warm off-white (`#f2f2ee`), muted grey (`#a8a8a2` / `#7a7a73`).
- **Single accent (10%):** pastel rose (`#f5849a`) on prompt frame arrow, host mark, Git status counters, `fzf`, and `eza` highlights.
- **Prompt layout:** two-line rounded frame (`╭─` / `╰─❯`), automatic OS Nerd Font icon (with `nf-md-rodent` fallback and optional `MONOROSE_MARK` override), dynamic `user@host` (bright red `root`), full path from `~`, readable Git counters (`~1 ?1 +1`), active Python `.venv` indicator only when activated, command duration (`>2s`), exit code on failure (`✗ 127`), quiet right-aligned clock.

## Installation

Requires a **Nerd Font** (recommended: JetBrainsMono Nerd Font or MesloLGS NF) in your terminal emulator.

### macOS (Homebrew, user-level)

```sh
./install.sh --user
```

### Linux (Debian 12–13, Ubuntu 22.04–26.04, Arch Linux)

```sh
# System-wide (all users, including root; creates ~/.hushlogin to replace default MOTD)
sudo ./install.sh --system

# User-level only
./install.sh --user

# Offline config copy (no network, no package manager; useful for image builds)
sudo ./install.sh --system --offline

# Custom host badge override (replaces automatic OS icon)
sudo ./install.sh --system --mark prod
```

Useful flags: `--dry-run`, `--no-packages`, `--keep-motd`, `--no-chsh`, `--help`.

## Try it locally in Docker

Requires Docker with Compose v2 on macOS / Linux. The `demo/` setup supports **Debian**, **Ubuntu**, and **Arch Linux** using the real `install.sh` installer.

### Interactive shell preview

```sh
# Debian 13 (or pass DEBIAN_IMAGE=debian:12-slim)
docker compose -f demo/compose.yaml run --rm -u demo debian zsh -l

# Ubuntu 24.04 (or pass UBUNTU_IMAGE=ubuntu:22.04 / ubuntu:26.04)
docker compose -f demo/compose.yaml run --rm -u demo ubuntu zsh -l

# Arch Linux (uses menci/archlinuxarm:latest by default; set ARCH_IMAGE=archlinux:latest on x86_64)
docker compose -f demo/compose.yaml run --rm -u demo arch zsh -l
```

If you have [Task](https://taskfile.dev/) installed, optional shortcuts are available in `Taskfile.yml`:
```sh
task demo:debian   # or demo:debian12, demo:ubuntu, demo:ubuntu22, demo:ubuntu26, demo:arch
task test          # run the full automated installer test suite
```

### Persistent SSH sandbox (Debian / Ubuntu / Arch)

```sh
docker compose -f demo/compose.yaml up -d --build debian
```

Connect via **SSH (Termius / ssh)**:
- Host: `127.0.0.1`, Port: `2222` (`debian`), `2223` (`ubuntu`), `2224` (`arch`), User: `demo`, Password: `demo`

Or open directly in a running container:
```sh
docker compose -f demo/compose.yaml exec -u demo -w /home/demo/projects/demo-app debian zsh -l
```

Inside the demo:
- `z demo-app` — jump to the sample Git project (`zoxide`)
- `source .venv/bin/activate` / `deactivate` — test the quiet `.venv` prompt indicator
- `ll` / `lt` — monochrome file list and tree with icons (`eza`)
- `bat compose.yaml` / `gd` — syntax preview and Git diff (`bat`, `git-delta`)
- `Ctrl+R` — interactive fuzzy history search (`fzf`)
- `false` — inspect error state (`✗ 1`)
- `sudo -i` — inspect red `root` highlighting (`exit` to return)

Stop and remove the demo container:
```sh
docker compose -f demo/compose.yaml down
```

## Repository structure

- `install.sh` — cross-platform installer for macOS (Homebrew) and Linux (`apt` / `pacman`, `--user`, `--system`, `--offline`)
- `config/` — cross-platform terminal configuration (`starship.toml`, `zshrc`, `gitconfig`, `bin/monorose-banner`)
- `demo/` — multi-distro Docker sandbox (`debian`, `ubuntu`, `arch`) built through `install.sh`
- `tests/` — automated installer test suite (`test-install.sh`) across macOS and Docker distros
- `Taskfile.yml` — optional shortcuts for local demo containers and test targets
