FROM quay.io/ascend/cann:9.1.0-950-ubuntu22.04-py3.12 AS pr154

SHELL ["/bin/bash", "-o", "pipefail", "-c"]
WORKDIR /workspace
LABEL org.opencontainers.image.revision="4da343cba86cf07abb6e17ec17f5d7aa2633c1d4" \
      slime.ascend.device="950" \
      slime.ascend.base-config="sha256:33b55f161cda6019a758c9d7a9aaeea009ec1b1849a94b92ffa53b876fad508f"

# These archives contain the exact recorded upstream trees plus the PR's patches.
COPY artifacts/revisions.json artifacts/SHA256SUMS /opt/slime-a5-build/
COPY constraints.txt /opt/slime-a5-build/constraints.txt
ENV PIP_CONSTRAINT=/opt/slime-a5-build/constraints.txt
RUN test "$(uname -m)" = aarch64 && \
    python3 -c 'import sys; assert sys.version_info[:2] == (3, 12)' && \
    apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      build-essential cmake ninja-build libnuma-dev libgl1 libglib2.0-0 \
      git curl unzip pkg-config libssl-dev ca-certificates && \
    rm -rf /var/lib/apt/lists/* && \
    python3 -m pip install --upgrade pip setuptools==80.10.2 wheel==0.45.1 packaging

# Optional site CA for HTTPS builds (configured by build.sh).
RUN python3 -m pip install torch==2.10.0 torchvision==0.25.0 --index-url https://download.pytorch.org/whl/cpu && \
    python3 -m pip install torch-npu==2.10.0.post6 pybind11==3.0.3

ADD artifacts/*.tar.gz /workspace/
RUN python3 /workspace/slime-ascend/scripts/check_patch_manifest.py && \
    cp /workspace/sglang/python/pyproject.toml /workspace/sglang/python/pyproject.toml.gpu && \
    cp /workspace/sglang/python/pyproject_npu.toml /workspace/sglang/python/pyproject.toml && \
    SETUPTOOLS_SCM_PRETEND_VERSION_FOR_SGLANG=0.5.21 python3 -m pip install -e '/workspace/sglang/python[all_npu]'

# A5 uses different custom operators, DeepEP binaries and zbal from A3.
COPY artifacts/*950-aarch64.zip /tmp/950-wheels/
RUN cd /tmp/950-wheels && \
    tr -d '\r' < /opt/slime-a5-build/SHA256SUMS | grep '950-aarch64\.zip$' | sha256sum -c - && \
    for package in *.zip; do unzip -o "$package"; done && \
    source /usr/local/Ascend/cann-9.1.0/set_env.sh && \
    chmod +x *.run && \
    ./CANN-custom_ops-none-linux.aarch64.run --install-path=/usr/local/Ascend/cann-9.1.0/opp && \
    ./cann-ops-transformer-custom_linux-aarch64.run --install-path=/usr/local/Ascend/cann-9.1.0/opp && \
    python3 -m pip install custom_ops-*.whl sgl_kernel_npu-*.whl attentions-*.whl deep_ep-*.whl torch_memory_saver-*.whl && \
    cd "$(python3 -m pip show deep-ep | awk '/^Location:/ {print $2}')" && \
    ln -sf deep_ep/deep_ep_cpp*.so . && \
    python3 -m pip install memfabric-hybrid==1.2.1 memcache-hybrid==1.2.1 memfabric-zbal==1.2.21004.post1 sglang-router==0.3.2 && \
    rm -rf /tmp/950-wheels

COPY artifacts/triton_ascend-3.2.2-*.whl artifacts/triton-3.5.0-*.whl \
     artifacts/numpy-1.26.4-*.whl artifacts/scipy-1.13.1-*.whl /tmp/triton-wheel/
RUN cd /tmp/triton-wheel && \
    printf '%s\n' \
      '259ef27091a11648b4813d5d590bb3118ba395418254b78a93f522bdf0468346  triton_ascend-3.2.2-cp312-cp312-manylinux_2_27_aarch64.manylinux_2_28_aarch64.whl' \
      '7da21fccceafc163e3a5e857abe34351ef76345af06cabf9637a914742671f0b  triton-3.5.0-cp312-cp312-manylinux_2_27_aarch64.manylinux_2_28_aarch64.whl' \
      '9fad7dcb1aac3c7f0584a5a8133e3a43eeb2fe127f47e3632d43d677c66c102b  numpy-1.26.4-cp312-cp312-manylinux_2_17_aarch64.manylinux2014_aarch64.whl' \
      '949ae67db5fa78a86e8fa644b9a6b07252f449dcf74247108c50e1d20d2b4627  scipy-1.13.1-cp312-cp312-manylinux_2_17_aarch64.manylinux2014_aarch64.whl' | sha256sum -c - && \
    python3 -m pip install ./*.whl && \
    rm -rf /tmp/triton-wheel

RUN source /usr/local/Ascend/ascend-toolkit/set_env.sh && \
    cd /workspace/sgl-kernel-npu/contrib/torch_memory_saver/python && \
    python3 setup.py bdist_wheel && \
    python3 -m pip install --force-reinstall --no-deps dist/torch_memory_saver*.whl

# Keep the handout's training stack. Megatron-Bridge v0.5.0 is selected via PYTHONPATH.
RUN python3 -m pip install -e /workspace/Megatron-LM -e /workspace/mbridge -e /workspace/MegatronAdaptor && \
    python3 -m pip install --no-build-isolation -e /workspace/TransformerEngineNPU

RUN python3 -m pip install 'nvidia-modelopt[torch]==0.46.1' --no-build-isolation && \
    python3 -m pip install peft hydra-core nvidia-resiliency-ext megatron-energon && \
    python3 -m pip install --no-deps flash-linear-attention==0.5.2 fla-core==0.5.2 && \
    python3 -m pip install --no-deps --no-build-isolation -e /workspace/MindSpeed-Bridge

# Built from the pinned PyPI source on ARM64 with Rust 1.89.0.
COPY artifacts/straw_queue-0.1.3-*.whl artifacts/ray-2.60.1-*.whl /tmp/runtime-wheels/
RUN cd /tmp/runtime-wheels && \
    printf '%s\n' \
      '1971a4f8b95e98e8b0be076452be24006b30cb134938ae81215e667d71a314ea  straw_queue-0.1.3-cp312-cp312-linux_aarch64.whl' \
      '55b367a69cbb9036ba91ad8e38f42a4bd27cc860637e18554d79b783f743098a  ray-2.60.1-cp312-cp312-manylinux2014_aarch64.whl' | sha256sum -c - && \
    python3 -m pip install --no-deps ./*.whl && \
    rm -rf /tmp/runtime-wheels

RUN sed -i '/^sunabako>=0.1.2$/d' /workspace/slime-ascend/slime/requirements.txt && \
    sed -i 's/manylinux1_x86_64/linux_aarch64/' /workspace/slime-ascend/slime/setup.py && \
    python3 -m pip install -e /workspace/slime-ascend/slime && \
    python3 -m pip freeze > /opt/slime-a5-build/installed.txt

# The text recipe uses JSONL batches and Megatron's built-in checkpoint path.
COPY artifacts/pyarrow-25.0.1-cp312-cp312-manylinux_2_28_aarch64.whl /tmp/
RUN python3 -m pip uninstall -y nvidia-resiliency-ext megatron-energon multi-storage-client && \
    python3 -m pip install psutil==6.0.0 PyYAML==6.0.1 && \
    echo '4340f0ba6c1d2e13f21658de1d7c662ca2545018568d0030a1e9afca159d87e3  /tmp/pyarrow-25.0.1-cp312-cp312-manylinux_2_28_aarch64.whl' | sha256sum -c - && \
    python3 -m pip install --no-deps /tmp/pyarrow-25.0.1-cp312-cp312-manylinux_2_28_aarch64.whl && \
    rm /tmp/pyarrow-25.0.1-cp312-cp312-manylinux_2_28_aarch64.whl && \
    python3 -m pip freeze > /opt/slime-a5-build/installed.txt && \
    { python3 -m pip check > /opt/slime-a5-build/pip-check.txt || test "$?" -eq 1; } && \
    cat /opt/slime-a5-build/pip-check.txt

ENV PYTHONPATH=/workspace/Megatron-Bridge/src:/workspace/Megatron-LM:/workspace/slime-ascend/slime:${PYTHONPATH}
ENV SGLANG_NPU_FORWARD_NATIVE_GEMMA_RMS_NORM=1
COPY artifacts/950-gdn-split-ub.patch /opt/slime-a5-build/
RUN patch --batch --fuzz=0 -p1 -d "$(python3 -c 'import sysconfig; print(sysconfig.get_path("purelib"))')" \
      -i /opt/slime-a5-build/950-gdn-split-ub.patch
RUN printf '%s\n' \
      'source /usr/local/Ascend/ascend-toolkit/set_env.sh' \
      'source /usr/local/Ascend/nnal/atb/set_env.sh' \
      'source /usr/local/Ascend/cann-9.1.0/opp/vendors/customize/bin/set_env.bash' \
      'source /usr/local/Ascend/cann-9.1.0/opp/vendors/custom_transformer/bin/set_env.bash' >> /root/.bashrc
WORKDIR /workspace/slime-ascend
CMD ["/bin/bash"]

COPY 950-pageable-weight-backup.patch /opt/slime-a5-build/
RUN patch --batch --fuzz=0 -p1 -d /workspace/slime-ascend/slime \
    -i /opt/slime-a5-build/950-pageable-weight-backup.patch

COPY 950-fla-conv-dx-ub.patch /opt/slime-a5-build/
RUN patch --batch --fuzz=0 -p1 -d "$(python3 -c 'import sysconfig; print(sysconfig.get_path("purelib"))')" \
    -i /opt/slime-a5-build/950-fla-conv-dx-ub.patch

FROM pr154 AS grpo
LABEL org.opencontainers.image.revision=303484f3da5789f0a405bc8cfc158dff6d3791b8 ascend.device=950 ascend.kernel.release=2026.11.0.post18
ADD baseline/main.tgz /opt/sglang-main/
COPY baseline/packages/ /opt/main-installer/packages/
COPY baseline/kernel950.zip /opt/main-installer/
WORKDIR /opt/sglang-main
RUN sed -i "s/^transformers==5.12.1$/transformers==5.19.0/" /opt/slime-a5-build/constraints.txt
RUN set -eu; cp python/pyproject_npu.toml python/pyproject.toml; \
    python3 -m zipfile -e /opt/main-installer/kernel950.zip /opt/main-installer/kernel; \
    python3 -m pip install --no-index --no-deps /opt/main-installer/packages/*.whl; \
    python3 -m pip install --no-index --no-deps --force-reinstall /opt/main-installer/kernel/*.whl; \
    SETUPTOOLS_SCM_PRETEND_VERSION_FOR_SGLANG=0.dev0+g303484f3da57 python3 -m pip install --no-index --no-build-isolation --no-deps -e ./python; \
    site=$(python3 -c "import sysconfig;print(sysconfig.get_path('purelib'))"); \
    cd "$site"; patch --batch --forward -p1 < /opt/slime-a5-build/950-gdn-split-ub.patch; \
    python3 -c "import importlib.metadata as m; assert m.version('sglang')=='0.dev0+g303484f3da57'; assert m.version('sgl-kernel-npu')=='2026.11.0.post4'"
ENV PYTHONPATH=/opt/sglang-main/python:${PYTHONPATH}

# PR154 training stack
ADD baseline/pr154.tgz /opt/grpo/
COPY baseline/bridge.patch /opt/grpo/bridge.patch
WORKDIR /opt/grpo
RUN set -eu; cd /workspace/Megatron-Bridge; patch --batch -p1 < /opt/grpo/bridge.patch; \
    cd /opt/grpo/slime; patch --batch -p1 < /opt/slime-a5-build/950-pageable-weight-backup.patch; \
    cd /opt/sglang-main; target=python/sglang/srt/utils/torch_memory_saver_adapter.py; \
    test "$(grep -c 'def cuda_graph(self, \*\*kwargs)' "$target")" = 3; \
    sed -i 's/def cuda_graph(self, \*\*kwargs)/def cuda_graph(self, *args, **kwargs)/;s/return _memory_saver.cuda_graph(\*\*kwargs)/return _memory_saver.cuda_graph(*args, **kwargs)/' "$target"; \
    grep -Fq 'return _memory_saver.cuda_graph(*args, **kwargs)' "$target"; \
    cd /opt/grpo; echo 'cc9c39c2aa19177abe9464741e121cf4cac90fd25484ef3cdf86535101e3a5b6  dapo-math-17k.jsonl' | sha256sum -c -; \
    test -f slime/scripts/models/qwen3.5-35B-A3B-vl.sh; \
    sed -i -e 's/--actor-num-gpus-per-node 8/--actor-num-gpus-per-node 4/' -e 's/--rollout-num-gpus 8/--rollout-num-gpus 4/' -e 's/--expert-model-parallel-size 4/--expert-model-parallel-size 2/' -e 's/0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15/0,1,2,3,4,5,6,7/g' scripts/run-qwen3.5-35b-a3b-npu.sh; \
    bash -n scripts/run-qwen3.5-35b-a3b-npu.sh
ENV PYTHONPATH=/opt/grpo/slime:/workspace/Megatron-Bridge/src:/workspace/Megatron-LM:/workspace/MegatronAdaptor:/workspace/TransformerEngineNPU:${PYTHONPATH}
ENV HF_CHECKPOINT=/models/Qwen3.5-35B-A3B PROMPT_DATA=/opt/grpo/dapo-math-17k.jsonl SLIME_ASCEND_ROOT=/opt/grpo

FROM grpo AS bridge

LABEL org.slime.sglang.revision="303484f3da5789f0a405bc8cfc158dff6d3791b8" \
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
