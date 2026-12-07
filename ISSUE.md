# Draft for phpstan/phpstan

Title: High peak memory analysing an `Aws\Sdk` return type with aws-sdk-php 3.395.0

With PHPStan 2.4.0, PHP 8.5.12, level 0 and `--debug -vvv`, analysing the file below reports a PHP allocator peak of 326.5 MB with [`aws/aws-sdk-php` 3.394.12](https://github.com/aws/aws-sdk-php/releases/tag/3.394.12) and 1.26 GB with [3.395.0](https://github.com/aws/aws-sdk-php/releases/tag/3.395.0). The number is PHPStan's `total` line (`memory_get_peak_usage(true)` at an analysis callback, binary units, two decimal places). No SDK method is called. PHPStan 2.3.7 reports the same 1.26 GB peak on SDK [3.411.0](https://github.com/aws/aws-sdk-php/releases/tag/3.411.0).

```php
function repro_sdk_hint(): Aws\Sdk
{
    throw new RuntimeException('not called');
}
```

`--debug --memory-limit=1G` on SDK [3.411.0](https://github.com/aws/aws-sdk-php/releases/tag/3.411.0) dies while allocating in `ConstantArrayTypeBuilder.php` line 106. The fatal error truncates the stack. That is where this run ran out of memory, not a profile of the retained data.

A copy of [3.411.0](https://github.com/aws/aws-sdk-php/releases/tag/3.411.0) `Sdk.php` that keeps only the `createS3` and `createLambda` docblock tags reports 128.5 MB for the same file. Those methods are `__call`, so the edit does not change runtime behaviour. It also removes return-type information, so the lower peak shows that the cost follows the factory tags that remain. It does not isolate array shapes from the rest of the client phpdoc.

The locked trees show that [3.395.0](https://github.com/aws/aws-sdk-php/releases/tag/3.395.0) adds `@phpstan-method` tags with inlined array shapes on the client classes named by `Aws\Sdk`, while `Sdk.php` keeps the same 860 `@method` tags. Counts and file sizes are in the [repository README](https://github.com/zonuexe/phpstan-aws-sdk-memory/blob/master/README.md).

## Expected output

Analysing this file, which does not call an AWS factory, finishes within a 1 GiB limit.

## Steps

PHP >= 8.4.1, `ext-simplexml`, Composer plugins enabled. No AWS credentials.

```bash
composer install
composer compare-cliff
composer reproduce
```

https://github.com/zonuexe/phpstan-aws-sdk-memory
