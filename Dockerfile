FROM slime-pr154:sglang-main-303484f3-a5-grpo4x4

LABEL org.opencontainers.image.base.name="slime-pr154:sglang-main-303484f3-a5-grpo4x4" \
      org.slime.sglang.revision="303484f3da5789f0a405bc8cfc158dff6d3791b8" \
      org.slime.mindspeed-bridge.revision="6142ca74e45bf083630171672c72870e27d8bf22" \
      org.slime.mindspeed.revision="83654268ad10020d332a40718eee1a49f9c5178c" \
      org.slime.mindspeed-ops.revision="d8a496617404245c02d2f91fb65fafffda9072dd"

COPY inputs/ /opt/msb6142ca74/
COPY checksums/inputs.sha256 checksums/bridge-package.sha256 /opt/msb6142ca74/
RUN cd /opt/msb6142ca74 \
    && sha256sum --quiet -c inputs.sha256 \
    && mv bridge-package.sha256 package.sha256 \
    && python3 -c "import shutil; shutil.rmtree('/workspace/MindSpeed-Bridge')" \
    && mkdir /workspace/MindSpeed-Bridge \
    && tar -xzf MindSpeed-Bridge.tar.gz -C /workspace/MindSpeed-Bridge \
    && python3 -m pip install --no-index --no-deps --no-build-isolation -e /workspace/MindSpeed-Bridge \
    && mkdir MindSpeed MindSpeed-Ops \
    && tar -xzf MindSpeed.tar.gz -C MindSpeed \
    && python3 -m pip install --no-index --no-deps --no-build-isolation -e /opt/msb6142ca74/MindSpeed /opt/msb6142ca74/wheels/*.whl \
    && tar -xzf MindSpeed-Ops.tar.gz -C MindSpeed-Ops \
    && python3 -m pip install --no-index --no-deps --no-build-isolation -e /opt/msb6142ca74/MindSpeed-Ops

COPY patches/ /opt/msb6142ca74/patches/
RUN cd /opt/grpo/slime \
    && patch --batch --forward --fuzz=0 -p1 < /opt/msb6142ca74/patches/slime-bridge-args.patch \
    && patch --batch --forward --fuzz=0 -p1 < /opt/msb6142ca74/patches/qwen35-gdn-fla.patch \
    && echo 'a8ded687e62746d57f7e28665e4c2ddfbb15fe1c62d7b529bbef580d4594a9e3  slime/backends/megatron_utils/mindspeed_bridge.py' | sha256sum -c - \
    && echo 'd37d7b24f14086c6cc0f9e2cad83235acf4da42a4d321ede80dd972006f0800a  slime_plugins/models/mindspeed_bridge/qwen35_vl.py' | sha256sum -c - \
    && python3 -m py_compile slime/backends/megatron_utils/mindspeed_bridge.py slime_plugins/models/mindspeed_bridge/qwen35_vl.py \
    && cd /workspace/MindSpeed-Bridge && sha256sum --quiet -c /opt/msb6142ca74/package.sha256 \
    && python3 -c "import importlib.metadata as m; assert m.version('mindspeed-bridge') == '0.5.0'; assert m.version('megatron-energon') == '7.3.2'; assert m.version('multi-storage-client') == '0.50.0'"
