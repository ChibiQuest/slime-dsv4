# Ascend A5 / CANN 9.2.0 的 SGLang GRPO 构建

本仓库提供当前 CANN 9.2.0 + AscendC GDN 的 Dockerfile、固定依赖下载脚本、四份补丁及校验文件。模型权重和训练数据在运行时挂载，构建不下载数据集。

在可联网的 Linux arm64 Docker 主机执行：

```bash
git clone https://github.com/ChibiQuest/slime-dsv4.git
cd slime-dsv4
bash online/build.sh
```

默认生成 `slime-local:a5-cann920-reference`。基础镜像固定为 `quay.io/ascend/cann:9.2.0-950-ubuntu22.04-py3.12@sha256:5c7a84895b65f89030b0b13c80ca9e1436b7f4ba6da8312dc9c9f6c535fa4070`，脚本核验 arm64 架构和镜像 config ID。

构建网络需要访问 Quay、Ubuntu ports apt、GitHub、GitCode、GitHub Releases、PyPI、PyTorch CPU wheel 源、Rust 和 crates.io。可用 `IMAGE_TAG=your-tag bash online/build.sh` 更改标签。构建脚本会传递当前 shell 的标准代理环境变量；组织网络需要的 CA 公共证书可放入被 Git 忽略的 `online/trust/*.crt`，凭据不写入仓库。

## 当前补丁与版本

保留原两份兼容补丁，新增实际运行的 AscendC 接入和 KKT 数值稳定修复：

| 文件 | 当前构建中的作用 |
|---|---|
| `patches/cann920-bridge.patch` | Slime 与 Bridge 参数共享，以及显式绑定请求的 GDN 后端 |
| `patches/cann920-runtime.patch` | 当前 Megatron/Slime/950 兼容修正、Torch-NPU Dynamo、Triton 后端判断、GDN 通用输出及串行图更新 |
| `patches/cann920-ascendc.patch` | Qwen3.5-VL 工厂固定绑定 Bridge `flash_gated_delta_rule`，设置 `use_ascend_gdn=True`、`use_triton_gdn=False` |
| `patches/cann920-ascendc-kkt.patch` | AscendC 前置 Triton KKT 改用因果掩码后的 `exp(g_i-g_j)`，避免拆分指数溢出 |

Dockerfile 严格应用补丁（`--fuzz=0`），保留原十三项运行文件校验，并新增模型工厂和 KKT 源码校验。清单见 `patches/sha256sums`、`online/runtime.sha256`、`online/ascendc-runtime.sha256`。KKT 原文件为 CRLF，补丁保留其行尾；Git 属性将该补丁设为 `-text`，应用必须带 `--binary`。

当前 Qwen3.5-VL 工厂固定使用 AscendC。旧通用 FLA 输出补丁保留供其他 FLA 路径使用，本训练工厂不再安装临时输出替代模块，也不需要外部源码挂载。

| 组件 | 固定版本 |
|---|---|
| CANN / Python | 9.2.0 B237 / 3.12.15 |
| Torch / torch-npu | 2.13.0+cpu / 2.13.0 |
| Triton / Triton-Ascend | 3.6.0 / 3.6.0+dev20261105160244 |
| SGLang | `303484f3da5789f0a405bc8cfc158dff6d3791b8` |
| MindSpeed-Bridge | `6142ca74e45bf083630171672c72870e27d8bf22` |
| MindSpeed | `83654268ad10020d332a40718eee1a49f9c5178c` |
| FLA / Transformers | 0.5.2 / 5.19.0 |
| AscendC GDN A5 包 / expecttest | flash-linear-attention-npu-a5 26.10.0 / 0.3.0 |

其余固定源码和发行包见 `online/sources.sh`、`online/download.sh`。间接依赖的解析仍可能随软件源变化。

AscendC wheel 使用官方 GitHub Release，expecttest 使用 PyPI；均固定 SHA-256，以 `--no-deps` 安装，避免升级 Torch、torch-npu 或 Triton。Dockerfile 预配置包内 OPP 路径。可用 `FLA_NPU_WHEEL_URL`、`EXPECTTEST_WHEEL_URL` 指定内容相同的缓存地址，哈希检查始终强制执行。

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
