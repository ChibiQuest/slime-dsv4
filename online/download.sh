#!/usr/bin/env bash
set -euo pipefail
dest=$1
mkdir -p "$dest"
cd "$dest"
get() {
    local url=$1 digest=$2 name=${1##*/}
    name=${name//%2B/+}
    curl --fail --location --retry 3 --output "$name" "$url"
    printf '%s  %s\n' "$digest" "$name" | sha256sum -c -
}
kernel=https://github.com/sgl-project/sgl-kernel-npu/releases/download
main=2026.11.0.post18
get "$kernel/$main/sgl-kernel-npu-$main-torch2.13.0-py312-cann9.2.0-950-aarch64.zip" bf7cfceba476659340c4827c032c5612b5b266fab1c9873b63b7bf7c45af77c6
get https://ascend-triton-open.obs.cn-north-4.myhuaweicloud.com/triton-ascend/20261105160244/triton_ascend-3.6.0%2Bdev20261105160244-cp312-cp312-manylinux_2_27_aarch64.manylinux_2_34_aarch64.whl 2e9f1a28b078b293bb10ca7d5f0718d093f8907c3fe18ec61d1761b7af20941b
