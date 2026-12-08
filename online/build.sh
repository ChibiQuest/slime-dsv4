#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

[[ $# == 0 ]] || { echo 'Usage: bash online/build.sh' >&2; exit 2; }
target=reference
for input in Dockerfile.online online/sources.sh online/download.sh online/constraints.txt checksums/bridge-package.sha256 patches/sha256sums online/runtime.sha256 online/ascendc-runtime.sha256 online/check-ascendc-install.py; do
    [[ -s $input ]] || { echo "Missing build input: $input" >&2; exit 1; }
done
sha256sum --quiet -c patches/sha256sums
if [[ ${CHECK_ONLY:-0} == 1 ]]; then echo "Build inputs verified: $target"; exit 0; fi

platform=$(docker version --format '{{.Server.Os}}/{{.Server.Arch}}')
[[ $platform == linux/arm64 ]] || { echo "Expected linux/arm64 Docker, found $platform" >&2; exit 1; }
base=${CANN_BASE:-quay.io/ascend/cann:9.2.0-950-ubuntu22.04-py3.12@sha256:5c7a84895b65f89030b0b13c80ca9e1436b7f4ba6da8312dc9c9f6c535fa4070}
if [[ ${PULL_BASE:-1} == 1 ]]; then docker pull "$base"; fi
actual=$(docker image inspect -f '{{.Id}} {{.Architecture}}' "$base")
[[ $actual == 'sha256:4b9e1327dc15f95718f2f847a1a303ea5a866cf5dd69084705e1e0a18467bd35 arm64' ]] || {
    echo "Unexpected CANN base: $actual" >&2; exit 1;
}
options=(--build-arg "CANN_BASE=$base")
for variable in FLA_NPU_WHEEL_URL EXPECTTEST_WHEEL_URL; do
    if [[ -n ${!variable:-} ]]; then options+=(--build-arg "$variable=${!variable}"); fi
done
if [[ -n ${BUILD_NETWORK:-} ]]; then options+=(--network "$BUILD_NETWORK"); fi
if [[ ${NO_CACHE:-0} == 1 ]]; then options+=(--no-cache); fi
for variable in http_proxy https_proxy no_proxy HTTP_PROXY HTTPS_PROXY NO_PROXY; do
    if [[ -n ${!variable:-} ]]; then options+=(--build-arg "$variable"); fi
done
docker build "${options[@]}" --target "$target" -f Dockerfile.online \
    -t "${IMAGE_TAG:-slime-local:a5-cann920-$target}" .
