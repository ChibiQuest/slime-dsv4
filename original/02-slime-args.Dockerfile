FROM slime-pr154:sglang-main-303484f3-a5-grpo4x4-msb6142ca74-runtime
COPY mindspeed_bridge.py /opt/grpo/slime/slime/backends/megatron_utils/mindspeed_bridge.py
RUN python3 -m py_compile /opt/grpo/slime/slime/backends/megatron_utils/mindspeed_bridge.py \
    && cd /workspace/MindSpeed-Bridge && sha256sum --quiet -c /opt/msb6142ca74/package.sha256
