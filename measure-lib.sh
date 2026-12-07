# Shared measurement helper. Source from the repository root.
# `total` in PHPStan's log is memory_get_peak_usage(true) at an analysis
# callback, printed in binary units and rounded to two decimal places.
# It is not retained memory after exit and it is not RSS.

measure_phpstan() {
    local phpstan=$1
    local autoload=$2
    local limit=$3
    local level=$4
    local file=$5

    local dir neon
    dir="${ROOT}/tmp/run-$(date +%Y%m%d%H%M%S)-${RANDOM}"
    rm -rf "$dir"
    mkdir -p "${dir}/cache"
    neon="${dir}/phpstan.neon"
    cat >"$neon" <<EOF
parameters:
	level: ${level}
	phpVersion: 80500
	tmpDir: ${dir}/cache
EOF

    MEASURE_LOG=${dir}/output.txt
    MEASURE_CODE=0
    php -d memory_limit="$limit" "$phpstan" analyse "$file" \
        -a "$autoload" \
        -c "$neon" --level="$level" --memory-limit="$limit" \
        --debug -vvv --no-progress --error-format=raw >"$MEASURE_LOG" 2>&1 || MEASURE_CODE=$?

    MEASURE_LINE=$(grep -E 'consumed .*, total ' "$MEASURE_LOG" | tail -1 || true)
    if grep -q -e 'reached configured PHP memory limit' -e 'Allowed memory size of' "$MEASURE_LOG"; then
        MEASURE_STATUS=crashed
    elif [ -n "$MEASURE_LINE" ] && [ "$MEASURE_CODE" -eq 0 ]; then
        MEASURE_STATUS=ok
    elif [ -n "$MEASURE_LINE" ]; then
        MEASURE_STATUS=finished-with-errors
    else
        MEASURE_STATUS=failed
    fi
}
