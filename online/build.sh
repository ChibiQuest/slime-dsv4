#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

target=${1:-reference}
[[ $# -le 1 && ( $target == reference || $target == upstream ) ]] || {
    echo 'Usage: bash online/build.sh [reference|upstream]' >&2
    exit 2
}
for input in Dockerfile.online online/sources.sh online/download.sh online/constraints.txt checksums/bridge-package.sha256 patches/slime-bridge-args.patch patches/qwen35-gdn-fla.patch; do
    [[ -s $input ]] || { echo "Missing build input: $input" >&2; exit 1; }
done
if [[ $target == reference ]]; then
    sha256sum --quiet -c online/compat.sha256
    [[ -s online/runtime.sha256 && -s online/apply-training.sh ]] || {
        echo 'Missing training verification inputs' >&2; exit 1;
    }
fi
if [[ ${CHECK_ONLY:-0} == 1 ]]; then echo "Build inputs verified: $target"; exit 0; fi

platform=$(docker version --format '{{.Server.Os}}/{{.Server.Arch}}')
[[ $platform == linux/arm64 ]] || { echo "Expected linux/arm64 Docker, found $platform" >&2; exit 1; }
base=${CANN_BASE:-quay.io/ascend/cann:9.1.0-950-ubuntu22.04-py3.12@sha256:0e5eaed7ebfae929b377c8f16acda3114bef58fd27ba6f7a3d2ef9c7089aa230}
if [[ ${PULL_BASE:-1} == 1 ]]; then docker pull "$base"; fi
actual=$(docker image inspect -f '{{.Id}} {{.Architecture}}' "$base")
[[ $actual == 'sha256:33b55f161cda6019a758c9d7a9aaeea009ec1b1849a94b92ffa53b876fad508f arm64' ]] || {
    echo "Unexpected CANN base: $actual" >&2; exit 1;
}
options=(--build-arg "CANN_BASE=$base")
for variable in http_proxy https_proxy no_proxy HTTP_PROXY HTTPS_PROXY NO_PROXY; do
    if [[ -n ${!variable:-} ]]; then options+=(--build-arg "$variable"); fi
done
docker build "${options[@]}" --target "$target" -f Dockerfile.online \
    -t "${IMAGE_TAG:-slime-local:a5-online-$target}" .
