# 联网配方验证记录

验证日期为 2026-12-07，主机为 Linux arm64、Ascend 950DT。验证按阶段进行，保留了原训练镜像与任务，所有新构建使用独立标签。

| 检查 | 结果 |
|---|---|
| 最终 `sources.sh` 从空目录检出并应用 PR154 的固定源码及补丁 | 退出码 0 |
| 公开的四个 950 ZIP 与 Triton-Ascend wheel 下载及 SHA-256 | 通过 |
| CANN 后的基础训练环境、SGLang main 和新版 Bridge 无缓存联网重建 | 全部 36 步通过，退出码 0 |
| 七份最小训练补丁 | 严格应用成功 |
| 九个关键运行文件与历史训练镜像哈希对照 | 全部一致 |
| 固定公开提交的 DAPO 下载及 SHA-256 | 与历史训练文件一致 |
| Megatron-Core 安装版本 | `0.19.2` |
| 最终新镜像 `verify.py` | 全部关键版本与 CPU 导入通过，退出码 0 |

无缓存主流程产物为 `slime-local:online-a5-184-ref`，镜像 ID 为 `sha256:6d82b74822ad3fa39718b520a0625267f3b3ca2cf67a3a82985990d99dabf372`。在此基础上继续构建并验证公开数据下载、运行文件校验和 Megatron 元数据修正。最终 CPU 检查针对新构建产物执行，未借用历史训练镜像的 Python 依赖。

最终验证产物为 `slime-local:a5-online-reference-v2`，镜像 ID 为 `sha256:376720adb443bbcd0a260a6bbc664d04274c4483dcc77d10d61af83e2f7102e4`。其 [303 项 Python 包实装版本](../versions/online-python-packages.txt) 随仓库记录。这份清单记录本次解析结果；配方中的固定版本和源码提交由 Dockerfile、下载脚本及 constraints 定义。

版本修正验证清除了首次 Git 安装生成的旧 Megatron 元数据后重新安装。提交的配方在首次安装之前设置 `NO_VCS_VERSION=1`，避免生成该旧元数据。保留源码与 Git 信息，九个运行文件的内容未因此改变。

CANN 基础镜像使用已核验 config ID 的本地缓存。公开 Quay arm64 manifest 已核对，但本机 Docker daemon 直接拉取超时，所以本轮不包含空镜像库拉取验证。系统使用组织的联网出口与 CA 证书，证书和代理配置均未提交到仓库。

CPU 检查挂载宿主驱动库，未分配 NPU。检查期间的设备枚举警告不能用于判断 NPU 训练结果。本轮没有重新执行单卡算子数值测试或八卡训练，也没有验证新镜像的 reward、梯度或吞吐。
