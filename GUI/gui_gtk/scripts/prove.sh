#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

if ! command -v alr >/dev/null 2>&1; then
    printf 'Required command missing: alr\n' >&2
    exit 1
fi

if ! command -v gnatprove >/dev/null 2>&1; then
    printf 'Required command missing: gnatprove\n' >&2
    printf 'Install with: alr install gnatprove\n' >&2
    exit 1
fi

printf '\nProving packages/inventory_domain\n'
(cd packages/inventory_domain && alr -n exec -- gnatprove -P inventory_domain.gpr --mode=prove --level=2 --checks-as-errors=on)

printf '\nProving packages/inventory_application\n'
(cd packages/inventory_application && alr -n exec -- gnatprove -P inventory_application.gpr --mode=prove --level=2 --checks-as-errors=on)

printf '\nAll SPARK formal verification checks passed.\n'
