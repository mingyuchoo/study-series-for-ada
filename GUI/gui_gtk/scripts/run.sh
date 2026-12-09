#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
root=$PWD
platform=$(uname -s)
app=apps/inventory_gtk
packages=(packages/inventory_domain packages/inventory_application)
no_launch=0

if [[ "${1:-}" == "--check-only" ]]; then
    no_launch=1
fi

case "$platform" in
    Linux|Darwin) ;;
    *)
        printf 'Run this script on Linux or macOS.\n' >&2
        exit 1
        ;;
esac

if ! command -v alr >/dev/null 2>&1; then
    printf 'Required command missing: alr\n' >&2
    exit 1
fi

if ! pkg-config --exists gtk+-3.0 2>/dev/null; then
    if [[ "$platform" == Darwin ]]; then
        printf 'GTK 3 is required. Install with: brew install gtk+3\n' >&2
    else
        printf 'GTK 3 development headers are required (e.g. sudo apt install libgtk-3-dev).\n' >&2
    fi
    exit 1
fi

if command -v gnatformat >/dev/null 2>&1; then
    printf '\nFormatting Ada sources\n'
    find packages/inventory_domain/src packages/inventory_domain/tests \
        packages/inventory_application/src packages/inventory_application/tests \
        apps/inventory_gtk/src apps/inventory_gtk/tests \
        -type f \( -name '*.adb' -o -name '*.ads' \) -exec gnatformat --no-project {} +
fi

printf '\nBuilding and testing SPARK packages\n'
(cd packages/inventory_domain && alr -n exec -- gprbuild -P inventory_tests.gpr -f -cargs:Ada -gnatwa -gnatwe && alr -n exec -- ./bin/test_inventory_domain)
(cd packages/inventory_application && alr -n exec -- gprbuild -P inventory_tests.gpr -f -cargs:Ada -gnatwa -gnatwe && alr -n exec -- ./bin/test_inventory_application)

printf '\nBuilding and testing CSV persistence\n'
(cd "$app" && alr -n exec -- gprbuild -P inventory_gtk_tests.gpr -f -cargs:Ada -gnatwa -gnatwe && alr -n exec -- ./bin/test_inventory_csv)

printf '\nLinting and building GtkAda application\n'
(cd "$app" && alr -n exec -- gprbuild -P inventory_gtk.gpr -c -f -u main.adb inventory_window.adb inventory_dialog.adb inventory_csv.adb -cargs:Ada -gnatwa -gnatwe)
(cd "$app" && alr -n build)

if [[ "$no_launch" -eq 1 ]]; then
    printf '\nBuild and tests succeeded (--check-only).\n'
    exit 0
fi

printf '\nLaunching Inventory Manager\n'
exec "$root/$app/bin/inventory_gtk" --data "$root/inventory_data.csv"
