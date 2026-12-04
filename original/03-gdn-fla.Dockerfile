FROM slime-pr154:sglang-main-303484f3-a5-msb6142ca74-slimeargs
LABEL org.slime.mindspeed-ops.revision="d8a496617404245c02d2f91fb65fafffda9072dd"
COPY MindSpeed-Ops.tar.gz /opt/msb6142ca74/
RUN mkdir -p /opt/msb6142ca74/MindSpeed-Ops \
    && tar -xzf /opt/msb6142ca74/MindSpeed-Ops.tar.gz -C /opt/msb6142ca74/MindSpeed-Ops \
    && python3 -m pip install --no-index --no-deps --no-build-isolation -e /opt/msb6142ca74/MindSpeed-Ops
COPY qwen35_vl.py /opt/grpo/slime/slime_plugins/models/mindspeed_bridge/qwen35_vl.py
RUN python3 -m py_compile /opt/grpo/slime/slime_plugins/models/mindspeed_bridge/qwen35_vl.py \
    && cd /workspace/MindSpeed-Bridge && sha256sum --quiet -c /opt/msb6142ca74/package.sha256
