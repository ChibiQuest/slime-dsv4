#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "Usage: bash build.sh /path/to/offline-bundle" >&2
    exit 2
fi

recipe=$(cd "$(dirname "$0")" && pwd)
bundle=$(cd "$1" && pwd)
base=slime-pr154:sglang-main-303484f3-a5-grpo4x4
base_id=sha256:29d23814fd057a5cc661801858757cdc69fc653785aeb6c922d99f3931430973
if [[ "$(docker image inspect -f '{{.Id}} {{.Architecture}}' "$base")" != "$base_id arm64" ]]; then
    echo "Expected the original A5 arm64 GRPO base image $base ($base_id)." >&2
    exit 1
fi

context=$(mktemp -d)
trap 'rm -rf -- "$context"' EXIT
mkdir -p "$context/inputs/wheels"
cp "$recipe/Dockerfile" "$context/"
cp -R "$recipe/checksums" "$recipe/patches" "$context/"
cp "$bundle/context/MindSpeed-Bridge.tar.gz" "$bundle/context/MindSpeed.tar.gz" "$context/inputs/"
cp "$bundle/slime-grpo-fla/gdn-fla/MindSpeed-Ops.tar.gz" "$context/inputs/"
cp "$bundle/context/wheels/megatron_energon-7.3.2-py3-none-any.whl" \
   "$bundle/context/wheels/multi_storage_client-0.50.0-cp312-cp312-manylinux_2_17_aarch64.manylinux2014_aarch64.whl" \
   "$context/inputs/wheels/"
(cd "$context/inputs" && sha256sum -c ../checksums/inputs.sha256)
docker build --network none -t "${IMAGE_TAG:-slime-local:sglang-main-a5-msb6142ca74}" "$context"
