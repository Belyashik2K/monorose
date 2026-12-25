#!/usr/bin/env bash
set -euo pipefail

# Automated test suite for monorose install.sh:
# - Local macOS / host isolated HOME tests (--user, --offline, --dry-run, --keep-motd, idempotency)
# - Docker matrix across Debian 12-13, Ubuntu 22.04-26.04, and Arch Linux

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS_COUNT=0

pass() {
    PASS_COUNT=$((PASS_COUNT + 1))
    printf '[PASS] %s\n' "$*"
}

fail() {
    printf '[FAIL] %s\n' "$*" >&2
    exit 1
}

assert_eq() {
    local actual="$1" expected="$2" msg="$3"
    if [[ "$actual" != "$expected" ]]; then
        fail "${msg}: expected '${expected}', got '${actual}'"
    fi
}

run_local_user_tests() {
    printf '\n=== Local isolated HOME tests (%s) ===\n' "$(uname -s)"
    bash -n "${REPO_ROOT}/install.sh"
    pass "install.sh syntax valid under bash"

    local tmp_home
    tmp_home="$(mktemp -d)"
    trap 'rm -rf "${tmp_home:-}"' RETURN

    # Seed pre-existing user files to verify backup + non-destructive append
    printf 'export EXISTING_VAR=1\n' > "${tmp_home}/.zshrc"
    printf '[user]\n    name = Test User\n' > "${tmp_home}/.gitconfig"

    # 1. --dry-run makes no modifications
    HOME="$tmp_home" XDG_CONFIG_HOME="" bash "${REPO_ROOT}/install.sh" --user --offline --dry-run --mark testmark >/dev/null
    [[ ! -d "${tmp_home}/.config/monorose" ]] || fail "dry-run should not create ~/.config/monorose"
    [[ ! -e "${tmp_home}/.hushlogin" ]] || fail "dry-run should not create ~/.hushlogin"
    pass "dry-run makes no filesystem changes"

    # 2. First --user --offline install with --mark
    HOME="$tmp_home" XDG_CONFIG_HOME="" bash "${REPO_ROOT}/install.sh" --user --offline --mark local-dev >/dev/null
    [[ -f "${tmp_home}/.config/monorose/zshrc" ]] || fail "missing user zshrc"
    [[ -f "${tmp_home}/.config/monorose/starship.toml" ]] || fail "missing user starship.toml"
    [[ -f "${tmp_home}/.config/monorose/gitconfig" ]] || fail "missing user gitconfig"
    [[ -x "${tmp_home}/.local/bin/monorose-banner" ]] || fail "missing executable monorose-banner"
    [[ -f "${tmp_home}/.hushlogin" ]] || fail "missing ~/.hushlogin"
    assert_eq "$(cat "${tmp_home}/.config/monorose/mark")" "local-dev" "mark file content"
    grep -Fq 'export EXISTING_VAR=1' "${tmp_home}/.zshrc" || fail "existing .zshrc content lost"
    grep -Fq 'name = Test User' "${tmp_home}/.gitconfig" || fail "existing .gitconfig content lost"
    ls "${tmp_home}"/.zshrc.monorose.bak.* >/dev/null 2>&1 || fail "missing .zshrc backup"
    ls "${tmp_home}"/.gitconfig.monorose.bak.* >/dev/null 2>&1 || fail "missing .gitconfig backup"
    pass "user offline install preserves existing files, creates backups, mark, and .hushlogin"

    # 3. Idempotency on second run
    local bak_before bak_after hook_cnt inc_cnt
    bak_before="$(ls -1 "${tmp_home}"/.*.monorose.bak.* | wc -l | tr -d ' ')"
    HOME="$tmp_home" XDG_CONFIG_HOME="" bash "${REPO_ROOT}/install.sh" --user --offline --mark local-dev >/dev/null
    bak_after="$(ls -1 "${tmp_home}"/.*.monorose.bak.* | wc -l | tr -d ' ')"
    hook_cnt="$(grep -Fc '# >>> monorose >>>' "${tmp_home}/.zshrc")"
    # shellcheck disable=SC2088
    inc_cnt="$(grep -Fc '~/.config/monorose/gitconfig' "${tmp_home}/.gitconfig")"
    assert_eq "$bak_after" "$bak_before" "no extra backups on rerun"
    assert_eq "$hook_cnt" "1" "single monorose hook in .zshrc"
    assert_eq "$inc_cnt" "1" "single include in .gitconfig"
    pass "user install is idempotent on repeat run"

    # 4. Zsh loads cleanly in isolated HOME
    local badge_out
    badge_out="$(HOME="$tmp_home" ZDOTDIR="$tmp_home" XDG_CONFIG_HOME="" zsh -i -c 'print -rn -- "$MONOROSE_BADGE"')"
    assert_eq "$badge_out" "local-dev" "zsh loaded custom mark from user config"
    pass "isolated zsh loads user-installed monorose config cleanly"

    # 5. --keep-motd skips .hushlogin
    local tmp_home2
    tmp_home2="$(mktemp -d)"
    HOME="$tmp_home2" XDG_CONFIG_HOME="" bash "${REPO_ROOT}/install.sh" --user --offline --keep-motd >/dev/null
    [[ ! -e "${tmp_home2}/.hushlogin" ]] || fail "--keep-motd should not create .hushlogin"
    rm -rf "$tmp_home2"
    pass "--keep-motd skips .hushlogin"

    # 6. Banner detects narrow vs wide PTY width even when COLUMNS is unset
    if command -v python3 >/dev/null 2>&1; then
        python3 - "${REPO_ROOT}/config/bin/monorose-banner" <<'PY'
import fcntl, os, pty, struct, subprocess, sys, termios

banner = sys.argv[1]

def run_in_pty(cols):
    master, slave = pty.openpty()
    fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 30, cols, 0, 0))
    env = {k: v for k, v in os.environ.items() if k != "COLUMNS"}
    proc = subprocess.Popen([banner], stdin=slave, stdout=slave, stderr=slave, env=env, close_fds=True)
    os.close(slave)
    chunks = []
    while True:
        try:
            data = os.read(master, 4096)
            if not data:
                break
            chunks.append(data)
        except OSError:
            break
    os.close(master)
    rc = proc.wait()
    assert rc == 0, f"banner exited with {rc}"
    return b"".join(chunks).decode("utf-8", errors="replace")

