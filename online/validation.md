# CANN 9.2.0 验证记录

验证主机：141.62.17.184，Linux arm64 / Ascend 950DT。日期：2026-12-07（北京时间）。

## 最新：r4 公开配方构建通过，百步仍待验收

2026-12-07 18:36 核验：按使用者要求移除数据集下载后，r4 的 44 步缓存构建成功，`build.exit=0`、`verify.exit=0`。成品为 `slime-local:a5-cann920-public-r4`，另有本机别名 `slime-local:a5-cann920-reference-r4`；镜像 ID 为 `sha256:87cf31f27824c2b2b056afbca82cd3851e011dac9fc832952effd5907fe70dff`，创建时间为北京时间 18:35:17。这是公开 Dockerfile 配方的本机构建结果，未上传成品镜像到 registry。

- `reference` 阶段累计十一份兼容补丁，以 `--fuzz=0` 严格应用；十三个关键运行文件 SHA-256 在构建时及成品 CPU 容器内全部通过。`CHECK_ONLY=1 bash online/build.sh` 及所有 `online/*.sh` 语法检查通过。
- 新增 `950-gdn-output-generic.patch`：仅将 GDN 前向输出改为 FLA 通用 kernel，固定 BK/BV=32、num_warps=4，并按 Ascend grid 上限拆分 launch；保留其他前后向阶段。计算体与已验证临时输出函数经 AST 核对一致。
- 新增 `sglang-npu-graph-update-serial.patch`：等待 `graph.update` 完成后再 `graph.replay`；成品源码与两轮及长跑使用的挂载源码逐字节一致。无需挂载临时模型工厂、输出模块或图源码。
- CPU 容器使用 `--runtime runc --network none`，只读挂载宿主驱动目录，没有映射 NPU 设备或执行 `--npu`。26 项主要包版本、深层训练依赖、原生扩展导入、CUDA 后端防误判以及新增两项源码路径检查通过。无设备环境仍有设备枚举、Triton 回退和 `mindspeed_ops_C` 未生成等告警；本次不据此声称所有设备算子通过。
- 构建复用已核验基础镜像和依赖缓存，保留构建主机原有站点 CA；CA 不提交到仓库。为匹配旧缓存，两个由 `bash` 调用的下载脚本权限设为 0644，内容与 Git 文件一致；公开仓库仍保留原执行权限。没有完成空缓存、无站点 CA 环境的全量联网重建。
- 最终 Dockerfile 不下载数据集，也不包含模型权重；构建无需访问 Hugging Face 数据集或本地数据镜像。成品 CPU 容器核验 `/opt/grpo/dapo-math-17k.jsonl` 与默认 `/data/dapo-math-17k.jsonl` 均不存在，`PROMPT_DATA=/data/dapo-math-17k.jsonl`。运行时由使用者挂载数据和模型，或通过环境变量覆盖路径。

最终构建证据目录：`/var/tmp/slime-public-r4-3cf36dd4/`，含 `build.log`、`build.exit`、`verify.log`、`verify.exit`、`image-id`；原始日志与站点 CA 不公开。早期包含数据集的打包尝试保留为历史证据，不是此次提交的最终配方。

设备侧已有独立证据：同一真实捕获的两次独立进程 GDN 前后向 CPU 对照通过，前向相对 L2 约 0.294%–0.302%，五项梯度最大约 0.537%；原失败 64 条保存批次单步重放成功，梯度范数 `0.1380375326`。无有限值探针的两轮在线生成、训练及每版 1,026 张量发布通过，观测引擎内部权重版本 1/2/3；两轮奖励、优势与梯度均为零，不能作为学习收益证据。原 Ascend 输出 kernel 的具体编译/执行根因尚未确定。

独立百步作业 `grpo184-cann920-generic-long100-20261207-171201` 仍使用 r3 加等效外部挂载，本次构建没有重启或替换它。18:31 的实测为 **16/100 个完整步**，监控核心指标全部有限，15 步梯度非零，日志和 API 已观测到内部权重版本 17。最近一步 raw reward 为 `0.6875`、grad_norm 为 `0.2164626718`。这只是过程快照；百步验收、与 CANN 9.1 的精度和性能正式对照，以及 r4 成品自身的设备回归仍待完成。

以下章节保留各早期构建和失败轮次的历史记录，不能替代上述最新状态。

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

## r3：Triton 后端误判修复与新训练轮次

