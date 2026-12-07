#!/usr/bin/env bash
set -euo pipefail
dest=$1
mkdir -p "$dest"
cd "$dest"
get() {
    local url=$1 digest=$2 name=${1##*/}
    curl --fail --location --retry 3 --output "$name" "$url"
    printf '%s  %s\n' "$digest" "$name" | sha256sum -c -
}
kernel=https://github.com/sgl-project/sgl-kernel-npu/releases/download
foundation=2026.9.0.post11
main=2026.11.0.post18
get "$kernel/$foundation/custom-ops-$foundation-torch2.10.0-cann9.1.0-950-aarch64.zip" 83aaebd169912a14b03a956ea82e2a386f8a05a6721799303d4bcb4c72990f66
get "$kernel/$foundation/ops-transformer-$foundation-torch2.10.0-cann9.1.0-950-aarch64.zip" 0557ea671cb8e8383dec7c1a3e7e5185cff1a5536e60aaa3fde612d1bcf2f9e5
get "$kernel/$foundation/sgl-kernel-npu-$foundation-torch2.10.0-py312-cann9.1.0-950-aarch64.zip" 60bb3130ccc752c763e5dd93aab09a561d96610fcb66b88fcef504c927ef20c5
get "$kernel/$main/sgl-kernel-npu-$main-torch2.10.0-py312-cann9.1.0-950-aarch64.zip" df62c4f4c305a563a6ab44e32e217d19b81ba7f001bbd5a9cf171bba46e04614
get https://github.com/triton-lang/triton-ascend/releases/download/v3.2.2/triton_ascend-3.2.2-cp312-cp312-manylinux_2_27_aarch64.manylinux_2_28_aarch64.whl 259ef27091a11648b4813d5d590bb3118ba395418254b78a93f522bdf0468346
