# 184 训练补丁

此目录包含构建 `reference` 阶段所需的十一份兼容补丁。新增两份将已验证的输出替代与图更新顺序纳入 r4 镜像。项目补丁已获所有者授权公开，其余源码由构建脚本从固定上游提交获取。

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
| `950-gdn-output-generic.patch` | 以已验证的 FLA 通用输出 kernel 替代 Ascend 输出路径，固定 BK/BV=32，按 grid 上限切分；保留其他 Ascend 前后向算子 |
| `sglang-npu-graph-update-serial.patch` | 等待图更新任务完成后再回放，避免更新任务与 replay 重叠 |

[`apply-training.sh`](../apply-training.sh) 会在源码或已安装的算子目录中严格应用补丁。[补丁校验清单](../compat.sha256) 校验输入，[运行文件清单](../runtime.sha256) 校验补丁后的十三个文件，新增 FLA 输出路径与 SGLang NPU 图后端源码。重装相关 wheel 或源码后，必须重新严格应用补丁并核对哈希。

输出函数的计算体与实际通过捕获和两轮在线验证的临时实现经 AST 一致性检查；图补丁结果与实际挂载文件逐字节一致。无需安装有限值探针或挂载临时模型工厂。现有证据尚不能证明 block pointer 是唯一根因，也不能用两轮全零奖励结果替代百步精度与性能验收。

Torch-NPU 修正来源见 [SGLang 官方 Dockerfile](https://github.com/sgl-project/sglang/blob/main/docker/npu.Dockerfile)。
