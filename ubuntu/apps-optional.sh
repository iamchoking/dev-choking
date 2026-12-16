#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'EOF'
Usage: bash apps-optional.sh [--repair-korean | --create-launcher]

Install Codex CLI, thefuck, WineHQ Stable, and KakaoTalk on Ubuntu 22.04/24.04 LTS (amd64).
On GNOME, set up Korean input and the Super+Shift+S Flameshot shortcut.
Run as your normal user from a desktop terminal.

  --repair-korean    Repair Korean fonts in the KakaoTalk Wine prefix.
  --create-launcher  Recreate the KakaoTalk shortcuts.
EOF
}

main() {
    local script_dir desktop=${XDG_CURRENT_DESKTOP:-} status=0
    local -a thefuck_packages=(thefuck)
    script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

    case $#:${1:-} in
        1:-h|1:--help) usage; return 0 ;;
        1:--repair-korean|1:--create-launcher)
            bash "$script_dir/scripts/kakaotalk.sh" "$1"
            return ;;
        0:) ;;
        *) usage >&2; return 1 ;;
    esac

    if [[ $EUID -eq 0 || ( -z ${DISPLAY:-} && -z ${WAYLAND_DISPLAY:-} ) ]]; then
        echo 'Run as your normal user from a desktop terminal.' >&2
        return 1
    fi
    # shellcheck source=/etc/os-release
    source /etc/os-release
    case ${ID:-}:${VERSION_ID:-}:$(dpkg --print-architecture) in
        ubuntu:22.04:amd64|ubuntu:24.04:amd64) ;;
        *) echo 'Use Ubuntu 22.04 or 24.04 LTS (amd64).' >&2; return 1 ;;
    esac

    sudo apt-get update
    sudo apt-get install -y ca-certificates curl

    if curl -fsSL https://chatgpt.com/codex/install.sh | CODEX_NON_INTERACTIVE=1 sh; then
        echo '<dev-choking> Codex CLI is ready. Sign in on first launch.'
    else
        echo '<dev-choking> Codex CLI setup failed.' >&2
        status=1
    fi

    # Ubuntu 24.04's package still imports distutils and imp, removed in Python 3.12.
    if [[ $VERSION_ID == 24.04 ]]; then
        thefuck_packages+=(python3-setuptools python3-zombie-imp)
    fi
    if ! sudo apt-get install -y "${thefuck_packages[@]}"; then
        echo '<dev-choking> thefuck setup failed.' >&2
        status=1
    fi

    if ! bash "$script_dir/scripts/kakaotalk.sh" --skip-update; then
        echo '<dev-choking> KakaoTalk setup failed.' >&2
        status=1
    fi

    if [[ ${desktop^^} == *GNOME* ]]; then
        if ! bash "$script_dir/scripts/korean-input.sh" --skip-update; then
            echo '<dev-choking> Korean input setup failed.' >&2
            status=1
        fi
        if ! bash "$script_dir/scripts/flameshot.sh" --skip-update; then
            echo '<dev-choking> Flameshot setup failed.' >&2
            status=1
        fi
    fi

    return "$status"
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi
