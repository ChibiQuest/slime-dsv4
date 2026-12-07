# 昇腾 A5 上的 Qwen3.5 GRPO 环境

## 从公共 CANN 镜像联网重建

[`Dockerfile.online`](Dockerfile.online) 适用于可联网的 Linux arm64 Docker。它从 `quay.io/ascend/cann:9.1.0-950-ubuntu22.04-py3.12` 起步，构建时下载固定的 Git 提交、950 OPP、PyTorch/NPU、Triton、训练框架及其他依赖，在容器内重放 PR154 补丁。构建过程不读取 184 的目录、离线 TAR 或模型权重。

在仓库目录执行以下命令。默认构建含七份训练兼容补丁的 `reference` 阶段，构建脚本先校验所需输入，再拉取并核验 CANN 基础镜像：

Quay 的 Linux arm64 manifest 为 `sha256:0e5eaed7ebfae929b377c8f16acda3114bef58fd27ba6f7a3d2ef9c7089aa230`，其 config 与 184 实际用过的 `33b55f16…` 相同。联网 Dockerfile 默认固定该 manifest。

```bash
bash online/build.sh
```

七份最小训练补丁已随仓库提供，并获项目所有者授权公开。构建过程中会校验补丁后的九个关键运行文件。`upstream` 阶段可用 `bash online/build.sh upstream` 单独构建，与 `reference` 的差异包括权重同步、流水线通信、权重备份和两个 950 算子。部署训练环境请使用默认的 `reference`。

```bash
docker run --rm --runtime runc --network none \
  -v /usr/local/Ascend/driver:/usr/local/Ascend/driver:ro \
  -v "$PWD/verify.py:/verify.py:ro" slime-local:a5-online-reference python3 /verify.py
```

