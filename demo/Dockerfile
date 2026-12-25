# syntax=docker/dockerfile:1
ARG BASE_IMAGE=debian:trixie-slim
FROM ${BASE_IMAGE}

ENV DEBIAN_FRONTEND=noninteractive

# Install sandbox-only utilities (openssh, sudo, locales, basic CLI) per distro family
RUN set -eux; \
    if command -v apt-get >/dev/null 2>&1; then \
        apt-get update && apt-get install -y --no-install-recommends \
            ca-certificates \
            locales \
            openssh-server \
            sudo \
            tmux \
            nano \
            less \
            procps \
            iproute2 \
            curl \
        && sed -i 's/# en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen \
        && locale-gen \
        && rm -rf /var/lib/apt/lists/*; \
    elif command -v pacman >/dev/null 2>&1; then \
        pacman_args="-Sy --needed --noconfirm"; \
        if pacman --disable-sandbox --version >/dev/null 2>&1; then \
            pacman_args="--disable-sandbox ${pacman_args}"; \
        fi; \
        pacman ${pacman_args} \
            ca-certificates \
            openssh \
            sudo \
            tmux \
            nano \
            less \
            procps-ng \
            iproute2 \
            curl; \
        sed -i 's/#en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen || true; \
        locale-gen || true; \
    else \
        echo "Unsupported base image" >&2; exit 1; \
    fi

ENV LANG=en_US.UTF-8 \
    LC_ALL=en_US.UTF-8

# Install monorose system-wide using the real installer
COPY install.sh /tmp/monorose-src/install.sh
COPY config /tmp/monorose-src/config
COPY demo/setup-demo.sh /usr/local/sbin/setup-demo.sh

RUN chmod 0755 /tmp/monorose-src/install.sh /usr/local/sbin/setup-demo.sh \
    && /tmp/monorose-src/install.sh --system --source /tmp/monorose-src \
    && /usr/local/sbin/setup-demo.sh \
    && rm -rf /tmp/monorose-src /usr/local/sbin/setup-demo.sh

# Local sandbox SSH config (bound only to 127.0.0.1 via demo/compose.yaml)
RUN mkdir -p /run/sshd /etc/ssh/sshd_config.d \
    && ssh-keygen -A \
    && printf '%s\n' \
        'PasswordAuthentication yes' \
        'KbdInteractiveAuthentication no' \
        'PermitRootLogin no' \
        'PrintMotd no' \
        'AcceptEnv LANG LC_* COLORTERM' \
        > /etc/ssh/sshd_config.d/99-monorose-demo.conf

EXPOSE 22
CMD ["/usr/sbin/sshd", "-D", "-e"]
