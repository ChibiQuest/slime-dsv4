#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

if [[ $# -gt 1 || ( $# -eq 1 && $1 != --load-base-only ) ]]; then
    echo 'Usage: bash build.sh [--load-base-only]' >&2
    exit 2
fi
platform=$(docker version --format '{{.Server.Os}}/{{.Server.Arch}}')
[[ $platform == linux/arm64 ]] || { echo "Expected linux/arm64 Docker, found $platform" >&2; exit 1; }
sha256sum --quiet -c SHA256SUMS

base=slime-ascend:9.1.0-a5-py3.12-pr154-4da343c-step1
expected=sha256:e8b41c0b836610ad1b0e24b76ed7b0f4f6f423db805be446c1ef5051792e60ca
if ! docker image inspect "$base" >/dev/null 2>&1; then
    docker load -i base/pr154-a5-base.tar.gz
fi
actual=$(docker image inspect -f '{{.Id}} {{.Architecture}}' "$base")
[[ $actual == "$expected arm64" ]] || { echo "Unexpected base image: $actual" >&2; exit 1; }
if [[ ${1:-} == --load-base-only ]]; then exit 0; fi

image=${IMAGE_TAG:-slime-local:sglang-main-a5-msb6142ca74}
docker build --pull=false --network none -t "$image" .
docker image inspect -f 'Built {{.Id}} {{.Os}}/{{.Architecture}}' "$image"
