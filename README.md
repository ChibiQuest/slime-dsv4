# SGLang main + MindSpeed-Bridge 0.5.0 on Ascend A5

这份 Dockerfile 用于在已有的 A5 八卡 Qwen3.5-35B-A3B GRPO 镜像上升级 MindSpeed-Bridge。它继承基线中的 Slime、Megatron、CANN 和 SGLang，安装固定提交的 Bridge、MindSpeed 和 MindSpeed-Ops，并应用两个训练侧补丁。

## 版本

| 组件 | 构建值 |
|---|---|
| 平台 | Linux arm64，Ascend 950DT，Python 3.12.13，CANN 9.1.0 |
| 必需的父镜像 | `slime-pr154:sglang-main-303484f3-a5-grpo4x4`，ID 为 `sha256:29d23814fd057a5cc661801858757cdc69fc653785aeb6c922d99f3931430973` |
| SGLang main | `303484f3da5789f0a405bc8cfc158dff6d3791b8`，继承自父镜像 |
| MindSpeed-Bridge | `0.5.0`，提交 `6142ca74e45bf083630171672c72870e27d8bf22` |
| MindSpeed / MindSpeed-Ops | `83654268ad10020d332a40718eee1a49f9c5178c` / `d8a496617404245c02d2f91fb65fafffda9072dd` |
| 其他依赖 | `megatron-energon 7.3.2`，`multi-storage-client 0.50.0`；父镜像的 `torch 2.10.0+cpu`、`torch-npu 2.10.0.post6`、950 版 `sgl-kernel-npu 2026.11.0.post4` |

## 离线构建

在 Linux arm64 宿主机上，通过已有镜像交付渠道导入上表中的父镜像。构建脚本会核对其 ID 和架构。另需向环境维护者取得以下五个离线输入，保留目录结构。源码归档对应上表中的三个提交，文件指纹见 [inputs.sha256](checksums/inputs.sha256)。

```text
offline-bundle/
├── context/
│   ├── MindSpeed-Bridge.tar.gz
│   ├── MindSpeed.tar.gz
│   └── wheels/
│       ├── megatron_energon-7.3.2-py3-none-any.whl
│       └── multi_storage_client-0.50.0-cp312-cp312-manylinux_2_17_aarch64.manylinux2014_aarch64.whl
└── slime-grpo-fla/gdn-fla/MindSpeed-Ops.tar.gz
```

在本目录执行。脚本只从离线目录复制上述五个文件，核对 SHA-256 后使用 `docker build --network none` 构建。构建不需要 NPU。可通过 `IMAGE_TAG` 指定输出标签。

```bash
bash build.sh /path/to/offline-bundle
docker image inspect -f '{{.Id}} {{.Architecture}}' slime-local:sglang-main-a5-msb6142ca74
```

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

## 原始构建与补丁

实际八卡作业使用的镜像 ID 为 `sha256:b748ec30992f0db2f532ae576fc6ec6a3fd4f5d1bae1e033f46a053dc01d01cb`。三份原始 Dockerfile 按当时的构建顺序存放于 [original](original/) 中，保留原始文件内容。

仓库根目录的 [Dockerfile](Dockerfile) 将三层合并为一次构建。从同一父镜像应用 [Slime 参数补丁](patches/slime-bridge-args.patch)，让新版 Bridge 获取当前训练参数；再应用 [Qwen3.5 GDN 补丁](patches/qwen35-gdn-fla.patch)，把所选 FLA 内核绑定到 GDN 层。构建时会校验两个适配文件与训练镜像中的 SHA-256 完全相同，并逐文件校验上游 Bridge 源码。由于 Docker 层结构不同，合并构建会产生新的镜像 ID。

原八卡配置为 4 卡训练（TP2 / PP2 / EP2 / DP1）和 4 卡 rollout（单 TP4 引擎）。复用原训练入口时，在启动 Ray 前设置 `SGLANG_NPU_DISABLE_ACL_FORMAT_WEIGHT=1`，以便 Ascend 950 接收在线权重更新。模型权重和训练数据均沿用基线的部署方式。

2026-12-04 导出时，合并 Dockerfile 已在 Linux arm64、Docker 18.09.0 上完成离线重建。在 CPU 容器中加载了 Qwen 配置，确认 provider 为 `Qwen35VLMoEModelProvider`，FLA 解析到 `fla.ops.gated_delta_rule.chunk`。八卡训练记录来自原三层镜像；合并镜像本次验证到构建和 CPU 导入。
