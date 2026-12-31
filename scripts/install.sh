#!/bin/sh
# Install Centrifuge from a pinned Blood source package.
set -eu

main() {
    if [ "$#" -gt 1 ] || { [ "$#" -eq 1 ] && [ -z "$1" ]; }; then
        printf '%s\n' 'Usage: sh install.sh [DIRECTORY]' >&2
        return 2
    fi
    if ! command -v blood >/dev/null 2>&1; then
        printf '%s\n' 'centrifuge: install Blood first from https://blood.so/' >&2
        return 2
    fi

    destination=${1:-"$HOME/.local/bin"}
    case "$destination" in
        /*) ;;
        *) destination=$PWD/$destination ;;
    esac

    scratch=$(mktemp -d)
    trap 'rm -rf "$scratch"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM

    cd "$scratch"
    cat > package.blood <<'MANIFEST'
Package {
    name: "centrifuge_install"
    toolchain: "0.0.26"
    caps: [.Fs, .Env, .Process, .Stdio, .Scheduler]
}
MANIFEST

    blood pkg add github:amirs18/centrifuge@v0.1.7 \
        --path cmd --name centrifuge_cli --caps Fs,Env,Process,Stdio,Scheduler

    cli_dir=$(blood pkg info centrifuge_cli --format=tty | sed -n 's/^  cached: //p')
    if [ -z "$cli_dir" ] || [ ! -f "$cli_dir/bin/centrifuge" ]; then
        printf '%s\n' 'centrifuge: Blood did not fetch the bundled CLI runner.' >&2
        return 2
    fi

    sh "$cli_dir/bin/centrifuge" --install-to "$destination"
    case ":$PATH:" in
        *":$destination:"*) ;;
        *) printf 'Add %s to your PATH to run centrifuge by name.\n' "$destination" ;;
    esac
}

main "$@"
