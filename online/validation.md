# 当前构建验证

验证时间：2026-12-07 19:09（北京时间）。构建主机：Linux arm64 / Ascend 950DT。

- 当前公开文件共 17 个，补丁仅为 `cann920-bridge.patch` 和 `cann920-runtime.patch`。原有零散补丁的必要修改已按构建阶段合并，运行逻辑保持一致。
- 42 步缓存构建成功，成品为 `slime-local:a5-cann920-public-current`，镜像 ID 为 `sha256:a19f046265c4380dd9de57766d95a00e0c7c8d3b464ab97754d5517d622c7b70`，创建时间为北京时间 19:06:57。未将成品镜像上传到 registry。
- 两份补丁输入 SHA-256、两项 Slime 源码 SHA-256 及十三项关键运行文件 SHA-256 全部通过；补丁以 `--fuzz=0` 严格应用。十三项运行文件哈希与已验证的 GDN/图更新版本完全相同。
- 构建输入检查及全部 `online/*.sh` 语法检查通过。依赖下载脚本、固定版本、CPU 检查脚本和 GDN 检查脚本与打包前一致。
- 无设备 CPU 导入检查通过，容器退出码为 0、OOM=false。26 项主要包版本、深层训练依赖与原生导入、Triton 后端判断、GDN 输出和图串行路径均通过。首次检查遇到 Docker 等待连接 `unexpected EOF`；保留首次失败记录后，在有独立名称的容器中重试，并通过容器状态确认成功退出。
- 成品内再次校验十三项运行文件通过，`PROMPT_DATA=/data/dapo-math-17k.jsonl`，内置与默认挂载路径下均无 DAPO 数据集。
- 构建复用已核验基础镜像和依赖缓存，使用构建主机原有站点 CA；CA 不入库。两个通过 `bash` 调用的下载脚本在本机上下文中使用 0644 权限以匹配缓存，公开 Git 文件保留执行权限。尚未进行新主机空缓存的全量联网重建。
- 检查容器使用 `--runtime runc --network none`，仅只读挂载宿主驱动目录，不映射 NPU 设备。无设备环境仍有设备枚举、Triton 回退和 MindSpeed-Ops 原生扩展未生成等告警；没有对本次合并成品执行设备回归。

构建与检查证据目录为 `/var/tmp/slime-public-current-70025e64/`，包含 `build.log`、`image-id`、`verify.log`、`verify.exit`、`runtime-verify.log`、`runtime-verify.exit` 和 `final-verification.exit`。原始日志与 CA 不公开。

采用等效输出与图更新实现的独立百步训练继续运行，本次构建没有重启或替换训练实例。19:07 核验完成 22/100 步、20 步非零梯度、无异常监控指标；百步训练验收及正式精度/性能对照仍待完成。
