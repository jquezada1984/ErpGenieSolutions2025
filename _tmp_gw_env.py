import subprocess
import json
import urllib.request
import urllib.error

print("=== env ===")
out = subprocess.check_output(
    ["docker", "exec", "erp-gateway-api-dev", "printenv", "ITEM_PY_BASE_URL"],
    text=True,
)
print(repr(out))

print("=== ping python from gateway ===")
# Use node inside gateway to POST like the service does
script = r"""
const axios = require('axios');
const BASE = process.env.ITEM_PY_BASE_URL || 'http://localhost:3012';
(async () => {
  try {
    const res = await axios.post(BASE + '/api/item', {
      id_empresa: 'd2600c4c-2ce7-4d01-b6e8-82f028e69d27',
      etiqueta: 'helados-gw',
      estado: true,
      inventariable: true,
      producto_ref: 'gw-node-' + Date.now(),
      id_tipo_item: '991d248f-b44a-48d4-9a2f-f33529d9cf05',
      id_estado_venta: '1557bf60-0db7-4a94-b7cf-396d62ee8070',
      id_estado_compra: 'be0053b9-3a29-4991-b5d3-87c96f03fa02',
      id_naturaleza_item: '2f41e1af-4ccf-43c6-857e-56cd041bb27a',
      id_tipo_control_inventario: '1adf0297-d1cc-42a7-8236-c9d80212af3c',
      id_tipo_control_caducidad: '82bbdeaa-ae76-4f52-b03c-b7a503c2454a',
    }, {
      headers: {
        'Content-Type': 'application/json',
        'X-Company-Id': 'd2600c4c-2ce7-4d01-b6e8-82f028e69d27',
        'X-User-Id': '00000000-0000-0000-0000-000000000001',
      },
      timeout: 30000,
      validateStatus: () => true,
    });
    console.log('status', res.status);
    console.log(JSON.stringify(res.data));
  } catch (e) {
    console.log('catch', e.message);
    console.log('code', e.code);
    console.log('resp', e.response && e.response.status, e.response && e.response.data);
  }
})();
"""
r = subprocess.run(
    ["docker", "exec", "-i", "erp-gateway-api-dev", "node", "-e", script],
    capture_output=True,
    text=True,
)
print("stdout:", r.stdout)
print("stderr:", r.stderr)
print("code:", r.returncode)