构建机需要访问 Quay、Ubuntu apt 源、GitCode、GitHub 及 Release 下载、PyPI、PyTorch CPU wheel 源、Rust 和 crates.io。ARM64 的 `straw-queue 0.1.3` 从源码编译。若组织网络使用 TLS 检查，可将获准随镜像分发的站点 CA 公共证书（`*.crt`）放入 `online/trust/`。Docker 可用 `--build-arg https_proxy --build-arg http_proxy` 传递当前 shell 的代理设置。训练时挂载模型到 `/models/Qwen3.5-35B-A3B`。`reference` 阶段还需访问 Hugging Face，它从固定的公开数据集提交下载 DAPO JSONL 并校验 SHA-256，与 184 的训练文件逐字节对应。`upstream` 阶段默认从 `/data/dapo-math-17k.jsonl` 读取挂载的数据。[公开 DAPO 数据集](https://huggingface.co/datasets/zhuzilin/dapo-math-17k/tree/2e65612930298bde4c5d58fd97b3f23a483aaff9)

源码与补丁顺序见 [Git 下载脚本](online/sources.sh)，四个 950 ZIP 及 Triton-Ascend wheel 的地址和 SHA-256 见 [发行包下载脚本](online/download.sh)。[联网构建说明及验证范围](online/README.md) 包含缓存基础镜像的用法和当前验证状态。

对照 184 时，公开 PR154 还原了基础 Slime 工作树。训练镜像实际加载的三份主线权重同步文件由 `slime-main-sync.patch` 还原。历史诊断目录中的测试缓存和单独的 reference 异常捕获工具不参与训练镜像构建。

## 在新 A5 上离线构建

公开仓库提供构建配方和版本清单。首次部署需从项目交付方取得 **`sglang-main-a5-msb6142ca74-offline-build.tar`** 和对应的 `.sha256` 文件。TAR 含 PR154 基础镜像（已安装 CANN、950 OPP、PyTorch/NPU）、构建 SGLang main 和新版 Bridge 的全部输入、可直接构建的 Dockerfile 以及验证脚本。将两个文件放到目标机同一目录，执行：

```bash
sha256sum -c sglang-main-a5-msb6142ca74-offline-build.tar.sha256
mkdir a5-build
tar -xf sglang-main-a5-msb6142ca74-offline-build.tar -C a5-build
cd a5-build
bash build.sh
```

目标机需要 Linux arm64 Docker。构建脚本核验包内文件、自动导入随包的基础镜像，然后执行 `docker build --pull=false --network none`。解压目录可放在任何位置。有本机驱动、固件、Ascend Docker Runtime 和模型权重后，再执行导入检查与八卡预检。[包内使用说明](portable/README.md)

持有原始交付材料的人可在仓库目录重新制作这个 TAR。下面的变量分别指向 main 基线交付目录和升级后的 Bridge 交付目录。命令只读取构建与启动所需的文件：

```bash
archive=sglang-main-a5-msb6142ca74-offline-build.tar
bash build.sh pack "$MAIN" "$BRIDGE" "$archive"
sha256sum "$archive" > "$archive.sha256"
```

## 从基础配方构建

要在新机器上直接运行仓库根 Dockerfile，可从交付方取得 **`sglang-main-a5-msb6142ca74-cann-context.tar`** 和对应的 `.sha256`。解压后的目录包含第 10 行所需的两个文件，以及三个阶段的其他本地构建输入。目标机须能获取 CANN 基础镜像并访问 apt / pip 源。

```bash
sha256sum -c sglang-main-a5-msb6142ca74-cann-context.tar.sha256
mkdir a5-cann
tar -xf sglang-main-a5-msb6142ca74-cann-context.tar -C a5-cann
cd a5-cann
sha256sum --quiet -c SHA256SUMS && docker build -t slime-local:sglang-main-a5-msb6142ca74 .
```

交付方按以下命令制作此包。`FOUNDATION` 指向 PR154 原始 `build-context/`。[完整上下文使用说明及基础镜像 ID 检查](portable/README-cann.md)

```bash
archive=sglang-main-a5-msb6142ca74-cann-context.tar
bash build.sh pack-cann "$FOUNDATION" "$MAIN" "$BRIDGE" "$archive"
sha256sum "$archive" > "$archive.sha256"
```

[Dockerfile](Dockerfile) 从 `quay.io/ascend/cann:9.1.0-950-ubuntu22.04-py3.12` 起步，依次构建 `pr154`、`grpo`、`bridge` 三个阶段。最终环境运行 SGLang main `303484f3`、MindSpeed-Bridge `6142ca74` 和八卡 Qwen3.5-35B-A3B 纯文本 GRPO。已有 PR154 离线交付包的机器可以直接恢复第一阶段，再在断网条件下构建后两阶段。

仓库根 Dockerfile 的第一个 `COPY` 读取 PR154 交付包里的 `artifacts/revisions.json` 和 `artifacts/SHA256SUMS`。直接在只含 Git 文件的目录执行 `docker build .` 会在这里失败。源码构建请使用下文的 `build.sh cann` 准备上下文；上面的便携包已完成这一步所需的基础镜像准备。

## 先准备宿主机

以下是实测机器的版本。驱动、固件、Docker 和 Ascend Docker Runtime 由宿主机提供。目标机应先按其 950DT 机型部署匹配的软件包，并确认 `npu-smi info` 能枚举设备、Docker 已注册 `ascend` runtime。[昇腾容器运行时安装说明](https://www.hiascend.com/doc_center/source/zh/mindx-dl/50rc2/dockerruntime/dockerruntimeug/dlruntime_ug_007.html)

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

## 三个镜像阶段及版本

| 阶段 | 安装内容 |
|---|---|
| `pr154` 基础 CANN | 容器 OS 为 Ubuntu 22.04.5 LTS；Python `3.12.13`。CANN Toolkit `9.1.0`，内部构建 `V100R001C11SPC001B243`。HCCL、runtime、BiSheng、ops_nn、ops_transformer 均为 `9.1.0`，ATB 为 `9.1.0.B150`。安装 950 专用 `custom-ops` 和 `ops-transformer` 发布包 `2026.9.0.post11`，OPP 目标目录为 `/usr/local/Ascend/cann-9.1.0/opp/vendors/{customize,custom_transformer}` |
| `pr154` 训练框架 | `torch 2.10.0+cpu` + `torch-npu 2.10.0.post6`（NPU 后端），`torchvision 0.25.0+cpu`，`triton 3.5.0`、`triton-ascend 3.2.2`，`flash-linear-attention 0.5.2`、`fla-core 0.5.2`，`transformer-engine-npu 2.17.1` |
| `grpo` 推理与训练适配 | SGLang main `303484f3da5789f0a405bc8cfc158dff6d3791b8`，editable 版本 `0.dev0+g303484f3da57`。950 推理核发布包 `2026.11.0.post18`，其中 `sgl-kernel-npu` wheel 版本为 `2026.11.0.post4`。安装后重放 950 GDN 补丁，适配 Slime 权重备份、主线权重同步和 4+4 卡拓扑 |
| 最终推理依赖 | `transformers 5.19.0`、`tokenizers 0.23.3`、`xgrammar 0.2.9`、`ray 2.60.1`、`sglang-router 0.3.2`、`torch-memory-saver 0.0.8`、`deep-ep 1.0.0+cann.9.1.0.b243` |
| Megatron / Slime | `megatron-core 0.19.2`、Megatron-Bridge `v0.5.0`（通过 `PYTHONPATH` 加载）、`mbridge 0.15.1`、`slime 0.4.0`。PR154 基座为 `4da343cba86cf07abb6e17ec17f5d7aa2633c1d4`，最终训练从 `/opt/grpo/slime` 加载带补丁的工作树 |
| `bridge` 最终升级 | MindSpeed-Bridge `0.5.0` / `6142ca74e45bf083630171672c72870e27d8bf22`；MindSpeed `0.18.0` / `83654268ad10020d332a40718eee1a49f9c5178c`；MindSpeed-Ops `0.1.0` / `d8a496617404245c02d2f91fb65fafffda9072dd`；`megatron-energon 7.3.2`、`multi-storage-client 0.50.0`。校验两处 Slime 适配文件和上游 Bridge 源码的 SHA-256 |

最终训练镜像的实装快照包括 [319 个 Python 包](versions/python-packages.txt)、[43 个 CANN 组件](versions/cann-components.tsv) 和 [252 个 Ubuntu 软件包](versions/ubuntu-packages.tsv)。持有 PR154 交付包时，可在其 `artifacts/revisions.json` 中核对基础阶段的源码提交。Python 清单用于核对最终状态；基础阶段有自己的版本约束，后续阶段还会替换 SGLang、Bridge 等包。

## 准备构建输入

这个仓库分发配方、校验清单和兼容补丁。完整环境还使用 PR154 已打补丁的源码归档、950 算子、ARM64 wheel 和 DAPO 训练数据。通过已有授权交付渠道取得相应目录后，把路径传给 [build.sh](build.sh)。样本已随基线包中的 `pr154.tgz` 提供，模型权重在运行时另行挂载。

| 参数 | 准备的内容 |
|---|---|
| `FOUNDATION` | PR154 的 `build-context/` 根目录，内含 `constraints.txt`、两个 950 补丁和 `artifacts/` 下的源码、wheel、算子 ZIP、第三个补丁及版本记录。联网路径使用这 [26 个文件](checksums/foundation.files) |
| `MAIN` | A5 SGLang main 基线交付目录。其 `context/` 含 `main.tgz`、`pr154.tgz`、`bridge.patch`、`kernel950.zip` 和 `packages/` 下的六个 wheel。[10 个输入](checksums/baseline.files)；离线路径在本机缺少 PR154 镜像时还读取 `base/pr154-a5-base.tar.gz` |
| `BRIDGE` | Bridge 升级离线包。两个源码归档在 `context/`，两个 wheel 在 `context/wheels/`，MindSpeed-Ops 在 `slime-grpo-fla/gdn-fla/MindSpeed-Ops.tar.gz`。[5 个输入和指纹](checksums/inputs.sha256) |

脚本将基础和 main 输入按清单逐一计算 SHA-256，再核对整份清单的摘要。

## 选择构建入口

**从 CANN 构建全部三阶段。** 适用于只有基础 CANN 镜像或可从 Quay 获取该镜像的 arm64 主机。此路径还要能访问 Ubuntu apt 源、PyPI 和 PyTorch CPU wheel 源。脚本会核对 CANN 镜像的本地 arm64 config ID 为 `sha256:33b55f161cda6019a758c9d7a9aaeea009ec1b1849a94b92ffa53b876fad508f`。这个 ID 与 registry 的多架构 manifest digest 用途不同。

```bash
export FOUNDATION=/path/to/pr154/build-context
export MAIN=/path/to/sglang-main-a5-deploy
export BRIDGE=/path/to/sglang-main-a5-msb6142ca74-bundle
bash build.sh cann "$FOUNDATION" "$MAIN" "$BRIDGE"
```

使用代理的构建主机可设置标准 `http_proxy`、`https_proxy`、`no_proxy`。旧 Docker 主机需要宿主网络时设置 `CANN_BUILD_NETWORK=host`。若 HTTPS 软件源需要组织 CA，可把 `CANN_BUILD_CA_FILE` 指向本机的 PEM 公共证书；脚本会在训练框架安装结束后从最终文件系统删除该额外证书。Docker 的历史层仍包含该公共证书，请仅提供适合随构建层分发的 CA 证书。联网模式中的 apt / pip 仍依赖目标软件源所提供的版本；复现存档环境优先用下列离线入口。

**从交付包离线重建。** 适用于未预装本项目训练镜像的主机。脚本在需要时校验并导入 `$MAIN/base/pr154-a5-base.tar.gz`（SHA-256 `8d5da1bc321cd16fd5772bf5c3662f937d278ffc297265292f30e2a0c5142a24`），核对 PR154 镜像 ID `sha256:e8b41c0b836610ad1b0e24b76ed7b0f4f6f423db805be446c1ef5051792e60ca`，使用 `--network none` 构建 `grpo` 和 `bridge` 阶段。此路径已包含完整 CANN、OPP 和 PyTorch/NPU。

```bash
bash build.sh offline "$MAIN" "$BRIDGE"
```

**只升级已有 GRPO 基线。** 保留单参数用法。脚本核验 `slime-pr154:sglang-main-303484f3-a5-grpo4x4` 的 ID 为 `sha256:29d23814fd057a5cc661801858757cdc69fc653785aeb6c922d99f3931430973`。三种方式默认输出 `slime-local:sglang-main-a5-msb6142ca74`，可用 `IMAGE_TAG` 指定其他标签。

```bash
bash build.sh "$BRIDGE"
```

## 从原升级镜像取回 Bridge 构建输入

已有原升级镜像的机器也可以从镜像中取回相同的五个输入。在一个空目录中执行以下命令，生成的 `offline-bundle` 可传给上面的构建脚本。

```bash
(
  set -euo pipefail
  image=slime-pr154:sglang-main-303484f3-a5-msb6142ca74-fla
  test "$(docker image inspect -f '{{.Id}}' "$image")" = sha256:b748ec30992f0db2f532ae576fc6ec6a3fd4f5d1bae1e033f46a053dc01d01cb
  cid=$(docker create --runtime runc --network none "$image" /bin/true)
  trap 'docker rm "$cid" >/dev/null' EXIT
  mkdir -p offline-bundle/context/wheels offline-bundle/slime-grpo-fla/gdn-fla
  for f in MindSpeed-Bridge.tar.gz MindSpeed.tar.gz; do
    docker cp "$cid:/opt/msb6142ca74/$f" "offline-bundle/context/$f"
  done
  docker cp "$cid:/opt/msb6142ca74/wheels/." offline-bundle/context/wheels/
  docker cp "$cid:/opt/msb6142ca74/MindSpeed-Ops.tar.gz" offline-bundle/slime-grpo-fla/gdn-fla/
)
```

## 验证与运行

在仓库目录执行以下 CPU 检查。它读取 CANN 安装记录、HCCL、ATB 和自定义 OPP，核对 Python 栈，并实际导入 Slime、Bridge 和 FLA。宿主驱动目录只读挂载以提供所需动态库。

```bash
image=${IMAGE_TAG:-slime-local:sglang-main-a5-msb6142ca74}
docker run --rm --runtime runc --network none \
  -v /usr/local/Ascend/driver:/usr/local/Ascend/driver:ro \
  -v "$PWD/verify.py:/verify.py:ro" "$image" python3 /verify.py
```

有空闲卡时，可通过 Ascend runtime 映射一张设备并给 `verify.py` 传入 `--npu`，校验张量前向和反向结果。完整八卡预检和训练可直接复用 `MAIN` 交付包中的入口，在同一个 shell 中执行：

```bash
export IMAGE_TAG="$image"
export MODEL_DIR=/path/to/Qwen3.5-35B-A3B
bash "$MAIN/deploy.sh" preflight
NUM_ROLLOUTS=1 bash "$MAIN/deploy.sh" train
```

训练使用 4 卡训练（TP2 / PP2 / EP2 / DP1）和 4 卡 rollout（单 TP4）。原启动器在 Ray 启动前设定 `SGLANG_NPU_DISABLE_ACL_FORMAT_WEIGHT=1`。训练镜像记录的 ID 为 `sha256:b748ec30992f0db2f532ae576fc6ec6a3fd4f5d1bae1e033f46a053dc01d01cb`；重建采用不同的层布局，会得到新的镜像 ID。[当时的三份 Bridge 增量 Dockerfile](original/) 保留在仓库中。

## 复建验证（2026-12-04）

在 8 × 950DT 主机上分别执行了 `cann` 和 `offline`。两种构建都成功，两份镜像都通过上述 CPU 检查。逐项比较两份镜像与原训练镜像中的 Python 发行包名称和版本、Ubuntu 软件包名称和版本，结果一致。

CANN 路径命中了已有的 apt / pip 安装层缓存。离线路径使用本机已校验 ID 的 PR154 基础镜像，并关闭构建网络。本次验证范围到镜像构建、软件版本和模块导入，未在重建镜像中重新执行八卡训练。

## 便携包验证（2026-12-07）

完整 CANN 上下文包被解压到空目录，包内 Dockerfile 与仓库原件逐字节一致。验证了三阶段的全部 24 个 `COPY` / `ADD` 源路径表达式都能找到输入；随后用 Docker 禁用缓存实际执行到第 10 行，并检查目标镜像层中的两个文件均非空。此次检查未重新联网下载全部 apt / pip 依赖。

离线包使用同一台 A5 的独立 Docker Engine 验证。开始时镜像、容器和构建缓存均为空，构建器没有外网。自空目录解压 TAR 后，仅执行包内 `bash build.sh` 即完成基础镜像导入和全部 22 步构建。新镜像通过 CANN、950 OPP、ATB、Python 包版本和 Slime、Bridge、FLA 导入检查。此次验证使用 CPU 和宿主驱动库，未运行八卡训练。
