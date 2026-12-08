#!/bin/bash
# Survey PHPStan 2.4.0 peak memory for src/sdk-hint.php against one or more
# aws/aws-sdk-php versions. This is not the pinned reproduction: probe/ is
# gitignored and each version is resolved with composer update at run time.
# Pass --force to measure a version that is already in the CSV.
# --phpstan, --csv, and --log-prefix select another PHPStan binary and output
# file, so a later series can be recorded without replacing this one.
# The total_mb column converts PHPStan's rounded binary total (1.26 GB -> 1290.2)
# and is only as precise as that two-decimal display.
set -u
cd "$(dirname "$0")"
ROOT=$(pwd)
export XDEBUG_MODE=off
export COMPOSER_NO_INTERACTION=1
# shellcheck disable=SC1091
source "$ROOT/measure-lib.sh"

force=0
phpstan_bin=vendor-bin/phpstan24/vendor/bin/phpstan
csv=results/sdk-memory.csv
log_prefix=composer
phpstan_label=
while [ "$#" -gt 0 ]; do
    case "$1" in
        --force) force=1; shift ;;
        --phpstan) phpstan_bin=$2; shift 2 ;;
        --csv) csv=$2; shift 2 ;;
        --log-prefix) log_prefix=$2; shift 2 ;;
        --phpstan-label) phpstan_label=$2; shift 2 ;;
        --) shift; break ;;
        -*) echo "unknown option: $1" >&2; exit 2 ;;
        *) break ;;
    esac
done

mkdir -p probe results
if [ ! -f probe/composer.json ]; then
    printf '%s\n' '{' \
        '    "require": {},' \
        '    "config": {"audit": {"block-insecure": false}, "sort-packages": true}' \
        '}' > probe/composer.json
fi

if [ ! -f "$csv" ]; then
    if [ -n "$phpstan_label" ]; then
        echo 'version,total_mb,methods,seconds,status,phpstan' > "$csv"
    else
        echo 'version,total_mb,methods,seconds,status' > "$csv"
    fi
fi

if [ "$#" -eq 0 ]; then
    echo "usage: $0 [--force] [--phpstan BIN] [--csv PATH] [--log-prefix NAME] [--phpstan-label TEXT] 3.380.0 [3.390.0 ...]" >&2
    exit 2
fi

for ver in "$@"; do
    if [ "$force" -eq 0 ] && grep -q "^${ver}," "$csv"; then
        echo "skip ${ver}"
        continue
    fi
    echo "==== ${ver} ===="
    if ! composer require --no-interaction --no-progress --no-audit --working-dir=probe --update-with-dependencies "aws/aws-sdk-php:${ver}" > "results/${log_prefix}-${ver}.log" 2>&1; then
        echo "${ver},,,,install-failed${phpstan_label:+,${phpstan_label}}" >> "$csv"
        echo "install failed"
        continue
    fi
    installed=$(php -r 'preg_match("/const VERSION = '\''([^'\'']+)/", file_get_contents("probe/vendor/aws/aws-sdk-php/src/Sdk.php"), $m); echo $m[1];')
    methods=$(php -r 'echo preg_match_all("/@method /", file_get_contents("probe/vendor/aws/aws-sdk-php/src/Sdk.php"));')
    if [ "$installed" != "$ver" ]; then
        echo "${ver},${installed},${methods},,version-mismatch${phpstan_label:+,${phpstan_label}}" >> "$csv"
        echo "installed ${installed}, wanted ${ver}"
        continue
    fi

    start=$(date +%s)
    measure_phpstan "$phpstan_bin" probe/vendor/autoload.php 3G 0 src/sdk-hint.php
    end=$(date +%s)
    seconds=$((end - start))
    if [ "$MEASURE_STATUS" = crashed ]; then
        echo "${ver},,${methods},${seconds},crashed${phpstan_label:+,${phpstan_label}}" >> "$csv"
        echo "crashed"
        continue
    fi
    if [ "$MEASURE_STATUS" = failed ]; then
        echo "${ver},,${methods},${seconds},failed${phpstan_label:+,${phpstan_label}}" >> "$csv"
        tail -8 "$MEASURE_LOG"
        continue
    fi
    total=$(printf '%s\n' "$MEASURE_LINE" | grep -oE 'total [0-9.]+ (MB|GB)' | tail -1)
    if [ -z "$total" ]; then
        echo "${ver},,${methods},${seconds},no-memory-line${phpstan_label:+,${phpstan_label}}" >> "$csv"
        tail -8 "$MEASURE_LOG"
        continue
    fi
    mb=$(php -r '
        $p = explode(" ", $argv[1]);
        $n = (float) $p[1];
        echo $p[2] === "GB" ? (string) round($n * 1024, 1) : (string) $n;
    ' "$total")
    echo "${ver},${mb},${methods},${seconds},ok${phpstan_label:+,${phpstan_label}}" >> "$csv"
    echo "total ${mb} MB, ${methods} @method, ${seconds}s"
done
echo DONE
