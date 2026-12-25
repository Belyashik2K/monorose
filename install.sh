#!/usr/bin/env bash
set -euo pipefail

# monorose installer · macOS (Homebrew) & Linux (Debian 13, Ubuntu 24.04, Arch)
# Compatible with Bash 3.2+ (default /bin/bash on macOS) and GNU Bash 5+.

MONOROSE_REPO="${MONOROSE_REPO:-Belyashik2K/monorose}"
MONOROSE_REF="${MONOROSE_REF:-main}"

# Pinned official releases for distros where tools are missing from native repos
# (e.g. Debian 12, Ubuntu 22.04, Ubuntu 24.04)
STARSHIP_VERSION="v1.28.1"
STARSHIP_SHA256_X86_64="e37c84a07c3ed34da273934c2474380ddac1f1c67a6593051e8a938b04e3e168"
STARSHIP_SHA256_AARCH64="d75976c3c9dc52da148657e7615ac04f7aa93ae0c87e5c67cd938e252812bdb4"

EZA_VERSION="v0.23.5"
EZA_SHA256_X86_64="e06eebab74b73d6b7d51a796a353824b001bea82df077706382e100815d28904"
EZA_SHA256_AARCH64="40b87ae8628aa2ff0f0d2dc24ab52f689631366385c3da630bae745671fd71ec"

DELTA_VERSION="0.25.0"
DELTA_SHA256_X86_64="40a419159a6edcc8f8e23cdb68c7cbc6bb3648410e3d0261f680894ce57e9960"
DELTA_SHA256_AARCH64="116f1fc17f8eb68a41c2fb80222b6a5ff6c864403b224b7da71eb98264df6db8"

MODE=""
OFFLINE=0
NO_PACKAGES=0
KEEP_MOTD=0
NO_CHSH=0
DRY_RUN=0
MARK_VALUE=""
MARK_SET=0
SOURCE_DIR=""
TMP_DIR=""

log()  { printf '[monorose] %s\n' "$*"; }
warn() { printf '[monorose] warning: %s\n' "$*" >&2; }
die()  { printf '[monorose] error: %s\n' "$*" >&2; exit 1; }

cleanup() {
    if [[ -n "$TMP_DIR" && -d "$TMP_DIR" ]]; then
        rm -rf "$TMP_DIR"
    fi
}
trap cleanup EXIT

