#!/bin/bash
# Same conditions on the two locked SDK releases on either side of the step.
# PHPStan 2.4.0, level 0, --debug, memory limit 3G, src/sdk-hint.php.
set -u
cd "$(dirname "$0")"
ROOT=$(pwd)
export XDEBUG_MODE=off
# shellcheck disable=SC1091
source "$ROOT/measure-lib.sh"

phpstan=vendor-bin/phpstan24/vendor/bin/phpstan
for spec in '3.394.12 vendor-bin/sdk39412/vendor/autoload.php' '3.395.0 vendor-bin/sdk3950/vendor/autoload.php'; do
    # shellcheck disable=SC2086
    set -- $spec
    if [ ! -f "$2" ]; then
        echo "missing $2; run composer install first" >&2
        exit 1
    fi
    measure_phpstan "$phpstan" "$2" 3G 0 src/sdk-hint.php
    printf '%-10s status=%-20s %s\n' "$1" "$MEASURE_STATUS" "${MEASURE_LINE:-no-memory-line}"
    if [ "$MEASURE_STATUS" = failed ]; then
        tail -20 "$MEASURE_LOG" >&2
        exit 1
    fi
done
