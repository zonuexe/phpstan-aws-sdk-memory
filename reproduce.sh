#!/bin/bash
# Peak memory under PHPStan, single process (--debug).
# `total` is PHPStan's rounded memory_get_peak_usage(true), not RSS.
# Each run gets its own absolute tmpDir. phpVersion 80500 is the analysed
# language version, not the PHP binary that has to run this script.
set -u
cd "$(dirname "$0")"
ROOT=$(pwd)
export XDEBUG_MODE=off
# shellcheck disable=SC1091
source "$ROOT/measure-lib.sh"

phpstan24=vendor-bin/phpstan24/vendor/bin/phpstan
phpstan23=vendor-bin/phpstan23/vendor/bin/phpstan

report() {
    local sdk=$1 label=$2
    measure_phpstan "$3" "$4" "$5" "$6" "$7"
    local detail=${MEASURE_LINE:-no-memory-line}
    if [ "$MEASURE_STATUS" = crashed ]; then
        detail=$(grep -m1 -e 'Allowed memory size of' -e 'reached configured PHP memory limit' "$MEASURE_LOG" || true)
    fi
    printf '%-10s %-18s level=%-3s limit=%-4s status=%-20s %s\n' \
        "$sdk" "$label" "$6" "$5" "$MEASURE_STATUS" "$detail"
    if [ "$MEASURE_STATUS" = failed ]; then
        tail -20 "$MEASURE_LOG" >&2
    fi
}

for spec in '3.369.0 vendor-bin/sdk369/vendor/autoload.php' '3.411.0 vendor-bin/sdk411/vendor/autoload.php'; do
    # shellcheck disable=SC2086
    set -- $spec
    sdk=$1
    autoload=$2
    echo "== aws/aws-sdk-php ${sdk}, PHPStan 2.4.0 =="
    report "$sdk" baseline "$phpstan24" "$autoload" 1G max src/baseline.php
    report "$sdk" s3       "$phpstan24" "$autoload" 1G max src/s3.php
    report "$sdk" sdk-hint "$phpstan24" "$autoload" 1G 0   src/sdk-hint.php
    report "$sdk" sdk-hint "$phpstan24" "$autoload" 2G 0   src/sdk-hint.php
    report "$sdk" sdk.php  "$phpstan24" "$autoload" 2G 0   src/sdk.php
    echo
done

echo "== PHPStan 2.3.7 vs 2.4.0, SDK 3.411.0, src/sdk-hint.php, level 0, limit 2G =="
report 2.3.7 sdk-hint "$phpstan23" vendor-bin/sdk411/vendor/autoload.php 2G 0 src/sdk-hint.php
report 2.4.0 sdk-hint "$phpstan24" vendor-bin/sdk411/vendor/autoload.php 2G 0 src/sdk-hint.php
