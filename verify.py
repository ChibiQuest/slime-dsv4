"""Verify the A5 runtime without allocating a device; use --npu only with an idle card."""
import argparse
import importlib.metadata as md
from pathlib import Path
import platform
import sys

parser = argparse.ArgumentParser()
parser.add_argument("--npu", action="store_true", help="run a forward/backward check on visible NPU 0")
args = parser.parse_args()
assert platform.machine() == "aarch64" and sys.version_info[:3] == (3, 12, 15)
root = Path("/usr/local/Ascend/cann-9.2.0")
toolkit = (root / "aarch64-linux/ascend_toolkit_install.info").read_text().splitlines()
assert "version=9.2.0" in toolkit and "innerversion=V100R001C12SPC001B237" in toolkit
for component in ("runtime", "hccl", "ops_nn", "ops_transformer"):
    assert "Version=9.2.0" in (root / "share/info" / component / "version.info").read_text().splitlines()
assert (root / "opp/built-in").is_dir()
assert "9.2.0.B120" in Path("/usr/local/Ascend/nnal/atb/latest/version.info").read_text()

versions = {
    "flash-linear-attention-npu-a5": "26.10.0", "expecttest": "0.3.0",
    "torch": "2.13.0+cpu", "torch-npu": "2.13.0", "torchvision": "0.28.0+cpu",
    "triton": "3.6.0", "triton-ascend": "3.6.0+dev20261105160244",
    "flash-linear-attention": "0.5.2", "fla-core": "0.5.2",
    "sglang": "0.dev0+g303484f3da57", "sgl-kernel-npu": "2026.11.0.post4",
    "ray": "2.60.1", "sglang-router": "0.3.2", "transformers": "5.19.0",
    "tokenizers": "0.23.3", "xgrammar": "0.2.9", "torch-memory-saver": "0.0.8",
    "deep-ep": "1.0.0+cann.9.2.0.b237", "memfabric-hybrid": "1.5.0.dev20261127",
    "mindspeed-bridge": "0.5.0", "mindspeed": "0.18.0", "mindspeed-ops": "0.1.0",
    "megatron-core": "0.19.2", "megatron-energon": "7.3.2", "multi-storage-client": "0.50.0",
    "transformer-engine-npu": "2.17.1", "slime": "0.4.0", "mbridge": "0.15.1",
}
for package, expected in versions.items():
    installed = md.version(package)
    assert installed == expected, (package, installed, expected)
import sglang
import slime
assert Path(sglang.__file__).resolve().is_relative_to("/opt/sglang-main/python")
assert Path(slime.__file__).resolve().is_relative_to("/opt/grpo/slime")
import megatron_adaptor
from mindspeed_bridge.runtime.adaptor_guard import mindspeed_patch_import_guard
with mindspeed_patch_import_guard():
    from mindspeed_bridge.models.qwen_vl.modelling_qwen3_vl.chunk_gated_delta_rule import torch_chunk_gated_delta_rule
from fla.ops.gated_delta_rule import chunk_gated_delta_rule
assert chunk_gated_delta_rule.__module__ == "fla.ops.gated_delta_rule.chunk"
from megatron.energon import WorkerConfig, get_savable_loader, get_train_dataset
import megatron.bridge.data.vlm_datasets.preloaded_provider
import deep_ep
import sgl_kernel_npu
import torch_memory_saver
from triton.backends.ascend.compiler import AscendBackend
from triton.backends.nvidia.driver import CudaDriver
import torch
assert torch.version.cuda is None and not CudaDriver.is_active(), "CUDA backend misdetected after NPU adaptation"
import inspect
from fla.ops.common.backends.triton_ascend.chunk_o import chunk_fwd_o_npu
output_source = inspect.getsource(chunk_fwd_o_npu)
assert "from fla.ops.common.chunk_o import chunk_fwd_kernel_o" in output_source
assert "BK = 32" in output_source and "BV = 32" in output_source
assert "chunk_fwd_kernel_o_npu[" not in output_source
graph_source = Path("/opt/sglang-main/python/sglang/srt/hardware_backend/npu/graph_runner/npu_cudagraph_backend.py").read_text()
assert "        update_future.result()\n        graph.replay()" in graph_source
print("Packaged generic GDN output and serialized graph update: OK")
print("CANN, OPP, ATB, Python versions, Slime, FLA and native imports: OK")
if args.npu:
    import torch
    import torch_npu
    assert torch.npu.device_count() >= 1
    from triton.runtime import driver
    assert type(driver.active).__module__ == "triton.backends.ascend.driver"
    x = torch.tensor([1., 2., 3.], device="npu:0", requires_grad=True)
    (x * x).sum().backward()
    assert x.grad.cpu().tolist() == [2., 4., 6.]
    print("NPU forward/backward: OK")

import runpy
runpy.run_path("/opt/slime-a5-build/check-ascendc-install.py", run_name="__main__")
import subprocess
subprocess.run(["sha256sum","-c","/opt/slime-a5-build/ascendc-runtime.sha256"],check=True)
