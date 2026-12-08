"""Check the installed A5 AscendC package without allocating NPU tensors."""
import importlib.metadata as md
import json
import os
from pathlib import Path
import platform

assert platform.machine() == 'aarch64'
assert md.version('flash-linear-attention-npu-a5') == '26.10.0'
assert md.version('torch') == '2.13.0+cpu'
assert md.version('torch-npu') == '2.13.0'
assert md.version('triton-ascend') == '3.6.0+dev20261105160244'
import fla_npu
from fla_npu.ops import ascendc

names = ('recompute_w_u_fwd', 'chunk_gated_delta_rule_fwd_h', 'chunk_fwd_o',
         'chunk_bwd_dv_local', 'chunk_gated_delta_rule_bwd_dhu', 'chunk_bwd_dqkwg',
         'prepare_wy_repr_bwd_da', 'prepare_wy_repr_bwd_full')
for name in names:
    assert callable(getattr(ascendc, name)), name
package = Path(fla_npu.__file__).resolve().parent
vendor = package / 'opp/vendors/fla_npu_transformer'
library = vendor / 'op_api/lib/libcust_opapi.so'
assert library.is_file(), library
assert not (library.parent / 'libopapi.so').exists()
assert not (library.parent / 'libopapi.so').is_symlink()
assert Path(os.environ['FLA_NPU_OP_API_LIB']).resolve() == library.resolve()
configs = list((vendor / 'op_impl/ai_core/tbe/kernel/config').glob('*'))
assert configs and any('950' in p.name for p in configs), [str(p) for p in configs]
assert str(vendor) in os.environ['ASCEND_CUSTOM_OPP_PATH'].split(':')
assert fla_npu.load_ascendc_opapi_libraries()
print(json.dumps({'package': 'flash-linear-attention-npu-a5', 'version': '26.10.0',
                  'module': str(package), 'kernel_configs': [p.name for p in configs],
                  'gdn_api_count': len(names), 'gdn_apis': list(names),
                  'device_execution_tested': False}, ensure_ascii=False))
print('FLA_NPU_INSTALL_AND_API_OK')
