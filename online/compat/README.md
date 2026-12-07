# 184 训练补丁

此目录包含构建 `reference` 阶段所需的七份最小补丁，已获项目所有者授权公开。它们之外的源码由构建脚本从固定上游提交获取。

| 文件 | 作用范围 |
|---|---|
| `megatron-pp.patch` | Megatron-LM 流水线通信 |
| `adaptor-args.patch` | MegatronAdaptor 参数 |
| `megatron-bridge.patch` | Megatron-Bridge 模型导入 |
| `950-pageable-weight-backup.patch` | Slime 的 950 权重备份 |
| `slime-main-sync.patch` | Slime 与主线 SGLang 的权重同步 |
| `950-gdn-split-ub.patch` | 950 GDN 算子 |
| `950-fla-conv-dx-ub.patch` | 950 FLA 卷积反向算子 |

[`apply-training.sh`](../apply-training.sh) 会在源码或已安装的算子目录中严格应用补丁。[补丁校验清单](../compat.sha256) 校验输入，[运行文件清单](../runtime.sha256) 校验补丁后的九个关键文件与 184 原训练环境一致。`upstream` 阶段可单独构建。
