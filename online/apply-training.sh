#!/usr/bin/env bash
set -euo pipefail
patches=$(realpath "$1")
apply() {
    patch --batch --forward --fuzz=0 -p1 -d "$1" -i "$patches/$2"
}
site=$(python3 -c 'import sysconfig; print(sysconfig.get_path("purelib"))')
apply /workspace/Megatron-LM megatron-pp.patch
apply /workspace/MegatronAdaptor adaptor-args.patch
apply /workspace/Megatron-Bridge megatron-bridge.patch
apply /workspace/slime-ascend/slime 950-pageable-weight-backup.patch
apply /opt/grpo/slime 950-pageable-weight-backup.patch
apply /opt/grpo/slime slime-main-sync.patch
apply "$site" 950-gdn-split-ub.patch
apply "$site" 950-fla-conv-dx-ub.patch
apply "$site" torch-npu-dynamo-seeds.patch
apply "$site" triton-cuda-build-guard.patch
apply "$site" 950-gdn-output-generic.patch
apply /opt/sglang-main sglang-npu-graph-update-serial.patch
