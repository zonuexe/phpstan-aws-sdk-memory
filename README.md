# PHPStan peak memory when a file names `Aws\Sdk`

Analysing a file that only names `Aws\Sdk` reports a PHP allocator peak of **326.5 MB** on `aws/aws-sdk-php` 3.394.12 and **1.26 GB** on 3.395.0. The figure is PHPStan's `total` line under `--debug`: `memory_get_peak_usage(true)` at an analysis callback, printed in binary units and rounded to two decimal places. It is not memory still held after exit, and it is not process RSS.

PHPStan 2.3.7 and 2.4.0 both report **1.26 GB** for that file on SDK 3.411.0. No AWS account, credentials, or network call is involved. The `key` and `secret` parameters in the examples are never executed.

## Requirements

- PHP **>= 8.4.1** and `ext-simplexml`. The locked SDK installs pull `symfony/filesystem` v8.2.0, which requires PHP 8.4.1. The numbers below are from PHP 8.5.12 and Composer 2.8.4.
- Composer plugins enabled. `bamarni/composer-bin-plugin` installs each package into its own directory. `composer install --no-dev` or `--no-plugins` does not install them.
- `phpVersion: 80500` in the configs is the language version PHPStan analyses as. It does not select the PHP binary.

## Install

```bash
composer install
```

| Directory | Package |
|---|---|
| `vendor-bin/phpstan23` | PHPStan 2.3.7 |
| `vendor-bin/phpstan24` | PHPStan 2.4.0 |
| `vendor-bin/sdk369` | aws/aws-sdk-php 3.369.0 |
| `vendor-bin/sdk39412` | aws/aws-sdk-php 3.394.12 |
| `vendor-bin/sdk3950` | aws/aws-sdk-php 3.395.0 |
| `vendor-bin/sdk411` | aws/aws-sdk-php 3.411.0 |

The root package does not depend on the SDK. `--autoload-file` selects one copy.

## Commands

`phpstan.neon` is level 0 and analyses `src/sdk-hint.php`. Its `tmpDir` is the repository `tmp/` directory, resolved relative to that file. `composer reproduce` and `composer compare-cliff` do not use it: each run gets a new absolute `tmpDir`.

```bash
# Crash demo. Level 0, worker processes, shared tmp/, SDK 3.411.0.
vendor-bin/phpstan24/vendor/bin/phpstan analyse \
  -c phpstan.neon \
  -a vendor-bin/sdk411/vendor/autoload.php \
  --memory-limit=1G

# Same file in this process, so the fatal error is visible.
vendor-bin/phpstan24/vendor/bin/phpstan analyse \
  -c phpstan.neon \
  -a vendor-bin/sdk411/vendor/autoload.php \
  --debug --memory-limit=1G

composer compare-cliff          # locked 3.394.12 vs 3.395.0, level 0, limit 3G
composer reproduce              # 3.369.0 vs 3.411.0, plus PHPStan 2.3.7 vs 2.4.0
composer measure-kept-factories # copy of 3.411.0 Sdk.php, two factories kept
```

The file under analysis does not call the SDK:

```php
function repro_sdk_hint(): Aws\Sdk
{
    throw new RuntimeException('not called');
}
```

`src/baseline.php` does not mention the SDK. `src/s3.php` constructs only `Aws\S3\S3Client`. `src/sdk.php` contains `new Aws\Sdk([...])`.

## Measured here

PHP 8.5.12, PHPStan as named, `--debug -vvv`, empty absolute `tmpDir` per run. `status=ok` means exit code 0.

| Run | Reported peak |
|---|---|
| 3.369.0, `baseline.php`, level max, limit 1G | 80.5 MB |
| 3.411.0, `baseline.php`, level max, limit 1G | 80.5 MB |
| 3.369.0, `s3.php`, level max, limit 1G | 92.5 MB |
| 3.411.0, `s3.php`, level max, limit 1G | 112.5 MB |
| 3.369.0, `sdk-hint.php`, level 0, limit 1G and 2G | 308.5 MB |
| 3.411.0, `sdk-hint.php`, level 0, limit 1G | crashed, no `total` line |
| 3.411.0, `sdk-hint.php`, level 0, limit 2G | 1.26 GB |
| 3.369.0, `sdk.php`, level 0, limit 2G | 296.5 MB |
| 3.411.0, `sdk.php`, level 0, limit 2G | 1.25 GB |
| 3.394.12, `sdk-hint.php`, level 0, limit 3G | 326.5 MB |
| 3.395.0, `sdk-hint.php`, level 0, limit 3G | 1.26 GB |
| PHPStan 2.3.7, SDK 3.411.0, `sdk-hint.php`, level 0, limit 2G | 1.26 GB |
| PHPStan 2.4.0, same file and SDK | 1.26 GB |
| 3.411.0 copy keeping only `createS3` and `createLambda` | 128.5 MB |

