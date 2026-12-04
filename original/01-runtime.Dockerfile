FROM slime-pr154:sglang-main-303484f3-a5-grpo4x4
LABEL org.opencontainers.image.base.name="slime-pr154:sglang-main-303484f3-a5-grpo4x4" \
      org.slime.mindspeed-bridge.revision="6142ca74e45bf083630171672c72870e27d8bf22" \
      org.slime.sglang.revision="303484f3da5789f0a405bc8cfc158dff6d3791b8"
COPY MindSpeed-Bridge.tar.gz package.sha256 /opt/msb6142ca74/
RUN python3 -c "import shutil; shutil.rmtree('/workspace/MindSpeed-Bridge')" \
    && mkdir /workspace/MindSpeed-Bridge \
    && tar -xzf /opt/msb6142ca74/MindSpeed-Bridge.tar.gz -C /workspace/MindSpeed-Bridge \
    && python3 -m pip install --no-index --no-deps --no-build-isolation -e /workspace/MindSpeed-Bridge \
    && cd /workspace/MindSpeed-Bridge && sha256sum --quiet -c /opt/msb6142ca74/package.sha256 \
    && python3 -c "import importlib.metadata as m; assert m.version('mindspeed-bridge')=='0.5.0'"
LABEL org.slime.mindspeed.revision="83654268ad10020d332a40718eee1a49f9c5178c"
COPY MindSpeed.tar.gz /opt/msb6142ca74/
COPY wheels/ /opt/msb6142ca74/wheels/
RUN mkdir -p /opt/msb6142ca74/MindSpeed && tar -xzf /opt/msb6142ca74/MindSpeed.tar.gz -C /opt/msb6142ca74/MindSpeed \
    && python3 -m pip install --no-index --no-deps --no-build-isolation -e /opt/msb6142ca74/MindSpeed /opt/msb6142ca74/wheels/*.whl