2026-12-07 15:25 核验，串行图诊断 `grpo184-cann920-graphserial-20261207-145833` 已于 15:09 退出，退出码 1。完成首批 rollout 后，reference 路径报 Triton 同时激活 NPUDriver 和 CudaDriver，尚无完整训练步。该轮首批平均长度 3821.734375，rollout 吞吐 625.596013 tokens/GPU/s，只是一个批次结果。

单卡相同导入顺序对照确认：导入 MegatronAdaptor 前，`torch.cuda.is_available()` 为 false，激活后端只有 Ascend；导入后该函数来自 `torch_npu.npu`，返回 true，Torch 自身 `torch.version.cuda` 仍为 None，导致 Triton NVIDIA 驱动被误激活。r3 在 NVIDIA `is_active()` 中增加 Torch CUDA 构建身份条件，保留训练需要的 NPU API 映射。修复后导入前后均只有 Ascend，实际选中 `triton.backends.ascend.driver`，对照退出码 0。

- 最小补丁：`online/compat/triton-cuda-build-guard.patch`。reference 阶段累计九份兼容补丁和十一个运行文件哈希。
- 训练增量镜像：`slime-local:a5-cann920-reference-r3`，ID `sha256:9b3167cb55ad32bc76c4e9c96d1bf8c63b36110906c5bb74e11571de0805b7f0`，基于 r2；未覆盖旧镜像。
- 同一修复的公开配方缓存构建：`slime-local:a5-cann920-public-r3`，ID `sha256:1ce5dc45a8865bee23ac92a87615ccc942d6b5889e1ce5a69997086ff93ceefb`。44 步完成，十一个运行文件及 DAPO 校验通过，退出码 0。
- 构建日志：`/var/tmp/slime-a5-cann92.lYZadxzX/build920-public-r3.log`。扩展校验日志：同目录 `verify-public-r3.log`。
- r3 深层导入、单卡 NPU、驱动选择及 GDN BF16 前后向预检通过，退出码 0；随后启动新八卡 100 步作业 `grpo184-cann920-tritonfix-20261207-152942`。
- r3 预检输出相对 L2 为 0.0030427489，最终状态相对 L2 为 0.0023366348，最大梯度相对 L2 为 0.0041957190；仍只是一组小样本。

新作业目录位于 `/srv/sglang-main-a5-cann920-20261207/runs/`。沿用上一轮 inside.sh、模型、数据、种子和训练参数，并保留其串行图更新文件挂载，因此相对上一轮只增加驱动防误判修复。串行图补丁仍是外部诊断挂载，未写入上述 r3 镜像或公开配方。`preflight.log`、`driver.log`、`live-metrics.json` 和 `monitor-status.json` 记录进度。训练首步、后续同步和 100 步仍待验收。

## r3 首步数值失败与训练侧重放

`grpo184-cann920-tritonfix-20261207-152942` 于北京时间 15:43:43 确认失败，退出码 1，0 个完整训练步，异常步为 `[0]`。初始 1,026 个张量同步及首批 64 条生成完成，reference 计算耗时 32.7 秒后报告 `rollout/ref_log_probs: nan`，反向阶段报告 rank 3 本地梯度 bucket #0 的 norm 为 NaN，并在数据并行通信前终止。没有完成优化器更新和下一版权重发布。双驱动异常已经越过，但这轮不能通过数值验收。

该轮平均回复长度 3723.265625，rollout 吞吐 634.1104096963194 tokens/GPU/s，raw reward 为 0.046875。它们只属于失败轮次的首批生成，不能作为完整训练或底座精度等价结论。

新的训练侧诊断为 `grpo184-cann920-finiteprobe-20261207-154555`，使用同一 r3 镜像，复制失败轮次的 `details/rollout_data/0.pt`，SHA-256 为 `d0a9eedeb302c6a9605ca889f1b76ef18a273a915f6f578e3ad31de7db01df78`。通过 debug-train-only 加载该批次，限定一轮；模型、训练并行度和原超参数沿用原脚本。该诊断不启动新的在线生成，不能与正式 100 步结果混合统计。

探针对 GDN 内核输出及叶子模块输出做有限值检查，首次发现非有限值时保存 `/out/first-nonfinite-rankN.pt` 的输入、输出和上下文并抛错终止。代码与启动脚本通过文件挂载应用，未写入公开配方或成品镜像。检查会改变同步时序；如果加探针后异常消失，也不能视为修复，需继续做对照。探针源与输入摘要保留在 `/srv/sglang-main-a5-cann920-20261207/finite-diagnostic/`。