narrow = run_in_pty(71)
assert "⡠⢲⠇" not in narrow and "│" in narrow, f"expected compact banner at 71 cols, got:\n{narrow}"

wide = run_in_pty(120)
assert "⡠⢲⠇" in wide and "│" not in wide, f"expected wide rose banner at 120 cols, got:\n{wide}"
PY
        pass "monorose-banner switches between compact (<100) and wide (>=100) layouts by PTY width"
    fi

    # 7. macOS rejects --system
    if [[ "$(uname -s)" == "Darwin" ]]; then
        if HOME="$tmp_home" bash "${REPO_ROOT}/install.sh" --system --offline >/dev/null 2>&1; then
            fail "macOS should reject --system"
        fi
        pass "macOS rejects --system with clear error"
    fi

    rm -rf "$tmp_home"
    trap - RETURN
}

run_docker_distro_test() {
    local name="$1" image="$2" expected_hex="$3" extra_platform="${4:-}"
    printf '\n=== Docker test: %s (%s) ===\n' "$name" "$image"

    local docker_args=(run --rm)
    if [[ -n "$extra_platform" ]]; then
        docker_args+=(--platform "$extra_platform")
    fi
    docker_args+=(-v "${REPO_ROOT}:/src:ro" -e "EXPECTED_HEX=${expected_hex}" -e "DISTRO_NAME=${name}" "$image")

    docker "${docker_args[@]}" bash -euo pipefail -c '
        # 1. System-wide online install (also verifies starship SHA-256 on Ubuntu 24.04)
        /src/install.sh --system --source /src

        # 2. Idempotent second run (offline) must not duplicate /etc/gitconfig include or create extra backups
        bak_before=$(find /etc -maxdepth 2 -name "*.monorose.bak.*" 2>/dev/null | wc -l | tr -d " ")
        /src/install.sh --system --offline --source /src
        bak_after=$(find /etc -maxdepth 2 -name "*.monorose.bak.*" 2>/dev/null | wc -l | tr -d " ")
        [[ "$bak_after" == "$bak_before" ]] || { echo "unexpected backup created on repeat --system run ($bak_before -> $bak_after)"; exit 1; }
        inc_cnt=$(grep -Fc "/etc/monorose/gitconfig" /etc/gitconfig)
        [[ "$inc_cnt" -eq 1 ]] || { echo "duplicate /etc/gitconfig include: $inc_cnt"; exit 1; }
        [[ -f /etc/skel/.zshrc ]] || { echo "missing /etc/skel/.zshrc"; exit 1; }
        [[ -f /etc/skel/.hushlogin ]] || { echo "missing /etc/skel/.hushlogin"; exit 1; }
        [[ -f /root/.hushlogin ]] || { echo "missing /root/.hushlogin"; exit 1; }

        # 3. Verify core binaries actually execute (catches glibc mismatches) and delta gitconfig
        for cmd in zsh starship eza rg fzf zoxide delta duf btop monorose-banner; do
            command -v "$cmd" >/dev/null 2>&1 || { echo "missing binary: $cmd"; exit 1; }
        done
        starship --version >/dev/null
        eza --version >/dev/null
        delta --version >/dev/null
        if ! command -v bat >/dev/null 2>&1 && ! command -v batcat >/dev/null 2>&1; then
            echo "missing bat/batcat"; exit 1
        fi
        if ! command -v fd >/dev/null 2>&1 && ! command -v fdfind >/dev/null 2>&1; then
            echo "missing fd/fdfind"; exit 1
        fi
        [[ "$(git config --system core.pager || git config core.pager)" == "delta" ]] \
            || { echo "git pager is not delta"; exit 1; }

        # 4. Verify root zsh, OS icon hex, starship prompt, and banner
        root_hex=$(zsh -ic '\''printf "%s" "$MONOROSE_BADGE"'\'' | od -An -tx1 | tr -d " \n")
        [[ "$root_hex" == "$EXPECTED_HEX" ]] || { echo "root badge hex mismatch: got $root_hex, want $EXPECTED_HEX"; exit 1; }
        zsh -ic '\''starship prompt --status=0 --cmd-duration=0 >/dev/null'\''
        /usr/local/bin/monorose-banner

        # 5. Create new regular user and verify inherited system setup + user-level offline override
        zsh_path="$(command -v zsh)"
        useradd -m -s "$zsh_path" testuser
        [[ -f /home/testuser/.zshrc ]] || { echo "new user missing .zshrc from /etc/skel"; exit 1; }
        [[ -f /home/testuser/.hushlogin ]] || { echo "new user missing .hushlogin from /etc/skel"; exit 1; }
        user_hex=$(su - testuser -c '\''zsh -ic "printf \"%s\" \"\$MONOROSE_BADGE\""'\'' | od -An -tx1 | tr -d " \n")
        [[ "$user_hex" == "$EXPECTED_HEX" ]] || { echo "user badge hex mismatch: got $user_hex, want $EXPECTED_HEX"; exit 1; }

        # 5b. Verify existing SUDO_USER without .zshrc gets both .zshrc and .hushlogin (no zsh-newuser-install wizard)
        useradd -m -s /bin/bash existinguser
        rm -f /home/existinguser/.zshrc /home/existinguser/.hushlogin
        SUDO_USER=existinguser /src/install.sh --system --offline --source /src
        [[ -f /home/existinguser/.zshrc ]] || { echo "SUDO_USER missing .zshrc"; exit 1; }
        [[ -f /home/existinguser/.hushlogin ]] || { echo "SUDO_USER missing .hushlogin"; exit 1; }
        [[ "$(stat -c %U /home/existinguser/.zshrc)" == "existinguser" ]] || { echo "wrong owner on SUDO_USER .zshrc"; exit 1; }

        # 6. Run --user --offline --mark inside regular user + repeat run for idempotency
        su - testuser -c '\''/src/install.sh --user --offline --source /src --mark custom-u'\''
        su - testuser -c '\''/src/install.sh --user --offline --source /src --mark custom-u'\''
        hook_cnt=$(grep -Fc "# >>> monorose >>>" /home/testuser/.zshrc)
        [[ "$hook_cnt" -eq 1 ]] || { echo "duplicate user hook: $hook_cnt"; exit 1; }
        custom_badge=$(su - testuser -c '\''zsh -ic "print -rn -- \$MONOROSE_BADGE"'\'')
        [[ "$custom_badge" == "custom-u" ]] || { echo "user mark mismatch: $custom_badge"; exit 1; }
        echo "OK: ${DISTRO_NAME} passed all checks"
    '
    pass "Docker test passed for ${name}"
}

