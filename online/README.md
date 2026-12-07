# 从公开 CANN 基础镜像构建

在 Linux arm64 主机上克隆本仓库后，执行 `bash online/build.sh`。此入口使用 `Dockerfile.online`，所有本地构建输入均随仓库提供。源码和二进制依赖从固定的公开提交或发行包下载，模型权重和训练数据在运行时另行挂载。

```bash
git clone https://github.com/ChibiQuest/slime-dsv4.git
cd slime-dsv4
bash online/build.sh
```

基础镜像固定为 `quay.io/ascend/cann:9.2.0-950-ubuntu22.04-py3.12@sha256:5c7a84895b65f89030b0b13c80ca9e1436b7f4ba6da8312dc9c9f6c535fa4070`。此处摘要是 arm64 manifest，镜像 config ID 为 `sha256:4b9e1327dc15f95718f2f847a1a303ea5a866cf5dd69084705e1e0a18467bd35`。脚本同时校验 config ID 与架构。

源码固定为 SGLang `303484f3da5789f0a405bc8cfc158dff6d3791b8`、MindSpeed-Bridge `6142ca74e45bf083630171672c72870e27d8bf22`、MindSpeed `83654268ad10020d332a40718eee1a49f9c5178c`、MindSpeed-Ops `d8a496617404245c02d2f91fb65fafffda9072dd`。其余源码提交见 [sources.sh](sources.sh)。主要 Python 版本由 Dockerfile 和 [constraints.txt](constraints.txt) 固定。`versions/` 保存本轮 CANN 9.2.0 镜像的实装版本，联网解析的其他间接依赖可能随软件源变化。

构建网络需要访问 Quay、Ubuntu ports apt、GitHub、GitCode、GitHub Releases、PyPI、PyTorch CPU wheel 源、Rust 和 crates.io。Docker daemon 的拉取代理与构建容器的代理分别配置。脚本可传递当前 shell 的标准代理环境变量，凭据无需写入仓库。组织网络的 CA 公共证书可放入 `online/trust/*.crt`，这些文件被 Git 忽略，并会安装进构建镜像。

当前 reference 构建版本为 r4，十一份补丁清单见 [compat/README.md](compat/README.md)。构建入口校验补丁 SHA-256，应用补丁后校验十三个关键运行文件。GDN 通用输出替代和图更新串行化已写入镜像，不再需要挂载临时模型工厂或算子源码。构建不下载数据集，镜像不打包模型权重或训练数据；宿主驱动、固件和 Ascend Docker Runtime 按根目录说明安装。

运行时挂载模型目录到 `/models/Qwen3.5-35B-A3B`、训练数据目录到 `/data`。默认训练文件路径为 `/data/dapo-math-17k.jsonl`；可用 `-e HF_CHECKPOINT=/your/model/path -e PROMPT_DATA=/your/data.jsonl` 指定其他容器内路径。这些文件无需在构建前准备。

构建后的 CPU 导入检查：

```bash
docker run --rm --runtime runc --network none \
  -v /usr/local/Ascend/driver:/usr/local/Ascend/driver:ro \
  -v "$PWD/verify.py:/verify.py:ro" \
  slime-local:a5-cann920-reference python3 /verify.py
```

r4 将已通过真实捕获前后向、原失败批次非零梯度单步和无探针两轮在线流程的改动纳入公开配方，缓存构建及 CPU 导入检查已通过。两轮在线奖励/优势均为零；独立百步训练在 2026-12-07 18:31 完成 16 步，其中 15 步梯度非零，尚待百步验收。构建条件、CPU 导入及设备侧验证的范围分别记录于 [validation.md](validation.md)。镜像同时自带 `/opt/slime-a5-build/verify.py` 和 `check-gdn.py`；后者只应在设备空闲且可见时运行。

新配套为 PyTorch 2.13.0、torch-npu 2.13.0、Triton 3.6.0、Triton-Ascend 3.6.0+dev20261105160244、MemFabric 1.5.0.dev20261127。950 算子发行包为 2026.11.0.post18 的 CANN 9.2.0 / Torch 2.13 构建，保持与指定 SGLang 提交匹配。

CANN 基础镜像提供 CANN、Ubuntu 和 Python，未预装 PyTorch、torch-npu、Triton 或 SGLang；这些组件由 Dockerfile 安装。构建 MemFabric 时先加载 CANN 环境，并仅在该安装命令中设置 `TORCH_DEVICE_BACKEND_AUTOLOAD=0`，使 ABI 探测无需挂载宿主驱动；训练运行不继承此设置。

Triton CUDA 后端另加 `torch.version.cuda` 构建身份校验，防止训练适配层把 `torch.cuda.is_available()` 映射到 NPU 后误激活 CUDA 后端。该修复已纳入 reference 阶段补丁及运行文件哈希。
