"""Small BF16 NPU GDN check against FLA's own CPU reference; uses visible NPU 0."""
import json

import torch
import torch.nn.functional as F
import torch_npu  # noqa: F401

import megatron_adaptor
from mindspeed_bridge.models.qwen_vl.modelling_qwen3_vl.flash_gated_delta_rule import flash_gated_delta_rule as chunk_gated_delta_rule
from fla.ops.gated_delta_rule.naive import naive_recurrent_gated_delta_rule

torch.set_num_threads(2)
torch.manual_seed(20261207)
shape = (1, 128, 2, 128)
q = F.normalize(torch.randn(shape), dim=-1).to(torch.bfloat16)
k = F.normalize(torch.randn(shape), dim=-1).to(torch.bfloat16)
v = torch.randn(shape).to(torch.bfloat16)
g = -F.softplus(torch.randn(shape[:-1])) / 8
# Exercise the exp(-cumulative_gate) overflow corner that broke real training.
g[:, :, 0] = -8.0
beta = torch.randn(shape[:-1]).sigmoid()
cpu = [x.detach().float().requires_grad_() for x in (q, k, v, g, beta)]
npu = [x.detach().to("npu:0").requires_grad_() for x in (q, k, v, g, beta)]
dy = torch.randn(shape)

expected, expected_state = naive_recurrent_gated_delta_rule(
    q=cpu[0], k=cpu[1], v=cpu[2], g=cpu[3], beta=cpu[4], output_final_state=True,
)
actual, actual_state = chunk_gated_delta_rule(
    q=npu[0], k=npu[1], v=npu[2], g=npu[3], beta=npu[4], output_final_state=True,
)
(expected * dy).mean().backward()
(actual.float() * dy.to("npu:0")).mean().backward()
torch.npu.synchronize()

metrics = {}


def compare(name, observed, reference, tolerance):
    observed = observed.detach().cpu().float()
    reference = reference.detach().cpu().float()
    assert torch.isfinite(observed).all(), name
    assert torch.isfinite(reference).all(), name
    error = observed - reference
    relative_l2 = (error.norm() / reference.norm().clamp_min(1e-12)).item()
    metrics[name] = {"max_abs": error.abs().max().item(), "relative_l2": relative_l2}
    assert relative_l2 <= tolerance, (name, metrics[name], tolerance)


compare("output", actual, expected, 0.02)
compare("final_state", actual_state, expected_state, 0.02)
for name, observed, reference in zip(("q", "k", "v", "g", "beta"), npu, cpu):
    assert observed.grad is not None and reference.grad is not None, name
    compare("grad_" + name, observed.grad, reference.grad, 0.05)
print(json.dumps(metrics, sort_keys=True))
print("GDN BF16 forward/backward vs CPU reference: OK")