`src/sdk.php` is the same kind of cost as the hint. The reported peaks are not identical (296.5 MB vs 308.5 MB, and 1.25 GB vs 1.26 GB).

Without `--debug`, the 1G run on 3.411.0 prints:

```
Child process error: PHPStan process crashed because it reached configured PHP memory limit: 1G
```

With `--debug --memory-limit=1G` the process dies while allocating:

```
Allowed memory size of 1073741824 bytes exhausted (tried to allocate 16777216 bytes)
in phpstan.phar/src/Type/Constant/ConstantArrayTypeBuilder.php on line 106
```

The fatal error truncates the stack, so this is the line where that run ran out of memory, not a breakdown of what the memory was spent on.

## What changed in the locked SDKs

These counts come from the trees `composer install` extracts. They are not stored as loose files in git.

`Sdk.php` has 860 `@method` tags on both 3.394.12 (76,565 bytes) and 3.395.0 (76,564 bytes). Many services have two factories, such as `createS3` and `createMultiRegionS3`, so this is not one tag per service. 3.411.0 has 908 `@method` tags.

3.395.0 adds 38,898 `@phpstan-method` tags across 432 client files. 3.394.12 has none. In that pair, `Ec2Client.php` goes from 1,663 lines and 171,290 bytes to 13,757 lines and 1,696,638 bytes, gaining 1,604 `@phpstan-method` tags beside the existing 1,604 `@method` tags. A tag inlines the input shape (`@phpstan-method \Aws\Result abortMultipartUpload(array{ ... })`). The peak steps up on that release. This repository does not isolate the shapes from everything else that release changed.

`./measure-kept-factories.sh` copies SDK 3.411.0, leaves `createS3` and `createLambda` on the copy, and autoloads that copy ahead of the installed package. The installed `Sdk.php` is not edited. The reported peak falls to 128.5 MB. Factory methods are implemented with `__call`, so deleting a tag does not remove the runtime factory. The same edit removes return-type information, so the drop is consistent with the peak following the tags that remain, and it does not by itself show which part of a client docblock is expensive.

## Workaround

The application that hit this calls only `createS3` and `createLambda`. After `composer install` and `composer update`, a script rewrites `vendor/aws/aws-sdk-php/src/Sdk.php` and deletes every other `@method` line. `strip-sdk-factories.php` in this repository is that filter:

```bash
php strip-sdk-factories.php vendor/aws/aws-sdk-php/src/Sdk.php createS3 createLambda
```

Hook it from `post-install-cmd` and `post-update-cmd`. The next install extracts a fresh `Sdk.php`, so the filter has to run again. It refuses to write the file if a name on the keep list is missing, which is what happens when an SDK release changes the tag format.

Runtime behaviour does not change: `Aws\Sdk` still builds every client through `__call`. PHPStan no longer sees the deleted factories. A new `createXxx()` call has to be added to the keep list, or PHPStan reports the method as unknown.

On the isolated file above, keeping those two tags lowers the reported peak from 1.26 GB to 128.5 MB. In the application, the PHPStan run that analyses the file calling `createS3` and `createLambda` went from 1638 MB to 440.5 MB. That second pair includes the rest of the project bootstrap and is not reproduced by the scripts here. This avoids the memory cost. It does not fix PHPStan's handling of the client array shapes.

## Survey chart

`results/sdk-memory.csv` is an earlier survey of more versions, made by `sample-memory.sh`. That script is not part of the pinned reproduction: `probe/` is gitignored, and each version is `composer update`d at run time, so dependencies are not frozen. `total_mb` converts PHPStan's already-rounded total (`1.26 GB` becomes `1290.2`). The horizontal axis is the versions that were sampled, not an even timeline. 3.396.0 is stored as 1198.1, below 3.395.0; that is the recorded point.

The locked remeasurement agrees with the survey on the step itself: 3.394.12 reports 326.5 MB and 3.395.0 reports 1.26 GB.

`results/sdk-memory-2.4-tip.csv` repeats that survey from 3.394.8 through 3.412.0 with PHPStan `2.4.x-dev@5194b69` (`2.4.0-36-g5194b69f6`), run from a checkout of the `2.4.x` branch rather than the 2.4.0 phar. That commit includes `8884ad343`, which stops a file that merely names a class from depending on every type in its `@method` and `@property` tags. Each of those ten releases reports **84.5 MB**. The 3.395.0 step is gone. The `@method` counts match the 2.4.0 rows (860 on 3.394.8, 910 on 3.412.0).

![Reported peak by sampled AWS SDK version](results/sdk-memory.png)

Redraw with `python3 plot-memory.py` (matplotlib, DejaVu Sans). The tip series is the second line when `results/sdk-memory-2.4-tip.csv` is present. Regenerate it with `sample-memory.sh --phpstan <2.4.x bin> --csv results/sdk-memory-2.4-tip.csv --log-prefix composer-tip --phpstan-label <version>`.
