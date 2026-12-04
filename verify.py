"""Verify the A5 runtime without allocating a device; use --npu only with an idle card."""
import argparse
import importlib.metadata as md
from pathlib import Path
import platform
import sys

parser = argparse.ArgumentParser()
parser.add_argument("--npu", action="store_true", help="run a forward/backward check on visible NPU 0")
args = parser.parse_args()
assert platform.machine() == "aarch64" and sys.version_info[:3] == (3, 12, 13)
root = Path("/usr/local/Ascend/cann-9.1.0")
toolkit = (root / "aarch64-linux/ascend_toolkit_install.info").read_text().splitlines()
assert "version=9.1.0" in toolkit and "innerversion=V100R001C11SPC001B243" in toolkit
for component in ("runtime", "hccl", "ops_nn", "ops_transformer"):
    assert "Version=9.1.0" in (root / "share/info" / component / "version.info").read_text().splitlines()
for vendor in ("customize", "custom_transformer"):
    assert (root / "opp/vendors" / vendor / "bin/set_env.bash").is_file(), vendor
assert "9.1.0.B150" in Path("/usr/local/Ascend/nnal/atb/latest/version.info").read_text()

versions = {
    "torch": "2.10.0+cpu", "torch-npu": "2.10.0.post6", "torchvision": "0.25.0+cpu",
    "triton": "3.5.0", "triton-ascend": "3.2.2",
    "flash-linear-attention": "0.5.2", "fla-core": "0.5.2",
    "sglang": "0.dev0+g303484f3da57", "sgl-kernel-npu": "2026.11.0.post4",
    "ray": "2.60.1", "sglang-router": "0.3.2", "transformers": "5.19.0",
    "tokenizers": "0.23.3", "xgrammar": "0.2.9", "torch-memory-saver": "0.0.8",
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
print("CANN, OPP, ATB, Python versions, Slime and FLA imports: OK")
if args.npu:
    import torch
    import torch_npu
    assert torch.npu.device_count() >= 1
    x = torch.tensor([1., 2., 3.], device="npu:0", requires_grad=True)
    (x * x).sum().backward()
    assert x.grad.cpu().tolist() == [2., 4., 6.]
    print("NPU forward/backward: OK")
