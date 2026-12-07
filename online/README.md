# 从公开 CANN 基础镜像构建

在 Linux arm64 主机上克隆本仓库后，执行 `bash online/build.sh`。此入口使用 `Dockerfile.online`，所有本地构建输入均随仓库提供。源码和二进制依赖从固定的公开提交或发行包下载，无需连接 184 或取得离线归档。

```bash
git clone https://github.com/ChibiQuest/slime-dsv4.git
cd slime-dsv4
bash online/build.sh
```

基础镜像固定为 `quay.io/ascend/cann:9.1.0-950-ubuntu22.04-py3.12@sha256:0e5eaed7ebfae929b377c8f16acda3114bef58fd27ba6f7a3d2ef9c7089aa230`。此处摘要是 arm64 manifest，镜像 config ID 为 `sha256:33b55f161cda6019a758c9d7a9aaeea009ec1b1849a94b92ffa53b876fad508f`。脚本同时校验 config ID 与架构。

源码固定为 SGLang `303484f3da5789f0a405bc8cfc158dff6d3791b8`、MindSpeed-Bridge `6142ca74e45bf083630171672c72870e27d8bf22`、MindSpeed `83654268ad10020d332a40718eee1a49f9c5178c`、MindSpeed-Ops `d8a496617404245c02d2f91fb65fafffda9072dd`。其余源码提交见 [sources.sh](sources.sh)。主要 Python 版本由 Dockerfile 和 [constraints.txt](constraints.txt) 固定。`versions/` 保存历史训练镜像的实装版本，联网解析的其他间接依赖可能随软件源变化。

构建网络需要访问 Quay、Ubuntu ports apt、GitHub、GitCode、GitHub Releases、PyPI、PyTorch CPU wheel 源、Rust、crates.io 和 Hugging Face。Docker daemon 的拉取代理与构建容器的代理分别配置。脚本可传递当前 shell 的标准代理环境变量，凭据无需写入仓库。组织网络的 CA 公共证书可放入 `online/trust/*.crt`，这些文件被 Git 忽略，并会安装进构建镜像。

已有匹配的本地 CANN 镜像时，可跳过拉取，但仍核验 config ID：

```bash
PULL_BASE=0 CANN_BASE=quay.io/ascend/cann:9.1.0-950-ubuntu22.04-py3.12 bash online/build.sh
```

训练阶段的七份补丁清单见 [compat/README.md](compat/README.md)。构建入口校验补丁 SHA-256，应用补丁后校验九个关键运行文件。DAPO JSONL 从公开数据集固定提交下载，SHA-256 为 `cc9c39c2aa19177abe9464741e121cf4cac90fd25484ef3cdf86535101e3a5b6`。Qwen3.5 模型权重由部署方挂载，宿主驱动、固件和 Ascend Docker Runtime 按根目录说明安装。

构建后的 CPU 导入检查：

```bash
docker run --rm --runtime runc --network none \
  -v /usr/local/Ascend/driver:/usr/local/Ascend/driver:ro \
  -v "$PWD/verify.py:/verify.py:ro" \
  slime-local:a5-online-reference python3 /verify.py
```

2026-12-07 的验证已通过固定提交检出、公开发行包下载校验、七份补丁重放及九个运行文件与历史镜像逐字节对照。从 CANN 开始的基础训练环境、主线 SGLang 和新版 Bridge 使用无缓存联网构建完成；随后在其上验证最终的公开 DAPO 下载、运行文件校验和 Megatron 版本元数据修正。最终新镜像通过 `verify.py` 的全部关键版本、CANN/OPP/ATB 和 CPU 导入检查。[完整验证记录](validation.md)

Git 源码安装的 Megatron-Core 默认会在版本后附加本地补丁提交号。联网配方在首次生成安装元数据之前设置上游支持的 `NO_VCS_VERSION=1`，使版本固定为历史归档安装的 `0.19.2`，源码提交仍由下载脚本核验。

此次构建使用已核验 config ID 的本地 CANN 缓存，184 的 Docker daemon 按摘要拉取 Quay 时超时，尚未验证从空 Docker 镜像库拉取基础镜像。新的八卡训练尚未执行。
