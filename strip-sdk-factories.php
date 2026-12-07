<?php

declare(strict_types=1);

/**
 * Keep only the named factory @method tags on an Aws\Sdk source file.
 *
 * Runtime construction goes through __call, so deleting a tag does not remove
 * the factory. PHPStan stops loading the return type of each deleted tag.
 *
 * Usage: php strip-sdk-factories.php path/to/Sdk.php createS3 createLambda
 */

if ($argc < 3) {
    fwrite(STDERR, "usage: php strip-sdk-factories.php path/to/Sdk.php createS3 [createLambda ...]\n");
    exit(2);
}

$path = $argv[1];
$keep_methods = array_slice($argv, 2);
$original = file_get_contents($path);
if ($original === false) {
    fwrite(STDERR, "failed to read {$path}\n");
    exit(1);
}

$kept = [];
$dropped = 0;
$filtered = [];
foreach (explode("\n", $original) as $line) {
    if (preg_match('/^\s*\*\s*@(?:phpstan-)?method\b/', $line) !== 1) {
        $filtered[] = $line;
        continue;
    }
    if (preg_match('/\b([A-Za-z0-9_]+)\s*\(/', $line, $match) === 1 && in_array($match[1], $keep_methods, true)) {
        $kept[$match[1]] = true;
        $filtered[] = $line;
        continue;
    }
    $dropped++;
}

$missing = array_values(array_diff($keep_methods, array_keys($kept)));
if ($missing !== []) {
    fwrite(STDERR, 'missing @method: ' . implode(', ', $missing) . "\n");
    exit(1);
}

$result = implode("\n", $filtered);
if ($result !== $original && file_put_contents($path, $result) === false) {
    fwrite(STDERR, "failed to write {$path}\n");
    exit(1);
}

fwrite(STDOUT, 'kept ' . count($kept) . " @method, dropped {$dropped}\n");
