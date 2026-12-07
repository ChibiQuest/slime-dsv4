# A5 离线镜像构建包

把整个 TAR 传到目标 A5，解压到空目录，再执行以下命令。构建需要 Linux arm64 Docker、Bash、GNU coreutils，以及可读写 Docker 的账号。基础镜像约 8 GiB（压缩后），还要为解包和 Docker 镜像层留足空间。

```bash
bash build.sh
```

脚本先校验包内文件，再按需从 `base/` 加载含 CANN 9.1.0、950 OPP 和 PyTorch/NPU 的 PR154 镜像。随后执行包内的 Dockerfile，离线构建 SGLang main 和 MindSpeed-Bridge。默认标签为 `slime-local:sglang-main-a5-msb6142ca74`。如需手动调用 Docker，可分开执行：

```bash
bash build.sh --load-base-only
docker build --pull=false --network none -t slime-local:sglang-main-a5-msb6142ca74 .
```

使用本机 Docker Engine 的构建器，以便读取刚导入的基础镜像。构建上下文包含 `baseline/`、`inputs/`、`checksums/` 和 `patches/`；归档中的 `base/` 由 `.dockerignore` 排除，避免重复发送给构建器。`versions/` 列出原训练镜像的实装版本。

在装好 950DT 驱动的目标机上执行导入检查：

```bash
export IMAGE_TAG=${IMAGE_TAG:-slime-local:sglang-main-a5-msb6142ca74}
docker run --rm --runtime runc --network none \
  -v /usr/local/Ascend/driver:/usr/local/Ascend/driver:ro \
  -v "$PWD/verify.py:/verify.py:ro" "$IMAGE_TAG" python3 /verify.py
```

训练还需要匹配的宿主驱动、固件、Ascend Docker Runtime、8 张空闲 950DT 和另行挂载的 Qwen3.5-35B-A3B 权重。原环境的驱动为 `25.1.rc3.1`，固件为 `9.2.0.102.200`，Ascend Docker Runtime 为 `v26.2.0`。在同一 shell 中指定本机模型目录后可执行八卡预检：

```bash
export MODEL_DIR=/path/to/Qwen3.5-35B-A3B
bash runtime/deploy.sh preflight
```