usage() {
    cat << 'EOF'
Usage: install.sh [OPTIONS]

Install the monorose terminal environment on macOS or Linux.

Options:
  --user            Install for the current user (~/.config/monorose, ~/.local/bin)
                    Default on macOS and non-root Linux.
  --system          Install system-wide on Linux (/etc/zsh/zshrc, /etc/starship.toml,
                    /etc/monorose/gitconfig, /usr/local/bin/monorose-banner).
                    Default on Linux when run as root.
  --offline         Do not access the network; copy configs only from local config/.
                    Implies --no-packages and --no-chsh.
  --no-packages     Skip installing packages via brew/apt/pacman.
  --mark <value>    Set a custom host badge override (replaces auto OS icon).
  --keep-motd       Do not create ~/.hushlogin (or /etc/skel/.hushlogin in --system).
  --no-chsh         Do not change the login shell to zsh.
  --source <dir>    Path to repository root containing config/.
  --dry-run         Print actions without modifying the system.
  -h, --help        Show this help message.
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --user)        MODE="user" ;;
        --system)      MODE="system" ;;
        --offline)     OFFLINE=1; NO_PACKAGES=1; NO_CHSH=1 ;;
        --no-packages) NO_PACKAGES=1 ;;
        --keep-motd)   KEEP_MOTD=1 ;;
        --no-chsh)     NO_CHSH=1 ;;
        --dry-run)     DRY_RUN=1 ;;
        --mark)
            [[ $# -ge 2 ]] || die "--mark requires a value"
            MARK_VALUE="$2"
            MARK_SET=1
            shift
            ;;
        --source)
            [[ $# -ge 2 ]] || die "--source requires a directory path"
            SOURCE_DIR="$2"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            die "unknown option: $1 (use --help)"
            ;;
    esac
    shift
done

OS_UNAME="$(uname -s 2>/dev/null || echo Unknown)"
IS_ROOT=0
if [[ "$(id -u)" -eq 0 ]]; then
    IS_ROOT=1
fi

if [[ -z "$MODE" ]]; then
    if [[ "$OS_UNAME" == "Darwin" ]]; then
        MODE="user"
    elif [[ "$IS_ROOT" -eq 1 ]]; then
        MODE="system"
    else
        MODE="user"
    fi
fi

if [[ "$OS_UNAME" == "Darwin" && "$MODE" == "system" ]]; then
    die "--system installation is only supported on Linux; use --user on macOS"
fi

if [[ "$MODE" == "system" && "$IS_ROOT" -ne 1 && "$DRY_RUN" -ne 1 ]]; then
    if ! command -v sudo >/dev/null 2>&1; then
        die "--system requires root privileges (run as root or install sudo)"
    fi
fi

run_cmd() {
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] %s\n' "$*"
        return 0
    fi
    "$@"
}

run_root() {
    if [[ "$DRY_RUN" -eq 1 ]]; then
        if [[ "$IS_ROOT" -eq 1 ]]; then
            printf '[dry-run] %s\n' "$*"
        else
            printf '[dry-run] sudo %s\n' "$*"
        fi
        return 0
    fi
    if [[ "$IS_ROOT" -eq 1 ]]; then
        "$@"
    else
        sudo "$@"
    fi
}

read_os_release_field() {
    local key="$1" line="" val=""
    [[ -r /etc/os-release ]] || return 1
    while IFS= read -r line; do
        case "$line" in
            "${key}="*)
                val="${line#"${key}="}"
                val="${val#\"}"
                val="${val%\"}"
                val="${val#\'}"
                val="${val%\'}"
                printf '%s' "$val"
                return 0
                ;;
        esac
    done < /etc/os-release
    return 1
}

resolve_source_dir() {
    if [[ -n "$SOURCE_DIR" ]]; then
        [[ -d "${SOURCE_DIR}/config" ]] || die "config/ directory not found in --source ${SOURCE_DIR}"
        return 0
    fi

    local script_dir=""
    if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
        script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
        if [[ -d "${script_dir}/config" ]]; then
            SOURCE_DIR="$script_dir"
            return 0
        fi
    fi

    if [[ "$OFFLINE" -eq 1 ]]; then
        die "--offline requires a local repository checkout (pass --source <dir>)"
    fi

    command -v curl >/dev/null 2>&1 || die "curl is required to download monorose configs"
    command -v tar >/dev/null 2>&1 || die "tar is required to extract monorose configs"

    local url="https://github.com/${MONOROSE_REPO}/archive/${MONOROSE_REF}.tar.gz"
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] download and extract %s\n' "$url"
        SOURCE_DIR="/tmp/monorose-dry-run"
        return 0
    fi

    TMP_DIR="$(mktemp -d)"
    log "Downloading monorose configs from ${MONOROSE_REPO} (${MONOROSE_REF})..."
    curl -fsSL "$url" -o "${TMP_DIR}/monorose.tar.gz"
    tar -xzf "${TMP_DIR}/monorose.tar.gz" -C "$TMP_DIR"
    local extracted=""
    for d in "${TMP_DIR}"/*; do
        if [[ -d "${d}/config" ]]; then
            extracted="$d"
            break
        fi
    done
    [[ -n "$extracted" ]] || die "downloaded archive does not contain config/"
    SOURCE_DIR="$extracted"
}

backup_file_user() {
    local target="$1"
    [[ -f "$target" ]] || return 0
    local stamp
    stamp="$(date +%Y%m%d-%H%M%S)"
    local bak="${target}.monorose.bak.${stamp}"
    log "Backing up ${target} -> ${bak}"
    run_cmd cp -p "$target" "$bak"
}

backup_file_root() {
    local target="$1"
    [[ -f "$target" ]] || return 0
    local stamp
    stamp="$(date +%Y%m%d-%H%M%S)"
    local bak="${target}.monorose.bak.${stamp}"
    log "Backing up ${target} -> ${bak}"
    run_root cp -p "$target" "$bak"
}

files_equal() {
    local a="$1" b="$2"
    [[ -f "$a" && -f "$b" ]] || return 1
    if command -v cmp >/dev/null 2>&1; then
        cmp -s "$a" "$b"
        return $?
    elif command -v sha256sum >/dev/null 2>&1; then
        [[ "$(sha256sum "$a" | awk '{print $1}')" == "$(sha256sum "$b" | awk '{print $1}')" ]]
        return $?
    elif command -v shasum >/dev/null 2>&1; then
        [[ "$(shasum -a 256 "$a" | awk '{print $1}')" == "$(shasum -a 256 "$b" | awk '{print $1}')" ]]
        return $?
    fi
    return 1
}

install_pinned_tarball() {
    local bin_name="$1" version="$2" filename="$3" url="$4" expected_sha="$5" dest_dir="$6" use_root="$7"

    if command -v "$bin_name" >/dev/null 2>&1; then
        log "${bin_name} is already installed ($(command -v "$bin_name"))"
        return 0
    fi

    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] download %s, verify SHA-256 (%s), install to %s/%s\n' "$url" "$expected_sha" "$dest_dir" "$bin_name"
        return 0
    fi

    command -v curl >/dev/null 2>&1 || die "curl is required to install ${bin_name}"
    command -v tar >/dev/null 2>&1 || die "tar is required to install ${bin_name}"
    command -v sha256sum >/dev/null 2>&1 || die "sha256sum is required to verify ${bin_name} checksum"

    local work_dir
    work_dir="$(mktemp -d)"
    log "Downloading ${bin_name} ${version} (${filename})..."
    curl -fsSL "$url" -o "${work_dir}/${filename}"

    log "Verifying SHA-256 checksum for ${filename}..."
    printf '%s  %s\n' "$expected_sha" "${work_dir}/${filename}" | sha256sum -c - >/dev/null \
        || { rm -rf "$work_dir"; die "SHA-256 verification failed for ${filename}"; }

    tar -xzf "${work_dir}/${filename}" -C "$work_dir"
    local extracted_bin=""
    extracted_bin="$(find "$work_dir" -type f -name "$bin_name" | head -n 1 || true)"
    [[ -n "$extracted_bin" ]] || { rm -rf "$work_dir"; die "binary '${bin_name}' not found inside ${filename}"; }

    if [[ "$use_root" -eq 1 ]]; then
        run_root install -d -m 0755 "$dest_dir"
        run_root install -m 0755 "$extracted_bin" "${dest_dir}/${bin_name}"
    else
        install -d -m 0755 "$dest_dir"
        install -m 0755 "$extracted_bin" "${dest_dir}/${bin_name}"
    fi
    rm -rf "$work_dir"
    log "Installed ${bin_name} ${version} to ${dest_dir}/${bin_name}"
}

install_starship_binary() {
    local dest_dir="$1" use_root="$2" arch filename sha
    arch="$(uname -m)"
    case "$arch" in
        x86_64|amd64)
            filename="starship-x86_64-unknown-linux-musl.tar.gz"
            sha="$STARSHIP_SHA256_X86_64"
            ;;
        aarch64|arm64)
            filename="starship-aarch64-unknown-linux-musl.tar.gz"
            sha="$STARSHIP_SHA256_AARCH64"
            ;;
        *) die "unsupported architecture for starship download: ${arch}" ;;
    esac
    install_pinned_tarball "starship" "$STARSHIP_VERSION" "$filename" \
        "https://github.com/starship/starship/releases/download/${STARSHIP_VERSION}/${filename}" \
        "$sha" "$dest_dir" "$use_root"
}

install_eza_binary() {
    local dest_dir="$1" use_root="$2" arch filename sha
    arch="$(uname -m)"
    case "$arch" in
        x86_64|amd64)
            filename="eza_x86_64-unknown-linux-musl.tar.gz"
            sha="$EZA_SHA256_X86_64"
            ;;
        aarch64|arm64)
            filename="eza_aarch64-unknown-linux-gnu.tar.gz"
            sha="$EZA_SHA256_AARCH64"
            ;;
        *) die "unsupported architecture for eza download: ${arch}" ;;
    esac
    install_pinned_tarball "eza" "$EZA_VERSION" "$filename" \
        "https://github.com/eza-community/eza/releases/download/${EZA_VERSION}/${filename}" \
        "$sha" "$dest_dir" "$use_root"
}

install_delta_binary() {
    local dest_dir="$1" use_root="$2" arch filename sha
    arch="$(uname -m)"
    case "$arch" in
        x86_64|amd64)
            filename="delta-${DELTA_VERSION}-x86_64-unknown-linux-musl.tar.gz"
            sha="$DELTA_SHA256_X86_64"
            ;;
        aarch64|arm64)
            filename="delta-${DELTA_VERSION}-aarch64-unknown-linux-gnu.tar.gz"
            sha="$DELTA_SHA256_AARCH64"
            ;;
        *) die "unsupported architecture for git-delta download: ${arch}" ;;
    esac
    install_pinned_tarball "delta" "$DELTA_VERSION" "$filename" \
        "https://github.com/dandavison/delta/releases/download/${DELTA_VERSION}/${filename}" \
        "$sha" "$dest_dir" "$use_root"
}

install_packages_macos() {
    local brew_bin=""
    if command -v brew >/dev/null 2>&1; then
        brew_bin="$(command -v brew)"
    elif [[ -x /opt/homebrew/bin/brew ]]; then
        brew_bin="/opt/homebrew/bin/brew"
    elif [[ -x /usr/local/bin/brew ]]; then
        brew_bin="/usr/local/bin/brew"
    else
        die "Homebrew is required on macOS (https://brew.sh) or pass --no-packages"
    fi

    local pkgs=(
        starship eza bat fd ripgrep fzf zoxide git-delta duf btop
        zsh-autosuggestions zsh-syntax-highlighting
    )
    log "Installing packages via Homebrew..."
    run_cmd env -u HOMEBREW_ASK NONINTERACTIVE=1 "$brew_bin" install "${pkgs[@]}"
}

install_packages_apt() {
    local wanted=(
        ca-certificates curl zsh zsh-autosuggestions zsh-syntax-highlighting
        starship eza bat fd-find ripgrep fzf zoxide git git-delta duf btop
    )
    local available=()
    local need_starship_bin=0
    local need_eza_bin=0
    local need_delta_bin=0

    log "Updating apt package index..."
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] apt-get update && apt-get install -y --no-install-recommends %s\n' "${wanted[*]}"
        printf '[dry-run] if starship/eza/git-delta are missing from apt, install pinned binaries with SHA-256 check\n'
        return 0
    fi

    if [[ "$IS_ROOT" -ne 1 ]] && ! command -v sudo >/dev/null 2>&1; then
        die "apt package installation requires root or sudo (or pass --no-packages)"
    fi

    run_root env DEBIAN_FRONTEND=noninteractive apt-get update -qq
    local pkg=""
    for pkg in "${wanted[@]}"; do
        if apt-cache show "$pkg" >/dev/null 2>&1; then
            available+=("$pkg")
        elif [[ "$pkg" == "starship" ]]; then
            need_starship_bin=1
        elif [[ "$pkg" == "eza" ]]; then
            need_eza_bin=1
        elif [[ "$pkg" == "git-delta" ]]; then
            need_delta_bin=1
        else
            warn "package '${pkg}' is not available in apt repositories; skipping"
        fi
    done

    if [[ "${#available[@]}" -gt 0 ]]; then
        log "Installing apt packages: ${available[*]}"
        run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${available[@]}"
    fi

    local bin_dest="/usr/local/bin" bin_root=1
    if [[ "$MODE" != "system" ]]; then
        bin_dest="${HOME}/.local/bin"
        bin_root=0
    fi

    if [[ "$need_starship_bin" -eq 1 ]]; then
        install_starship_binary "$bin_dest" "$bin_root"
    fi
    if [[ "$need_eza_bin" -eq 1 ]]; then
        install_eza_binary "$bin_dest" "$bin_root"
    fi
    if [[ "$need_delta_bin" -eq 1 ]]; then
        install_delta_binary "$bin_dest" "$bin_root"
    fi
}

install_packages_pacman() {
    local pkgs=(
        zsh zsh-autosuggestions zsh-syntax-highlighting
        starship eza bat fd ripgrep fzf zoxide git git-delta duf btop
    )
    if [[ "$DRY_RUN" -ne 1 && "$IS_ROOT" -ne 1 ]] && ! command -v sudo >/dev/null 2>&1; then
        die "pacman package installation requires root or sudo (or pass --no-packages)"
    fi
    log "Installing packages via pacman..."
    if [[ -f /.dockerenv || -f /run/.containerenv ]] && pacman --disable-sandbox --version >/dev/null 2>&1; then
        run_root pacman --disable-sandbox -Sy --needed --noconfirm "${pkgs[@]}"
        return 0
    fi
    if ! run_root pacman -Sy --needed --noconfirm "${pkgs[@]}"; then
        if [[ "$DRY_RUN" -eq 0 ]] && pacman --disable-sandbox --version >/dev/null 2>&1; then
            warn "pacman sandbox failed (container/chroot environment); retrying with --disable-sandbox"
            run_root pacman --disable-sandbox -Sy --needed --noconfirm "${pkgs[@]}"
        else
            return 1
        fi
    fi
}

install_packages() {
    if [[ "$NO_PACKAGES" -eq 1 ]]; then
        log "Skipping package installation (--no-packages / --offline)"
        return 0
    fi

    case "$OS_UNAME" in
        Darwin)
            install_packages_macos
            ;;
        Linux)
            if command -v apt-get >/dev/null 2>&1; then
                install_packages_apt
            elif command -v pacman >/dev/null 2>&1; then
                install_packages_pacman
            else
                die "unsupported Linux package manager (supported: apt, pacman); install dependencies manually and re-run with --no-packages"
            fi
            ;;
        *)
            die "unsupported OS for package installation: ${OS_UNAME} (use --no-packages)"
            ;;
    esac
}

install_configs_user() {
    local conf_dir="${XDG_CONFIG_HOME:-$HOME/.config}/monorose"
    local bin_dir="${HOME}/.local/bin"
    local zshrc_file="${HOME}/.zshrc"
    local gitconfig_file="${HOME}/.gitconfig"
    local include_path="${conf_dir}/gitconfig"
    if [[ -z "${XDG_CONFIG_HOME:-}" ]]; then
        # shellcheck disable=SC2088
        include_path="~/.config/monorose/gitconfig"
    fi

    log "Installing user-level configs into ${conf_dir} and ${bin_dir}..."
    run_cmd mkdir -p "$conf_dir" "$bin_dir"
    run_cmd cp "${SOURCE_DIR}/config/zshrc" "${conf_dir}/zshrc"
    run_cmd cp "${SOURCE_DIR}/config/starship.toml" "${conf_dir}/starship.toml"
    run_cmd cp "${SOURCE_DIR}/config/gitconfig" "${conf_dir}/gitconfig"
    run_cmd install -m 0755 "${SOURCE_DIR}/config/bin/monorose-banner" "${bin_dir}/monorose-banner"

    # Idempotently hook ~/.zshrc
    local marker_start="# >>> monorose >>>"
    local marker_end="# <<< monorose <<<"
    if [[ -f "$zshrc_file" ]] && grep -Fq "$marker_start" "$zshrc_file"; then
        log "${zshrc_file} already contains monorose hook"
    else
        if [[ -s "$zshrc_file" ]]; then
            backup_file_user "$zshrc_file"
        fi
        log "Adding monorose hook to ${zshrc_file}"
        if [[ "$DRY_RUN" -eq 1 ]]; then
            printf '[dry-run] append monorose source block to %s\n' "$zshrc_file"
        else
            {
                [[ -s "$zshrc_file" ]] && printf '\n'
                printf '%s\n' "$marker_start"
                printf '[ -r "${XDG_CONFIG_HOME:-$HOME/.config}/monorose/zshrc" ] && source "${XDG_CONFIG_HOME:-$HOME/.config}/monorose/zshrc"\n'
                printf '%s\n' "$marker_end"
            } >> "$zshrc_file"
        fi
    fi

    # Idempotently include gitconfig without overwriting user identity
    if [[ "$NO_PACKAGES" -eq 0 && "$DRY_RUN" -eq 0 ]] && ! command -v delta >/dev/null 2>&1 && [[ ! -x "${bin_dir}/delta" ]]; then
        warn "delta is not installed; skipping ${gitconfig_file} include so git pager stays functional"
    elif [[ -f "$gitconfig_file" ]] && grep -Fq "$include_path" "$gitconfig_file"; then
        log "${gitconfig_file} already includes ${include_path}"
    else
        if [[ -s "$gitconfig_file" ]]; then
            backup_file_user "$gitconfig_file"
        fi
        log "Adding [include] ${include_path} to ${gitconfig_file}"
        if [[ "$DRY_RUN" -eq 1 ]]; then
            printf '[dry-run] append [include] path = %s to %s\n' "$include_path" "$gitconfig_file"
        else
            {
                [[ -s "$gitconfig_file" ]] && printf '\n'
                printf '[include]\n'
                printf '    path = %s\n' "$include_path"
            } >> "$gitconfig_file"
        fi
    fi

    if [[ "$MARK_SET" -eq 1 ]]; then
        log "Writing host mark to ${conf_dir}/mark"
        if [[ "$DRY_RUN" -eq 1 ]]; then
            printf '[dry-run] write "%s" to %s/mark\n' "$MARK_VALUE" "$conf_dir"
        else
            printf '%s\n' "$MARK_VALUE" > "${conf_dir}/mark"
        fi
    fi

    if [[ "$KEEP_MOTD" -eq 0 ]]; then
        if [[ ! -e "${HOME}/.hushlogin" ]]; then
            log "Creating ${HOME}/.hushlogin to silence default system MOTD"
            run_cmd touch "${HOME}/.hushlogin"
        fi
    fi
}

install_configs_system() {
    local etc_zshrc="/etc/zsh/zshrc"
    local etc_starship="/etc/starship.toml"
    local etc_monorose_dir="/etc/monorose"
    local etc_gitconfig="/etc/gitconfig"
    local bin_target="/usr/local/bin/monorose-banner"
    local include_path="${etc_monorose_dir}/gitconfig"

    log "Installing system-wide configs into /etc and /usr/local/bin..."
    run_root install -d -m 0755 /etc/zsh "$etc_monorose_dir" /usr/local/bin /etc/skel

    if [[ -f "$etc_zshrc" ]] && ! files_equal "${SOURCE_DIR}/config/zshrc" "$etc_zshrc"; then
        backup_file_root "$etc_zshrc"
    fi
    run_root install -m 0644 "${SOURCE_DIR}/config/zshrc" "$etc_zshrc"

    if [[ -f "$etc_starship" ]] && ! files_equal "${SOURCE_DIR}/config/starship.toml" "$etc_starship"; then
        backup_file_root "$etc_starship"
    fi
    run_root install -m 0644 "${SOURCE_DIR}/config/starship.toml" "$etc_starship"

    run_root install -m 0644 "${SOURCE_DIR}/config/gitconfig" "$include_path"
    if [[ "$NO_PACKAGES" -eq 0 && "$DRY_RUN" -eq 0 ]] && ! command -v delta >/dev/null 2>&1 && [[ ! -x /usr/local/bin/delta ]]; then
        warn "delta is not installed; skipping ${etc_gitconfig} include so git pager stays functional"
    elif [[ -f "$etc_gitconfig" ]] && grep -Fq "$include_path" "$etc_gitconfig"; then
        log "${etc_gitconfig} already includes ${include_path}"
    else
        if [[ -s "$etc_gitconfig" ]]; then
            backup_file_root "$etc_gitconfig"
        fi
        log "Adding [include] ${include_path} to ${etc_gitconfig}"
        if [[ "$DRY_RUN" -eq 1 ]]; then
            printf '[dry-run] append [include] path = %s to %s\n' "$include_path" "$etc_gitconfig"
        else
            local tmp_git
            tmp_git="$(mktemp)"
            if [[ -s "$etc_gitconfig" ]]; then
                cat "$etc_gitconfig" > "$tmp_git"
                printf '\n' >> "$tmp_git"
            fi
            printf '[include]\n    path = %s\n' "$include_path" >> "$tmp_git"
            run_root install -m 0644 "$tmp_git" "$etc_gitconfig"
            rm -f "$tmp_git"
        fi
    fi

    run_root install -m 0755 "${SOURCE_DIR}/config/bin/monorose-banner" "$bin_target"

    if [[ ! -f /etc/skel/.zshrc ]]; then
        log "Creating /etc/skel/.zshrc"
        if [[ "$DRY_RUN" -eq 1 ]]; then
            printf '[dry-run] create /etc/skel/.zshrc\n'
        else
            local tmp_skel
            tmp_skel="$(mktemp)"
            printf '# User overrides can go here; defaults come from /etc/zsh/zshrc\n' > "$tmp_skel"
            run_root install -m 0644 "$tmp_skel" /etc/skel/.zshrc
            rm -f "$tmp_skel"
        fi
    fi

    if [[ ! -f /root/.zshrc ]]; then
        if [[ "$DRY_RUN" -eq 1 ]]; then
            printf '[dry-run] create /root/.zshrc\n'
        else
            local tmp_root
            tmp_root="$(mktemp)"
            printf '# Root overrides can go here; defaults come from /etc/zsh/zshrc\n' > "$tmp_root"
            run_root install -m 0644 "$tmp_root" /root/.zshrc
            rm -f "$tmp_root"
        fi
    fi

    local sudo_home=""
    if [[ -n "${SUDO_USER:-}" && "${SUDO_USER}" != "root" ]]; then
        sudo_home="$(getent passwd "$SUDO_USER" 2>/dev/null | cut -d: -f6 || true)"
        if [[ -n "$sudo_home" && -d "$sudo_home" && ! -f "${sudo_home}/.zshrc" ]]; then
            log "Creating ${sudo_home}/.zshrc for ${SUDO_USER} (prevents zsh-newuser-install wizard)"
            if [[ "$DRY_RUN" -eq 1 ]]; then
                printf '[dry-run] create %s/.zshrc\n' "$sudo_home"
            else
                local tmp_sudo_zshrc
                tmp_sudo_zshrc="$(mktemp)"
                printf '# User overrides can go here; defaults come from /etc/zsh/zshrc\n' > "$tmp_sudo_zshrc"
                run_root install -m 0644 "$tmp_sudo_zshrc" "${sudo_home}/.zshrc"
                run_root chown "${SUDO_USER}:" "${sudo_home}/.zshrc" 2>/dev/null || true
                rm -f "$tmp_sudo_zshrc"
            fi
        fi
    fi

    if [[ "$MARK_SET" -eq 1 ]]; then
        log "Writing host mark to /etc/monorose-mark"
        if [[ "$DRY_RUN" -eq 1 ]]; then
            printf '[dry-run] write "%s" to /etc/monorose-mark\n' "$MARK_VALUE"
        else
            local tmp_mark
            tmp_mark="$(mktemp)"
            printf '%s\n' "$MARK_VALUE" > "$tmp_mark"
            run_root install -m 0644 "$tmp_mark" /etc/monorose-mark
            rm -f "$tmp_mark"
        fi
    fi

    if [[ "$KEEP_MOTD" -eq 0 ]]; then
        [[ -e /etc/skel/.hushlogin ]] || run_root touch /etc/skel/.hushlogin
        [[ -e /root/.hushlogin ]] || run_root touch /root/.hushlogin
        if [[ -n "$sudo_home" && -d "$sudo_home" && ! -e "${sudo_home}/.hushlogin" ]]; then
            run_root touch "${sudo_home}/.hushlogin"
            run_root chown "${SUDO_USER}:" "${sudo_home}/.hushlogin" 2>/dev/null || true
        fi
    fi
}

maybe_change_shell() {
    [[ "$NO_CHSH" -eq 0 ]] || return 0
    [[ "$OS_UNAME" == "Linux" ]] || return 0

    local zsh_path=""
    zsh_path="$(command -v zsh 2>/dev/null || true)"
    [[ -n "$zsh_path" ]] || return 0

    if [[ -r /etc/shells ]] && ! grep -Fxq "$zsh_path" /etc/shells; then
        if [[ "$MODE" == "system" ]]; then
            log "Registering ${zsh_path} in /etc/shells"
            if [[ "$DRY_RUN" -eq 1 ]]; then
                printf '[dry-run] append %s to /etc/shells\n' "$zsh_path"
            else
                printf '%s\n' "$zsh_path" | run_root tee -a /etc/shells >/dev/null
            fi
        else
            warn "${zsh_path} is not listed in /etc/shells; skipping chsh"
            return 0
        fi
    fi

    if [[ "$MODE" == "system" ]]; then
        local target_users=("root")
        if [[ -n "${SUDO_USER:-}" && "${SUDO_USER}" != "root" ]]; then
            target_users+=("$SUDO_USER")
        fi
        local u="" cur_sh=""
        for u in "${target_users[@]}"; do
            cur_sh="$(getent passwd "$u" 2>/dev/null | cut -d: -f7 || true)"
            if [[ "$cur_sh" != "$zsh_path" ]]; then
                log "Setting login shell for ${u} to ${zsh_path}"
                run_root chsh -s "$zsh_path" "$u" || warn "failed to change shell for ${u}"
            fi
        done
    else
        local cur_sh=""
        cur_sh="$(getent passwd "$(id -un)" 2>/dev/null | cut -d: -f7 || echo "${SHELL:-}")"
        if [[ "$cur_sh" != "$zsh_path" ]]; then
            if [[ -t 0 ]]; then
                log "Changing login shell to ${zsh_path}"
                run_cmd chsh -s "$zsh_path" || warn "run 'chsh -s ${zsh_path}' manually to set zsh as your login shell"
            else
                log "To make zsh your default shell, run: chsh -s ${zsh_path}"
            fi
        fi
    fi
}

main() {
    log "Detected OS: ${OS_UNAME}, install mode: ${MODE}"
    resolve_source_dir
    install_packages
    if [[ "$MODE" == "system" ]]; then
        install_configs_system
    else
        install_configs_user
    fi
    maybe_change_shell
    log "Done. Start a new zsh session (or run 'exec zsh') to activate monorose."
}

main
