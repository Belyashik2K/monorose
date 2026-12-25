# syntax=docker/dockerfile:1
FROM debian:trixie-slim

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    locales \
    openssh-server \
    sudo \
    zsh \
    zsh-autosuggestions \
    zsh-syntax-highlighting \
    starship \
    eza \
    bat \
    fd-find \
    ripgrep \
    fzf \
    zoxide \
    git \
    git-delta \
    btop \
    duf \
    tmux \
    nano \
    less \
    procps \
    iproute2 \
    curl \
    && sed -i 's/# en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen \
    && locale-gen \
    && rm -rf /var/lib/apt/lists/*

ENV LANG=en_US.UTF-8 \
    LC_ALL=en_US.UTF-8

# Install system-wide monorose configs directly from config/
COPY config/starship.toml /etc/starship.toml
COPY config/zshrc /etc/zsh/zshrc
COPY config/gitconfig /etc/gitconfig
COPY config/bin/monorose-banner /usr/local/bin/monorose-banner
COPY demo/setup-demo.sh /usr/local/sbin/setup-demo.sh

RUN chmod 0755 /usr/local/bin/monorose-banner /usr/local/sbin/setup-demo.sh \
    && /usr/local/sbin/setup-demo.sh \
    && rm -f /usr/local/sbin/setup-demo.sh

# Local sandbox SSH config (bound only to 127.0.0.1 via demo/compose.yaml)
RUN mkdir -p /run/sshd \
    && printf '%s\n' \
        'PasswordAuthentication yes' \
        'KbdInteractiveAuthentication no' \
        'PermitRootLogin no' \
        'PrintMotd no' \
        'AcceptEnv LANG LC_* COLORTERM' \
        > /etc/ssh/sshd_config.d/99-monorose-demo.conf

EXPOSE 22
CMD ["/usr/sbin/sshd", "-D", "-e"]
