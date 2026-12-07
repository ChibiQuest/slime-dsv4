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
- 完整首版成品镜像：`slime-local:a5-cann920-reference`。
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
- 更新 `versions/` 下 Python、Ubuntu 和 CANN 实装快照；首版 Python 清单共 302 个包；当前清单已更新为补齐训练依赖后的 315 个包。

## NPU 预检与训练依赖修复

2026-12-07 14:23 起释放设备验证。首版镜像的 `verify.py --npu`、GDN BF16 小样本 CPU 对照均通过；8 张卡基础前后向全部通过。推理服务于 14:32 就绪，但首次训练初始化在 Energon → Multi-Storage-Client 的数据模块导入处出现 `ModuleNotFoundError: xattr`，尚未进入数值训练。

缺口来自以 `--no-deps` 安装 Energon / Multi-Storage-Client 后遗漏其运行依赖。Dockerfile 已按旧版实际完成 100 步的镜像补齐并固定 xattr、jmespath、prettytable、braceexpand、filetype、mfusepy、rapidyaml、s3fs、webdataset 等依赖，恢复 python-dateutil、tzdata、wcmatch 的对应版本。verify.py 增加 Energon 与 Megatron-Bridge preloaded_provider 的深层导入检查。

- 修复镜像：`slime-local:a5-cann920-reference-r2`。
- 镜像 ID：`sha256:9095c287dc698b7f11d93ff07960cae3ef5850a132878c7a1e5948b7b6c36b33`。
- 创建时间：2026-12-07 14:38:45（北京时间）。缓存续建 44 步成功，退出码 0。
- 扩展导入、NPU 基础前后向和 GDN 小样本前后向 CPU 对照再次通过，预检退出码 0。
- GDN 输出最大绝对误差 0.00030901，相对 L2 误差 0.00305349；最终状态最大绝对误差 0.00201058，相对 L2 误差 0.00228979；五项梯度最大相对 L2 误差 0.00419777。所有对照项均有限。这是一组 `[1,128,2,128]` BF16 小样本结果，不能替代长序列或训练验证。
- 新一轮作业：`grpo184-cann920-msb6142ca74-20261207-143937`，100 步，4 卡训练 + 4 卡 rollout，沿用此前 6142 训练脚本、模型、DAPO、种子和超参数。
- 对照为 CANN 9.1 / 相同 Bridge 提交的 `grpo184-msb6142ca74-fla-20261204-180228`，该轮实际完成 100 步，所有比较指标有限。

作业目录：`/srv/sglang-main-a5-cann920-20261207/runs/grpo184-cann920-msb6142ca74-20261207-143937/`。`preflight.log` 保存预检与 GDN 误差，`driver.log` 保存训练输出，`monitor-status.json` / `live-metrics.json` 每 30 秒更新。作业退出后汇总 `a5-metrics.json` 和与旧版的 `comparison.json`。首次失败作业保存在同级 `grpo184-cann920-msb6142ca74-20261207-142331`，未覆盖。

## 验证边界

100 步训练仍在执行，尚未完成首步和完整训练验收，暂无本轮 reward、梯度与吞吐结论。需要继续检查 reference、反向、优化器更新和后续在线权重回传。

MindSpeed-Ops 导入会提示未生成 mindspeed_ops_C，无设备 CPU 检查不能证明所有 NPU 原生算子可用。宿主驱动仍为 25.1.rc3.1，未升级 HDK；已有 NPU/GDN 结果只证明此次预检通过。`pip check` 仍报告上游 Bridge/MindSpeed 对 Transformers、Triton、NumPy 等历史依赖的版本约束差异，不将本环境表述为全部元数据约束兼容。文本 GRPO 的实际兼容性需以后续训练为准。

原始服务器日志目录：`/var/tmp/slime-a5-cann92.lYZadxzX/`，最终构建日志 `build920-r3.log`，版本与导入日志 `verify920.log`、`native920.log`，训练 CLI 日志 `cli920.log`。日志未包含在公开仓库。
