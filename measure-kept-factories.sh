#!/bin/bash
# Peak memory of src/sdk-hint.php when a copy of SDK 3.411.0 keeps only
# createS3 and createLambda on Aws\Sdk. The installed package is not modified.
set -u
cd "$(dirname "$0")"
ROOT=$(pwd)
export XDEBUG_MODE=off
# shellcheck disable=SC1091
source "$ROOT/measure-lib.sh"

origin=vendor-bin/sdk411/vendor
if [ ! -f "$origin/aws/aws-sdk-php/src/Sdk.php" ]; then
    echo "missing ${origin}; run composer install first" >&2
    exit 1
fi

dest="${ROOT}/tmp/sdk411-kept"
rm -rf "$dest"
mkdir -p "$dest/src"
cp -a "$origin/aws/aws-sdk-php/src/." "$dest/src/"
php strip-sdk-factories.php "$dest/src/Sdk.php" createS3 createLambda

cat >"$dest/autoload.php" <<EOF
<?php

declare(strict_types=1);

require '${ROOT}/vendor-bin/sdk411/vendor/autoload.php';

spl_autoload_register(static function (string \$class): void {
    \$prefix = 'Aws\\\\';
    if (!str_starts_with(\$class, \$prefix)) {
        return;
    }
    \$file = __DIR__ . '/src/' . str_replace('\\\\', '/', substr(\$class, strlen(\$prefix))) . '.php';
    if (is_file(\$file)) {
        require \$file;
    }
}, true, true);
EOF

measure_phpstan \
    vendor-bin/phpstan24/vendor/bin/phpstan \
    "$dest/autoload.php" \
    2G 0 src/sdk-hint.php
printf 'kept-factories status=%s %s\n' "$MEASURE_STATUS" "${MEASURE_LINE:-no-memory-line}"
if [ "$MEASURE_STATUS" = failed ]; then
    tail -20 "$MEASURE_LOG" >&2
    exit 1
fi
