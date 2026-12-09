#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd -- "$project_root"

project_gpr="my_hello_world.gpr"
executable_name="my_hello_world"

system="$(uname -s)"
case "$system" in
    Linux | Darwin) ;;
    *)
        printf 'Unsupported host: %s. Use scripts/run.ps1 on Windows.\n' "$system" >&2
        exit 1
        ;;
esac

alire_bin_dir="${HOME}/.alire/bin"
if [[ -d "$alire_bin_dir" && ":${PATH}:" != *":${alire_bin_dir}:"* ]]; then
    export PATH="${alire_bin_dir}:${PATH}"
fi

if ! command -v alr >/dev/null 2>&1; then
    printf '%s\n' \
        'Required command not found: alr' \
        'Install Alire from https://github.com/alire-project/alire/releases' >&2
    exit 1
fi

printf '\n[1/6] Installing dependencies\n'
alr -n update
alr -n build --development --stop-after=pre-build

if ! alr -n exec -- sh -c 'command -v gnatformat >/dev/null 2>&1'; then
    printf 'Installing gnatformat_bin via Alire...\n'
    alr -n install gnatformat_bin
    if [[ -d "$alire_bin_dir" && ":${PATH}:" != *":${alire_bin_dir}:"* ]]; then
        export PATH="${alire_bin_dir}:${PATH}"
    fi
fi

if ! alr -n exec -- sh -c 'command -v gnatformat >/dev/null 2>&1'; then
    printf '%s\n' \
        'GNATformat is required. Install it with: alr install gnatformat_bin' \
        "Then add '${alire_bin_dir}' to PATH." >&2
    exit 1
fi

source_files=()
while IFS= read -r file; do
    source_files+=("$file")
done < <(find src -type f \( -name '*.adb' -o -name '*.ads' \) | sort)

printf '\n[2/6] Formatting Ada sources\n'
if ((${#source_files[@]} > 0)); then
    alr -n exec -- gnatformat -P "$project_gpr" --charset=utf-8 "${source_files[@]}"
fi

printf '\n[3/6] Linting Ada sources\n'
lint_units=()
for file in "${source_files[@]}"; do
    case "$file" in
        *.adb)
            lint_units+=("$(basename -- "$file")")
            ;;
        *.ads)
            if [[ ! -f "${file%.ads}.adb" ]]; then
                lint_units+=("$(basename -- "$file")")
            fi
            ;;
    esac
done
if ((${#lint_units[@]} > 0)); then
    alr -n exec -- gprbuild -P "$project_gpr" --subdirs=lint -c -f -u \
        "${lint_units[@]}" \
        -cargs:Ada -gnatc -gnatwa -gnatwe
fi

printf '\n[4/6] Building %s\n' "$executable_name"
alr -n build --development

printf '\n[5/6] Testing %s\n' "$executable_name"
alr -n test

printf '\n[6/6] Running %s\n' "$executable_name"
if (($# > 0)); then
    exec alr -n exec -- "./bin/${executable_name}" "$@"
else
    exec alr -n exec -- "./bin/${executable_name}"
fi
