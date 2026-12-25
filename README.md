# monorose

Warm-monochrome terminal environment with a single pastel-rose accent (`#f5849a`) for **macOS** and **Linux** (Debian, Ubuntu, and other Unix-like systems).

Built on **Zsh + Starship + Rust CLI tools** (`eza`, `bat`, `fd`, `ripgrep`, `fzf`, `zoxide`, `git-delta`, `duf`, `btop`), designed to install system-wide for all users, work offline after installation, and stay crisp across Termius, PyCharm, and native macOS terminals without relying on fragile Powerline glyphs.

## Visual design

- **Base palette (90%):** warm charcoal (`#0e0e0e` / `#222220`), warm off-white (`#f2f2ee`), muted grey (`#a8a8a2` / `#7a7a73`).
- **Single accent (10%):** pastel rose (`#f5849a`) on prompt frame arrow, host mark, Git status counters, `fzf`, and `eza` highlights.
- **Prompt layout:** two-line rounded frame (`╭─` / `╰─❯`), dynamic `user@host` (bright red `root`), full path from `~`, readable Git counters (`~1 ?1 +1`), active Python `.venv` indicator only when activated, command duration (`>2s`), exit code on failure (`✗ 127`), quiet right-aligned clock.

## Try it locally in Docker

Requires Docker with Compose v2 on macOS / Linux (builds a Debian 13 sandbox):

```sh
docker compose -f demo/compose.yaml up -d --build
```

Connect via **SSH (Termius / ssh)**:
- Host: `127.0.0.1`, Port: `2222`, User: `demo`, Password: `demo`

Or open directly in your terminal:
```sh
docker compose -f demo/compose.yaml exec -u demo -w /home/demo/projects/demo-app shell zsh -l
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

- `config/` — system-wide terminal configuration (`starship.toml`, `zshrc`, `gitconfig`, `bin/monorose-banner`)
- `demo/` — disposable Debian 13 Docker sandbox built directly from `config/`
