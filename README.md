# 昇腾 A5 上的 Qwen3.5 GRPO 环境

## 从公共 CANN 镜像联网重建

[`Dockerfile.online`](Dockerfile.online) 适用于可联网的 Linux arm64 Docker。它从 `quay.io/ascend/cann:9.2.0-950-ubuntu22.04-py3.12` 起步，构建时下载固定的 Git 提交、CANN 9.2.0 对应的 950 wheel、PyTorch/NPU、Triton、训练框架及其他依赖，在容器内重放 PR154 补丁。模型权重在运行时另行挂载。

执行以下命令，构建脚本先校验所需输入，再拉取并核验 CANN 基础镜像：

Quay 的 Linux arm64 manifest 为 `sha256:5c7a84895b65f89030b0b13c80ca9e1436b7f4ba6da8312dc9c9f6c535fa4070`，其 config 为 `sha256:4b9e1327dc15f95718f2f847a1a303ea5a866cf5dd69084705e1e0a18467bd35`。联网 Dockerfile 默认固定该 manifest。

```bash
git clone https://github.com/ChibiQuest/slime-dsv4.git
cd slime-dsv4
bash online/build.sh
```

七份项目训练补丁、一份上游 Torch-NPU 兼容修正及一份 Triton CUDA 构建身份修正已随仓库提供。默认构建的 `reference` 阶段会应用这些补丁，并校验十一个关键运行文件。

```bash
docker run --rm --runtime runc --network none \
  -v /usr/local/Ascend/driver:/usr/local/Ascend/driver:ro \
  -v "$PWD/verify.py:/verify.py:ro" slime-local:a5-cann920-reference python3 /verify.py
```

构建机需要访问 Quay、Ubuntu apt 源、GitCode、GitHub 及 Release 下载、PyPI、PyTorch CPU wheel 源、Rust 和 crates.io。ARM64 的 `straw-queue 0.1.3` 从源码编译。若组织网络使用 TLS 检查，可将获准随镜像分发的站点 CA 公共证书（`*.crt`）放入 `online/trust/`。Docker 可用 `--build-arg https_proxy --build-arg http_proxy` 传递当前 shell 的代理设置。训练时挂载模型到 `/models/Qwen3.5-35B-A3B`。`reference` 阶段还需访问 Hugging Face，它从固定的公开数据集提交下载 DAPO JSONL 并校验 SHA-256，与 184 的训练文件逐字节对应。[公开 DAPO 数据集](https://huggingface.co/datasets/zhuzilin/dapo-math-17k/tree/2e65612930298bde4c5d58fd97b3f23a483aaff9)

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

CANN 9.2.0 配方的 44 步构建已完成，十个关键运行文件和 DAPO 数据 SHA-256 校验通过。26 个主要包版本、Slime / Bridge / FLA 导入、DeepEP / 950 算子库 / Torch Memory Saver / Triton Ascend 后端加载均通过。基于本轮镜像更新了 Python、Ubuntu 和 CANN 实装清单。

释放设备后，NPU 基础前后向和 GDN BF16 小样本的前后向 CPU 对照均通过。首次八卡训练在 Bridge 数据模块导入处发现 Energon 依赖缺失，现已按旧版完成 100 步的环境补齐固定版本，并扩展 verify.py 的深层导入检查。修复后的八卡 100 步训练已重新启动，尚未完成训练验收；构建过程及验证边界见 [验证记录](online/validation.md)。

Triton 3.6 在 MegatronAdaptor 将 CUDA API 映射到 NPU 后会误判 CUDA 后端激活。r3 增加 CUDA 构建身份检查，独立导入前后对照和 GDN/NPU 预检通过；同配置训练正在验证。串行图更新实验通过外部文件挂载应用，尚未写入公开成品镜像。

最新训练结果（2026-12-07 15:43）：r3 完成首批生成并越过双驱动异常，但 reference log-prob 与反向梯度范数出现 NaN，作业以 1 退出，0 个完整训练步。当前环境尚未通过训练精度验收；正在用保存批次做非有限值定位，不能因构建或小样本预检通过而认定可用于长跑。
