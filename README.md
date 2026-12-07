# 昇腾 A5 上的 Qwen3.5 GRPO 环境

## 从公共 CANN 镜像联网重建

[`Dockerfile.online`](Dockerfile.online) 适用于可联网的 Linux arm64 Docker。它从 `quay.io/ascend/cann:9.2.0-950-ubuntu22.04-py3.12` 起步，构建时下载固定的 Git 提交、CANN 9.2.0 对应的 950 wheel、PyTorch/NPU、Triton、训练框架及其他依赖，在容器内重放 PR154 补丁。模型权重和训练数据在运行时另行挂载，构建不下载数据集。

执行以下命令，构建脚本先校验所需输入，再拉取并核验 CANN 基础镜像：

Quay 的 Linux arm64 manifest 为 `sha256:5c7a84895b65f89030b0b13c80ca9e1436b7f4ba6da8312dc9c9f6c535fa4070`，其 config 为 `sha256:4b9e1327dc15f95718f2f847a1a303ea5a866cf5dd69084705e1e0a18467bd35`。联网 Dockerfile 默认固定该 manifest。

```bash
git clone https://github.com/ChibiQuest/slime-dsv4.git
cd slime-dsv4
bash online/build.sh
```

当前构建版本为 **r4**。默认 `reference` 阶段应用十一份兼容补丁，并校验十三个关键运行文件；包含已验证的 GDN 通用输出替代和 NPU 图更新串行化，无需再挂载模型工厂、输出替代模块或图源码。构建命令不变，也可指定版本标签：

```bash
IMAGE_TAG=slime-local:a5-cann920-reference-r4 bash online/build.sh
```

```bash
docker run --rm --runtime runc --network none \
  -v /usr/local/Ascend/driver:/usr/local/Ascend/driver:ro \
  -v "$PWD/verify.py:/verify.py:ro" slime-local:a5-cann920-reference python3 /verify.py
```

构建机需要访问 Quay、Ubuntu apt 源、GitCode、GitHub 及 Release 下载、PyPI、PyTorch CPU wheel 源、Rust 和 crates.io。ARM64 的 `straw-queue 0.1.3` 从源码编译。若组织网络使用 TLS 检查，可将获准随镜像分发的站点 CA 公共证书（`*.crt`）放入 `online/trust/`。Docker 可用 `--build-arg https_proxy --build-arg http_proxy` 传递当前 shell 的代理设置。

训练时将模型目录挂载到 `/models/Qwen3.5-35B-A3B`，数据目录挂载到 `/data`。默认 `HF_CHECKPOINT=/models/Qwen3.5-35B-A3B`、`PROMPT_DATA=/data/dapo-math-17k.jsonl`，使用其他容器内路径时可通过 `docker run -e` 覆盖。镜像不包含模型权重或训练数据，构建无需访问 Hugging Face 数据集。

源码与补丁顺序见 [Git 下载脚本](online/sources.sh)，CANN 9.2.0 / Torch 2.13 的 950 wheel ZIP 及 Triton-Ascend wheel 的地址和 SHA-256 见 [发行包下载脚本](online/download.sh)。[联网构建说明及验证范围](online/README.md) 包含网络要求和当前验证状态。

### 宿主机要求

以下记录本次构建主机的版本。官方 SGLang 9.2.0 配套表使用 HDK 26.2.0、TorchNPU 2.13.0。当前宿主机仍有其他任务运行，本轮不改动宿主驱动。驱动、固件、Docker 和 Ascend Docker Runtime 由宿主机提供。目标机应先按其 950DT 机型部署匹配的软件包，并确认 `npu-smi info` 能枚举设备、Docker 已注册 `ascend` runtime。[昇腾容器运行时安装说明](https://www.hiascend.com/doc_center/source/zh/mindx-dl/50rc2/dockerruntime/dockerruntimeug/dlruntime_ug_007.html)

| 宿主组件 | 实测版本 |
|---|---|
| 硬件与 OS | 8 × Ascend 950DT，aarch64，openEuler 24.03 LTS-SP3，内核 `6.6.0-145.3.34.165.oe2403sp3.aarch64` |
| NPU 驱动 | `25.1.rc3.1`，驱动清单中的 Ascend HAL 为 `7.35.23` |
| 固件 | `version.info` 的 `Version=9.2.0.102.200`，`package_version=25.1.rc3.1` |
| 容器引擎 | Docker Server `18.09.0`，Ascend Docker Runtime `v26.2.0` |

```bash
uname -m
npu-smi info
docker info --format '{{json .Runtimes}}'
grep -E '^(Version|package_version)=' /usr/local/Ascend/{driver,firmware}/version.info
```

### 主要版本

| 组件 | 版本 |
|---|---|
| 容器 OS / Python | Ubuntu 22.04.5 / Python 3.12.15 |
| CANN / ATB | 9.2.0（V100R001C12SPC001B237）/ 9.2.0.B120 |
| PyTorch / torch-npu | 2.13.0+cpu / 2.13.0 |
| Triton / Triton-Ascend | 3.6.0 / 3.6.0+dev20261105160244 |
| SGLang | 303484f3da5789f0a405bc8cfc158dff6d3791b8 |
| MindSpeed-Bridge | 6142ca74e45bf083630171672c72870e27d8bf22 |
| MindSpeed | 83654268ad10020d332a40718eee1a49f9c5178c |
| MindSpeed-Ops | d8a496617404245c02d2f91fb65fafffda9072dd |
| Transformers / FLA | 5.19.0 / 0.5.2 |

联网构建镜像的 [Python 包实装版本](versions/online-python-packages.txt) 和 [CANN 组件记录](versions/cann-components.tsv) 随仓库提供。其他源码提交、二进制发布包及校验值见下载脚本。

### 验证范围

r4 延续 r3 的固定软件版本、Energon 依赖和 Triton CUDA 身份检查。新增输出路径使用 FLA 通用 Triton kernel，固定 BK/BV=32、num_warps=4，并按 Ascend grid 上限分段启动；其余 Ascend 前后向算子保留。图路径等待 `update_future.result()` 后才调用 `graph.replay()`。两项改动均在 `reference` 阶段写入镜像，`upstream` 阶段不包含这些训练补丁。

作为打包依据，相同输出替代已在两个独立进程中通过真实捕获输入的 GDN 前向及五项梯度 CPU 对照。原失败的 64 条样本完成一次非零梯度优化器步，grad_norm=0.1380375；去掉有限值探针后的两轮在线生成/训练成功退出，128 条样本保存张量全部有限，每版 1,026 个张量完整发布，引擎版本 1→2→3。

两轮在线奖励、优势和梯度范数均为零，不能据此认定学习收益。独立 100 步长跑在 2026-12-07 18:31 完成 16 步，15 步梯度非零，监控核心指标全部有限，尚未完成百步验收；其运行实例仍使用 r3 镜像加等效外部挂载，本次构建没有重启该实例。新打包输出函数的计算体与已验证替代模块经 AST 一致性核对；图源码与已验证挂载文件逐字节一致。r4 缓存构建和 CPU 导入验证已通过，具体条件及证据见 [验证记录](online/validation.md)；r4 成品的设备回归及长跑精度仍待验证。
