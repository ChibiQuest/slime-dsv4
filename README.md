# Ascend A5 / CANN 9.2.0 的 SGLang GRPO 构建

本仓库只提供当前 CANN 9.2.0 构建所需的 Dockerfile、固定依赖下载脚本、两份完整补丁及校验文件。模型权重和训练数据在运行时挂载，构建不下载数据集。

在可联网的 Linux arm64 Docker 主机执行：

```bash
git clone https://github.com/ChibiQuest/slime-dsv4.git
cd slime-dsv4
bash online/build.sh
```

默认生成 `slime-local:a5-cann920-reference`。基础镜像固定为 `quay.io/ascend/cann:9.2.0-950-ubuntu22.04-py3.12@sha256:5c7a84895b65f89030b0b13c80ca9e1436b7f4ba6da8312dc9c9f6c535fa4070`，脚本核验 arm64 架构和镜像 config ID。

构建网络需要访问 Quay、Ubuntu ports apt、GitHub、GitCode、GitHub Releases、PyPI、PyTorch CPU wheel 源、Rust 和 crates.io。可用 `IMAGE_TAG=your-tag bash online/build.sh` 更改标签。构建脚本会传递当前 shell 的标准代理环境变量；组织网络需要的 CA 公共证书可放入被 Git 忽略的 `online/trust/*.crt`，凭据不写入仓库。

## 当前补丁与版本

只保留两份按构建阶段组织的完整补丁，旧的零散补丁文件和历史验证资料已从 main 移除：

| 文件 | 当前构建中的作用 |
|---|---|
| `patches/cann920-bridge.patch` | Slime 与 Bridge 参数共享，以及显式绑定请求的 GDN 后端 |
| `patches/cann920-runtime.patch` | 当前 Megatron/Slime/950 兼容修正、Torch-NPU Dynamo、Triton 后端判断、GDN 通用输出及串行图更新 |

这些是当前构建需要的完整修改；必要的兼容逻辑已合并。Dockerfile 严格应用补丁（`--fuzz=0`），并校验两项 Slime 源码及十三项关键运行文件。补丁输入哈希见 `patches/sha256sums`，运行文件哈希见 `online/runtime.sha256`。

| 组件 | 固定版本 |
|---|---|
| CANN / Python | 9.2.0 B237 / 3.12.15 |
| Torch / torch-npu | 2.13.0+cpu / 2.13.0 |
| Triton / Triton-Ascend | 3.6.0 / 3.6.0+dev20261105160244 |
| SGLang | `303484f3da5789f0a405bc8cfc158dff6d3791b8` |
| MindSpeed-Bridge | `6142ca74e45bf083630171672c72870e27d8bf22` |
| MindSpeed | `83654268ad10020d332a40718eee1a49f9c5178c` |
| FLA / Transformers | 0.5.2 / 5.19.0 |

其余固定源码和发行包见 `online/sources.sh`、`online/download.sh`。间接依赖的解析仍可能随软件源变化。

## 检查与运行文件

只检查构建输入：

```bash
CHECK_ONLY=1 bash online/build.sh
```

成品 CPU 导入检查（不分配设备）：

```bash
docker run --rm --runtime runc --network none \
  -v /usr/local/Ascend/driver:/usr/local/Ascend/driver:ro \
  slime-local:a5-cann920-reference python3 /opt/slime-a5-build/verify.py
```

运行训练需要 Ascend 950DT、匹配的宿主驱动/固件和 Ascend Docker Runtime。先确认 `npu-smi info` 和 Docker 的 `ascend` runtime 正常。模型目录挂载到 `/models/Qwen3.5-35B-A3B`，数据目录挂载到 `/data`；默认 `HF_CHECKPOINT=/models/Qwen3.5-35B-A3B`、`PROMPT_DATA=/data/dapo-math-17k.jsonl`，可用运行时环境变量覆盖。设备空闲时可执行 `verify.py --npu` 与 `/opt/slime-a5-build/check-gdn.py` 做设备检查。

当前构建的实际验证范围见 [验证记录](online/validation.md)。
