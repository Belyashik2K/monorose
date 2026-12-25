#!/bin/bash
set -euo pipefail

# Create demo user with Zsh as default shell (disposable local sandbox only)
zsh_path="$(command -v zsh)"
sudo_group=""
if getent group sudo >/dev/null 2>&1; then
    sudo_group="sudo"
elif getent group wheel >/dev/null 2>&1; then
    sudo_group="wheel"
fi
if [[ -n "$sudo_group" ]]; then
    useradd -m -s "$zsh_path" -G "$sudo_group" demo
else
    useradd -m -s "$zsh_path" demo
fi
echo 'demo:demo' | chpasswd
mkdir -p /etc/sudoers.d
echo 'demo ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/demo
chmod 0440 /etc/sudoers.d/demo

# Configure root shell so `sudo -i` demonstrates red root highlighting
chsh -s "$zsh_path" root || true
cat > /root/.zshrc << 'EOF'
# Root overrides can go here; defaults come from /etc/zsh/zshrc
EOF

# Seed sample projects, fake .venv, history, and zoxide DB for immediate testing
su - demo -s /bin/bash -c '
set -euo pipefail
mkdir -p ~/.config ~/projects/demo-app/.venv/bin ~/projects/infra/traefik ~/projects/monitoring/uptime-kuma

cat > ~/projects/demo-app/.venv/bin/activate << "EOF"
export VIRTUAL_ENV="$HOME/projects/demo-app/.venv"
deactivate() {
    unset VIRTUAL_ENV
    unset -f deactivate
}
EOF
cat > ~/projects/demo-app/.gitignore << "EOF"
.venv/
EOF

cat > ~/.zshrc << "EOF"
# User overrides can go here; defaults come from /etc/zsh/zshrc
EOF

cat > ~/.zsh_history << "EOF"
: 1735000001:0;docker compose ps
: 1735000002:0;docker compose up -d --build
: 1735000003:0;docker compose logs -f --tail=100 api
: 1735000004:0;docker stats --no-stream
: 1735000005:0;systemctl status docker --no-pager
: 1735000006:0;journalctl -u ssh -n 50 --no-pager
: 1735000007:0;git pull --ff-only
: 1735000008:0;git status -sb
: 1735000009:0;nano compose.yaml
: 1735000010:0;bat compose.yaml
: 1735000011:0;sudo apt update && sudo apt upgrade
: 1735000012:0;ip -br a
: 1735000013:0;ss -tulpn
: 1735000014:0;btop
: 1735000015:0;df
EOF

cd ~/projects/demo-app
git init -q -b main
git config user.name "Demo Owner"
git config user.email "demo@monorose.local"

cat > compose.yaml << "EOF"
services:
  api:
    image: ghcr.io/example/demo-api:latest
    restart: unless-stopped
    ports:
      - "127.0.0.1:8000:8000"
    environment:
      DATABASE_URL: postgresql://demo:secret@postgres:5432/demo
      REDIS_URL: redis://redis:6379/0
    depends_on:
      - postgres
      - redis

  postgres:
    image: postgres:17-alpine
    restart: unless-stopped
    volumes:
      - pgdata:/var/lib/postgresql/data

  redis:
    image: redis:7-alpine
    restart: unless-stopped

volumes:
  pgdata:
EOF

cat > app.py << "EOF"
from fastapi import FastAPI

app = FastAPI(title="Demo API")


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok", "host": "monorose-demo"}
EOF

cat > Taskfile.yml << "EOF"
version: "3"

tasks:
  up:
    cmds:
      - docker compose up -d
  logs:
    cmds:
      - docker compose logs -f --tail=100
EOF

git add compose.yaml app.py Taskfile.yml .gitignore
git commit -q -m "feat(api): add initial compose stack"
git checkout -q -b feat/health-metrics

cat >> app.py << "EOF"


@app.get("/metrics")
def metrics() -> dict[str, int]:
    return {"uptime_seconds": 3600}
EOF
echo "# Draft deployment notes" > notes.md

cat > ~/projects/infra/traefik/traefik.yml << "EOF"
entryPoints:
  websecure:
    address: ":443"
providers:
  docker:
    exposedByDefault: false
EOF

cat > ~/projects/monitoring/uptime-kuma/compose.yaml << "EOF"
services:
  uptime-kuma:
    image: louislam/uptime-kuma:1
    restart: unless-stopped
    ports:
      - "127.0.0.1:3001:3001"
EOF

zoxide add ~/projects/demo-app
zoxide add ~/projects/infra/traefik
zoxide add ~/projects/monitoring/uptime-kuma
'

cat > /etc/skel/.zshrc << 'EOF'
# User overrides can go here; defaults come from /etc/zsh/zshrc
EOF
