# CANN 9.2.0 验证记录

验证主机：141.62.17.184，Linux arm64 / Ascend 950DT。日期：2026-12-07（北京时间）。

## 基础镜像与构建

- 基础镜像：`quay.io/ascend/cann:9.2.0-950-ubuntu22.04-py3.12`。
- 固定 arm64 manifest：`sha256:5c7a84895b65f89030b0b13c80ca9e1436b7f4ba6da8312dc9c9f6c535fa4070`。
- config / 镜像 ID：`sha256:4b9e1327dc15f95718f2f847a1a303ea5a866cf5dd69084705e1e0a18467bd35`。
- 基础镜像创建日期：2026-10-23。CANN 9.2.0 / B237，ATB 9.2.0.B120，Python 3.12.15。
- 该基础镜像未预装 Torch、torch-npu、Triton、SGLang；Dockerfile 显式安装这些组件。
- Docker daemon 直连 Quay 超时，本轮复用与官方 manifest 核验一致的缓存层，以本地别名指向同一 config ID。未完成空 Docker 缓存下的在线基础镜像拉取验证。
- 从 CANN 基础镜像构建，共 44 步。第 19 步修复后复用前序成功层续建，最终退出码 0；未在最终修订后重新执行全部无缓存步骤。
- 完整成品镜像：`slime-local:a5-cann920-reference`。
- 成品镜像 ID：`sha256:feee23807575dc32f9fe0ea58c97d97e6d0b027b0b5edd1094c45767ae29c546`。
- 成品创建时间：2026-12-07 12:25:35（北京时间）。

## 配套升级与修复

保留 SGLang `303484f3da5789f0a405bc8cfc158dff6d3791b8` 和 MindSpeed-Bridge `6142ca74e45bf083630171672c72870e27d8bf22`。升级 Torch / torch-npu 至 2.13.0、Triton 至 3.6.0、Triton-Ascend 至 3.6.0+dev20261105160244，使用 CANN 9.2.0 / Torch 2.13 对应的 950 wheel ZIP，DeepEP 为 1.0.0+cann.9.2.0.b237。CANN 9.1 专用 OPP 安装步骤已去除。

MemFabric 1.5.0.dev20261127 的安装器通过子进程导入 Torch 检测 ABI，设备后端自动加载会因构建容器缺少宿主 `libascend_hal.so` 而失败。修复是在该 RUN 中加载 CANN 环境，并仅对 `mfcli kernel install --soc-version A5` 设置 `TORCH_DEVICE_BACKEND_AUTOLOAD=0`。实际 ABI 检测为 CXX11 ABI=1，安装器后续编译通过；成品镜像未持久化此开关。[上游 Dockerfile 的同类构建设置](https://github.com/vllm-project/vllm-ascend/blob/main/Dockerfile)

八份兼容补丁均严格应用；十个关键运行文件 SHA-256 及公开 DAPO JSONL SHA-256 均通过。Torch-NPU Dynamo 随机种子修正来源见兼容补丁说明。

## 已完成验证

- `CHECK_ONLY=1 bash online/build.sh` 和所有 `online/*.sh` 语法检查通过。
- `verify.py`：26 个主要包版本、CANN / OPP / ATB、Slime / Bridge / FLA 导入通过，退出码 0。
- DeepEP、sgl_kernel_npu、Torch Memory Saver 及 Triton Ascend 编译后端导入通过，退出码 0。
- 更新 `versions/` 下 Python、Ubuntu 和 CANN 实装快照；Python 清单共 302 个包。

## 尚未完成的验证

184 的 8 张卡均被其他任务占用，本轮未停止其他任务，也未挂载 NPU 设备。CPU 检查只读挂载宿主驱动库，不能替代 NPU 实测。无设备容器执行 `train.py --help` 被 Slime 的 NPU 可用性检查拦截，退出码 1；训练入口尚未验证通过。

MindSpeed-Ops 导入会提示未生成 `mindspeed_ops_C`，并在无设备环境下回退 CPU。当前结果证明安装、补丁和导入检查通过，尚未证明所有 NPU 原生算子可用。宿主驱动仍为 25.1.rc3.1，未按官方 9.2 配套表升级到 HDK 26.2.0。后续需要在匹配驱动和空闲设备上执行 `verify.py --npu`、`online/check-gdn.py` 的 BF16 前后向 CPU 对照，再运行同配置八卡训练比较精度和吞吐。

原始服务器日志目录：`/var/tmp/slime-a5-cann92.lYZadxzX/`，最终构建日志 `build920-r3.log`，版本与导入日志 `verify920.log`、`native920.log`，训练 CLI 日志 `cli920.log`。日志未包含在公开仓库。
