<?php

declare(strict_types=1);

function repro_sdk(string $key, string $secret): Aws\Sdk
{
    return new Aws\Sdk([
        'region' => 'ap-northeast-1',
        'version' => 'latest',
        'credentials' => [
            'key' => $key,
            'secret' => $secret,
        ],
    ]);
}
