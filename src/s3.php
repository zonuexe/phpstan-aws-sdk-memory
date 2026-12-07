<?php

declare(strict_types=1);

function repro_s3(string $key, string $secret): Aws\S3\S3Client
{
    return new Aws\S3\S3Client([
        'region' => 'ap-northeast-1',
        'version' => 'latest',
        'credentials' => [
            'key' => $key,
            'secret' => $secret,
        ],
    ]);
}
