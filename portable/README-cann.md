# 从 CANN 9.1.0 构建 A5 训练镜像

在空目录解压整个 TAR。目录内是仓库根 Dockerfile 的完整构建上下文，包含 `artifacts/revisions.json`、`artifacts/SHA256SUMS`、950 补丁、源码归档、算子和本配方用到的离线 wheel。目标机须运行 arm64 Linux Docker，并能访问 Quay、Ubuntu apt 源、PyPI 和 PyTorch CPU wheel 源。目标机的网络和代理由部署方配置。

```bash
sha256sum --quiet -c SHA256SUMS
base=quay.io/ascend/cann:9.1.0-950-ubuntu22.04-py3.12
docker pull "$base" &&
  test "$(docker image inspect -f '{{.Id}} {{.Architecture}}' "$base")" = \
    'sha256:33b55f161cda6019a758c9d7a9aaeea009ec1b1849a94b92ffa53b876fad508f arm64' &&
  docker build -t slime-local:sglang-main-a5-msb6142ca74 .
```

Dockerfile 第 10 行的两个源文件随此 TAR 提供。其余从网络安装的包受目标软件源可用性影响。需要从空镜像库完全断网复建时，请获取另一个含 PR154 基础镜像的 `sglang-main-a5-msb6142ca74-offline-build.tar`。