arch_image() {
    if [[ "$(uname -m)" == "arm64" || "$(uname -m)" == "aarch64" ]]; then
        printf '%s' "menci/archlinuxarm:latest"
    else
        printf '%s' "archlinux:latest"
    fi
}

main() {
    local target="${1:-all}"
    case "$target" in
        local)
            run_local_user_tests
            ;;
        debian12)
            run_docker_distro_test "debian-12" "debian:12-slim" "f3b0a39a"
            ;;
        debian13|debian)
            run_docker_distro_test "debian-13" "debian:trixie-slim" "f3b0a39a"
            ;;
        ubuntu22)
            run_docker_distro_test "ubuntu-22.04" "ubuntu:22.04" "f3b09588"
            ;;
        ubuntu24|ubuntu)
            run_docker_distro_test "ubuntu-24.04" "ubuntu:24.04" "f3b09588"
            ;;
        ubuntu26)
            run_docker_distro_test "ubuntu-26.04" "ubuntu:26.04" "f3b09588"
            ;;
        arch)
            run_docker_distro_test "arch" "$(arch_image)" "f3b0a387"
            ;;
        all)
            run_local_user_tests
            run_docker_distro_test "debian-12" "debian:12-slim" "f3b0a39a"
            run_docker_distro_test "debian-13" "debian:trixie-slim" "f3b0a39a"
            run_docker_distro_test "ubuntu-22.04" "ubuntu:22.04" "f3b09588"
            run_docker_distro_test "ubuntu-24.04" "ubuntu:24.04" "f3b09588"
            run_docker_distro_test "ubuntu-26.04" "ubuntu:26.04" "f3b09588"
            run_docker_distro_test "arch" "$(arch_image)" "f3b0a387"
            ;;
        *)
            printf 'Usage: %s [all|local|debian12|debian13|ubuntu22|ubuntu24|ubuntu26|arch]\n' "$0" >&2
            exit 1
            ;;
    esac
    printf '\nAll %d checks passed.\n' "$PASS_COUNT"
}

main "$@"
