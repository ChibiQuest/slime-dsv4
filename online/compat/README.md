# 184 训练补丁

此目录包含构建 `reference` 阶段所需的七份项目训练补丁、一份上游 Torch-NPU 2.13 兼容修正和一份 Triton CUDA 构建身份修正。项目补丁已获所有者授权公开，其余源码由构建脚本从固定上游提交获取。

| 文件 | 作用范围 |
|---|---|
| `megatron-pp.patch` | Megatron-LM 流水线通信 |
| `adaptor-args.patch` | MegatronAdaptor 参数 |
| `megatron-bridge.patch` | Megatron-Bridge 模型导入 |
| `950-pageable-weight-backup.patch` | Slime 的 950 权重备份 |
| `slime-main-sync.patch` | Slime 与主线 SGLang 的权重同步 |
| `950-gdn-split-ub.patch` | 950 GDN 算子 |
| `950-fla-conv-dx-ub.patch` | 950 FLA 卷积反向算子 |
| `torch-npu-dynamo-seeds.patch` | 将随机种子函数移入 Dynamo skip 规则，与上游 SGLang 9.2.0 Dockerfile 的修正一致 |
| `triton-cuda-build-guard.patch` | CUDA 后端必须确认 Torch 是 CUDA 构建，避免 NPU 适配映射导致双驱动误判 |

[`apply-training.sh`](../apply-training.sh) 会在源码或已安装的算子目录中严格应用补丁。[补丁校验清单](../compat.sha256) 校验输入，[运行文件清单](../runtime.sha256) 校验补丁后的十一个文件，其中九个与原训练环境对应，另两个为新 Torch-NPU 的 Dynamo 规则和 Triton CUDA 驱动判断。

Torch-NPU 修正来源见 [SGLang 官方 Dockerfile](https://github.com/sgl-project/sglang/blob/main/docker/npu.Dockerfile)。
