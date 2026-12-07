#!/usr/bin/env bash
# Fetch into a new workspace. The public PR contains the Slime and third-party patch series.
set -euo pipefail
workspace=${WORKSPACE:-/workspace}
mkdir -p "$workspace"
cd "$workspace"
export GIT_AUTHOR_NAME=builder GIT_COMMITTER_NAME=builder
export GIT_AUTHOR_EMAIL=builder@localhost GIT_COMMITTER_EMAIL=builder@localhost
export GIT_TERMINAL_PROMPT=0

checkout() {
    local dir=$1 url=$2 commit=$3 ref=${4:-$3}
    git init -q "$dir"
    git -C "$dir" remote add origin "$url"
    # Prefer the pinned object even when the merge-request head or tag later moves.
    if ! git -C "$dir" fetch --no-tags --depth=1 origin "$commit"; then
        git -C "$dir" fetch --no-tags --depth=1 origin "$ref"
    fi
    git -C "$dir" checkout -q --detach FETCH_HEAD
    test "$(git -C "$dir" rev-parse HEAD)" = "$commit"
}

checkout slime-ascend https://gitcode.com/Ascend/slime-ascend.git \
    4da343cba86cf07abb6e17ec17f5d7aa2633c1d4 refs/merge-requests/154/head
patches="$workspace/slime-ascend/patches/third_party"
checkout slime-ascend/slime https://github.com/THUDM/slime.git 18868a79b0b083a093798a94ed0f8cb4f71b9c14
(cd slime-ascend && bash build.sh --skip-submodule)

checkout sglang https://github.com/sgl-project/sglang.git e00930c5489053f26d86b179cee0d087f846acbb refs/tags/v0.5.21
for f in sglang.patch sglang-top_p.patch sglang-release_hicache.patch sglang-pull_weights.patch sglang-deterministic.patch; do
    git -C sglang apply --index "$patches/sglang/$f"
done
git -C sglang commit -qm 'Apply PR154 SGLang integration'
git -C sglang am "$patches/sglang/0001-v0.5.21-tms-forward-graph-args.patch"

checkout sgl-kernel-npu https://github.com/sgl-project/sgl-kernel-npu.git 9765e27532b8f854717eba1d3fb9a0bb97a0c887
git -C sgl-kernel-npu am "$patches"/sgl-kernel-npu/000{1,2,3}-*.patch
checkout Megatron-LM https://github.com/NVIDIA/Megatron-LM.git 4b4acac9a1d28ea6829c8d4f566d75698a21249d
git -C Megatron-LM am "$patches/megatron/megatron-npu-v040-rebased.patch" "$patches/megatron/0002-ascend-async-checkpoint-worker.patch"
checkout Megatron-Bridge https://github.com/NVIDIA-NeMo/Megatron-Bridge.git fcbb6031103d0ca845c1a54d4fee55ecfcca17b6
checkout mbridge https://github.com/ISEEKYAN/mbridge.git 89eb10887887bc74853f89a4de258c0702932a1c
git -C mbridge am "$patches/mbridge/0001-fix-device-type.patch"
checkout MegatronAdaptor https://gitcode.com/Ascend/MegatronAdaptor.git eb0e5043438dd753099432bc3b3d8e5916ed1844
git -C MegatronAdaptor am "$patches/megatron-adaptor/0001-async-preload-pickle.patch"
checkout TransformerEngineNPU https://gitcode.com/Ascend/TransformerEngineNPU.git cb43bfcd033686c9ad90765db337bf4866c7460d
checkout MindSpeed-Bridge https://gitcode.com/Ascend/MindSpeed-Bridge.git ba180823f4ec5e9b88bd7026f058529477ac16cf

checkout sglang-main https://github.com/sgl-project/sglang.git 303484f3da5789f0a405bc8cfc158dff6d3791b8
checkout bridge-upgrade/MindSpeed-Bridge https://gitcode.com/Ascend/MindSpeed-Bridge.git 6142ca74e45bf083630171672c72870e27d8bf22
checkout bridge-upgrade/MindSpeed https://gitcode.com/Ascend/MindSpeed.git 83654268ad10020d332a40718eee1a49f9c5178c
checkout bridge-upgrade/MindSpeed-Ops https://gitcode.com/Ascend/MindSpeed-Ops.git d8a496617404245c02d2f91fb65fafffda9072dd
