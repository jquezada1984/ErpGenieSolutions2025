import json
import urllib.error
import urllib.request

payload = {
    "id_empresa": "d2600c4c-2ce7-4d01-b6e8-82f028e69d27",
    "etiqueta": "helados",
    "estado": True,
    "inventariable": True,
    "producto_ref": "HELADO-OK-001",
    "descripcion": "dsdasdsad",
    "nota_interna": "dasdsa",
    "precio_venta": 0,
    "precio_minimo": 0,
    "precio_compra": 0,
    "peso": 0,
    "longitud": 0,
    "anchura": 0,
    "altura": 0,
    "superficie": 0,
    "volumen": 0,
    "stock_minimo_alerta": 1000,
    "stock_deseado": 1500,
    "id_almacen_defecto": "1216c6d0-4f0e-4a90-8a79-c6a099fdd68b",
    "id_tipo_item": "991d248f-b44a-48d4-9a2f-f33529d9cf05",
    "id_estado_venta": "1557bf60-0db7-4a94-b7cf-396d62ee8070",
    "id_estado_compra": "be0053b9-3a29-4991-b5d3-87c96f03fa02",
    "id_naturaleza_item": "2f41e1af-4ccf-43c6-857e-56cd041bb27a",
    "id_tipo_control_inventario": "1adf0297-d1cc-42a7-8236-c9d80212af3c",
    "id_tipo_control_caducidad": "82bbdeaa-ae76-4f52-b03c-b7a503c2454a",
}

# Via gateway (como el front)
req = urllib.request.Request(
    "http://localhost:3002/api/item",
    data=json.dumps(payload).encode(),
    headers={
        "Content-Type": "application/json",
        "X-Company-Id": payload["id_empresa"],
        "X-User-Id": "00000000-0000-0000-0000-000000000001",
        "X-Scope-Acceso": "GLOBAL",
    },
    method="POST",
)
try:
    with urllib.request.urlopen(req, timeout=30) as resp:
        print("gateway status", resp.status)
        print(resp.read().decode())
except urllib.error.HTTPError as e:
    print("gateway status", e.code)
    print(e.read().decode())

# Direct Python same payload
req2 = urllib.request.Request(
    "http://localhost:3012/api/item",
    data=json.dumps(payload).encode(),
    headers={
        "Content-Type": "application/json",
        "X-Company-Id": payload["id_empresa"],
        "X-User-Id": "00000000-0000-0000-0000-000000000001",
    },
    method="POST",
)
try:
    with urllib.request.urlopen(req2, timeout=30) as resp:
        print("python status", resp.status)
        print(resp.read().decode())
except urllib.error.HTTPError as e:
    print("python status", e.code)
    print(e.read().decode())
