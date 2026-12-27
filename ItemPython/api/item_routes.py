from flask import Blueprint, request, jsonify
from marshmallow import ValidationError
from sqlalchemy.exc import IntegrityError, SQLAlchemyError

from services.item_service import (
    servicio_crear_item,
    servicio_actualizar_item,
    servicio_actualizar_servicio,
    servicio_cambiar_estado_item,
)
from services.etiqueta_categoria_service import (
    servicio_cambiar_estado_etiqueta_categoria,
    servicio_crear_etiqueta_categoria,
    servicio_listar_etiqueta_categoria,
    servicio_actualizar_etiqueta_categoria,
)

item_bp = Blueprint("item_bp", __name__)


def _ctx_empresa_user():
    id_empresa = request.headers.get("X-Company-Id") or request.headers.get("x-company-id")
    user_id = request.headers.get("X-User-Id") or request.headers.get("x-user-id")
    return id_empresa, user_id


def _truthy_query(val) -> bool:
    """Query flags: 1, true, yes, si, on."""
    if val is None:
        return False
    s = str(val).strip().lower()
    return s in ("1", "true", "yes", "si", "sí", "on")


def _mensaje_integridad(exc: IntegrityError, body: dict | None = None) -> str:
    """Traduce UniqueViolation / FK a mensaje claro para el usuario (sin SQL)."""
    raw = str(getattr(exc, "orig", None) or exc).lower()
    body = body or {}
    ref = (
        str(body.get("producto_ref") or body.get("codigo") or "").strip()
        or None
    )

    if "uq_item_producto_empresa" in raw or (
        "producto_ref" in raw and ("unique" in raw or "duplicate" in raw)
    ):
        if ref:
            return (
                f'Ya existe un producto con el código "{ref}" en esta empresa. '
                "Use otro código / referencia."
            )
        return (
            "Ya existe un producto con ese código / referencia en esta empresa. "
            "Use otro código."
        )

    if "item_etiqueta" in raw and ("unique" in raw or "duplicate" in raw):
        return "Ya existe una etiqueta o categoría con ese nombre en esta empresa."

    if "foreign key" in raw or "fk_" in raw:
        return "Hay un dato relacionado inválido o inexistente. Revise catálogos y almacén."

    return "No se pudo guardar: hay un dato duplicado o en conflicto. Revise el formulario."


@item_bp.route("/item", methods=["POST", "OPTIONS"])
@item_bp.route("/item/", methods=["POST", "OPTIONS"])
def crear_item():
    if request.method == "OPTIONS":
        return "", 204

    id_empresa_hdr, user_id = _ctx_empresa_user()
    body = request.get_json(silent=True) or {}
    id_empresa = (body.get("id_empresa") or id_empresa_hdr or "").strip()
    if not id_empresa:
        return jsonify({"success": False, "error": "Falta id_empresa en body o header X-Company-Id"}), 400

    try:
        res = servicio_crear_item(body, id_empresa=id_empresa, user_id=user_id)
        return jsonify(res), 201
    except ValidationError as ve:
        return jsonify({"success": False, "errors": ve.messages}), 400
    except IntegrityError as e:
        return jsonify({"success": False, "error": _mensaje_integridad(e, body)}), 409
    except SQLAlchemyError:
        return jsonify({"success": False, "error": "No se pudo guardar el producto. Intente de nuevo."}), 500
    except Exception as e:
        return jsonify({"success": False, "error": str(e) or "Error inesperado al crear el producto"}), 500


@item_bp.route("/item/<id_item>/estado", methods=["PATCH", "OPTIONS"])
@item_bp.route("/item/<id_item>/estado/", methods=["PATCH", "OPTIONS"])
def cambiar_estado_item_route(id_item: str):
    if request.method == "OPTIONS":
        return "", 204

    id_empresa_hdr, user_id = _ctx_empresa_user()
    body = request.get_json(silent=True) or {}
    id_empresa = (body.get("id_empresa") or id_empresa_hdr or "").strip()
    if not id_empresa:
        return jsonify({"success": False, "error": "Falta id_empresa en body o header X-Company-Id"}), 400
    if "estado" not in body:
        return jsonify({"success": False, "error": "Falta el campo estado"}), 400

    try:
        res = servicio_cambiar_estado_item(
            id_item,
            id_empresa=id_empresa,
            estado=bool(body.get("estado")),
            user_id=user_id,
        )
        return jsonify(res), 200
    except ValidationError as ve:
        return jsonify({"success": False, "errors": ve.messages}), 400
    except LookupError:
        return jsonify({"success": False, "error": "Ítem no encontrado o sin permiso para actualizarlo"}), 404
    except SQLAlchemyError:
        return jsonify({"success": False, "error": "No se pudo cambiar el estado. Intente de nuevo."}), 500
    except Exception as e:
        return jsonify({"success": False, "error": str(e) or "Error inesperado al cambiar el estado"}), 500


@item_bp.route("/item/<id_item>", methods=["PUT", "OPTIONS"])
@item_bp.route("/item/<id_item>/", methods=["PUT", "OPTIONS"])
def actualizar_item(id_item: str):
    if request.method == "OPTIONS":
        return "", 204

    id_empresa_hdr, user_id = _ctx_empresa_user()
    body = request.get_json(silent=True) or {}
    id_empresa = (body.get("id_empresa") or id_empresa_hdr or "").strip()
    if not id_empresa:
        return jsonify({"success": False, "error": "Falta id_empresa en body o header X-Company-Id"}), 400

    try:
        res = servicio_actualizar_item(body, id_item=id_item, id_empresa=id_empresa, user_id=user_id)
        return jsonify(res), 200
    except ValidationError as ve:
        return jsonify({"success": False, "errors": ve.messages}), 400
    except LookupError:
        return jsonify({"success": False, "error": "Ítem no encontrado o sin permiso para actualizarlo"}), 404
    except IntegrityError as e:
        return jsonify({"success": False, "error": _mensaje_integridad(e, body)}), 409
    except SQLAlchemyError:
        return jsonify({"success": False, "error": "No se pudo guardar el producto. Intente de nuevo."}), 500
    except Exception as e:
        return jsonify({"success": False, "error": str(e) or "Error inesperado al actualizar el producto"}), 500


@item_bp.route("/item/servicio/<id_item>", methods=["PUT", "OPTIONS"])
@item_bp.route("/item/servicio/<id_item>/", methods=["PUT", "OPTIONS"])
def actualizar_servicio(id_item: str):
    if request.method == "OPTIONS":
        return "", 204

    id_empresa_hdr, user_id = _ctx_empresa_user()
    body = request.get_json(silent=True) or {}
    id_empresa = (body.get("id_empresa") or id_empresa_hdr or "").strip()
    if not id_empresa:
        return jsonify({"success": False, "error": "Falta id_empresa en body o header X-Company-Id"}), 400

    try:
        res = servicio_actualizar_servicio(body, id_item=id_item, id_empresa=id_empresa, user_id=user_id)
        return jsonify(res), 200
    except ValidationError as ve:
        return jsonify({"success": False, "errors": ve.messages}), 400
    except LookupError:
        return jsonify({"success": False, "error": "Servicio no encontrado o sin permiso para actualizarlo"}), 404
    except IntegrityError as e:
        return jsonify({"success": False, "error": _mensaje_integridad(e, body)}), 409
    except SQLAlchemyError:
        return jsonify({"success": False, "error": "No se pudo guardar el servicio. Intente de nuevo."}), 500
    except Exception as e:
        return jsonify({"success": False, "error": str(e) or "Error inesperado al actualizar el servicio"}), 500


@item_bp.route("/item/etiqueta-categoria/<id_etiqueta_categoria>", methods=["PUT", "OPTIONS"])
def actualizar_etiqueta_categoria(id_etiqueta_categoria: str):
    """PUT: actualiza fila en public.item_etiqueta_categoria (misma empresa que body/header)."""
    if request.method == "OPTIONS":
        return "", 204

    id_empresa_hdr, user_id = _ctx_empresa_user()
    body = request.get_json(silent=True) or {}
    id_empresa = (body.get("id_empresa") or id_empresa_hdr or "").strip()
    if not id_empresa:
        return jsonify({"success": False, "error": "Falta id_empresa en body o header X-Company-Id"}), 400

    try:
        res = servicio_actualizar_etiqueta_categoria(
            body,
            id_etiqueta_categoria=id_etiqueta_categoria.strip(),
            id_empresa=id_empresa,
            user_id=user_id,
        )
        return jsonify(res), 200
    except ValidationError as ve:
        return jsonify({"success": False, "errors": ve.messages}), 400
    except LookupError:
        return jsonify({"success": False, "error": "Etiqueta/categoría no encontrada o sin permiso para actualizarla"}), 404
    except IntegrityError as e:
        return jsonify({"success": False, "error": _mensaje_integridad(e, body)}), 409
    except SQLAlchemyError:
        return jsonify({"success": False, "error": "No se pudo guardar la etiqueta/categoría. Intente de nuevo."}), 500
    except Exception as e:
        return jsonify({"success": False, "error": str(e) or "Error inesperado al actualizar la etiqueta/categoría"}), 500


@item_bp.route(
    "/item/etiqueta-categoria/<id_etiqueta_categoria>/estado",
    methods=["PATCH", "OPTIONS"],
)
def cambiar_estado_etiqueta_categoria(id_etiqueta_categoria: str):
    """PATCH: actualiza solo estado (+ updated_at, updated_by) en public.item_etiqueta_categoria."""
    if request.method == "OPTIONS":
        return "", 204

    id_empresa_hdr, user_id = _ctx_empresa_user()
    body = request.get_json(silent=True) or {}
    be = body.get("id_empresa")
    if be is not None and str(be).strip():
        id_empresa = str(be).strip()
    else:
        id_empresa = (id_empresa_hdr or "").strip() if id_empresa_hdr else ""
    if not id_empresa:
        return jsonify({"success": False, "error": "Falta id_empresa en body o header X-Company-Id"}), 400

    try:
        res = servicio_cambiar_estado_etiqueta_categoria(
            body,
            id_etiqueta_categoria=id_etiqueta_categoria.strip(),
            id_empresa=id_empresa,
            user_id=user_id,
        )
        return jsonify(res), 200
    except ValidationError as ve:
        return jsonify({"success": False, "errors": ve.messages}), 400
    except LookupError:
        return jsonify(
            {"success": False, "error": "Etiqueta/categoría no encontrada o sin permiso para actualizar el estado"}
        ), 404
    except IntegrityError as e:
        return jsonify({"success": False, "error": _mensaje_integridad(e, body)}), 409
    except SQLAlchemyError:
        return jsonify({"success": False, "error": "No se pudo cambiar el estado. Intente de nuevo."}), 500
    except Exception as e:
        return jsonify({"success": False, "error": str(e) or "Error inesperado al cambiar el estado"}), 500


@item_bp.route("/item/etiqueta-categoria", methods=["GET", "POST", "OPTIONS"])
def etiqueta_categoria():
    """GET: lista public.item_etiqueta_categoria. POST: inserta fila."""
    if request.method == "OPTIONS":
        return "", 204

    if request.method == "GET":
        id_empresa_hdr, _ = _ctx_empresa_user()
        id_empresa = (request.args.get("id_empresa") or id_empresa_hdr or "").strip()
        if not id_empresa:
            return jsonify({"success": True, "data": []}), 200

        id_tipo_item = (request.args.get("id_tipo_item") or "").strip() or None
        # Modal producto: incluir filas legado id_tipo_item NULL; modal servicio no envía este flag.
        incluir_sin_tipo_item = bool(id_tipo_item) and _truthy_query(
            request.args.get("incluir_sin_tipo_item")
        )

        try:
            data = servicio_listar_etiqueta_categoria(
                id_empresa,
                id_tipo_item,
                incluir_sin_tipo_item=incluir_sin_tipo_item,
            )
            return jsonify({"success": True, "data": data}), 200
        except SQLAlchemyError:
            return jsonify({"success": False, "error": "No se pudo cargar el catálogo. Intente de nuevo."}), 500
        except Exception as e:
            return jsonify({"success": False, "error": str(e) or "Error inesperado"}), 500

    id_empresa_hdr, user_id = _ctx_empresa_user()
    body = request.get_json(silent=True) or {}
    id_empresa = (body.get("id_empresa") or id_empresa_hdr or "").strip()
    if not id_empresa:
        return jsonify({"success": False, "error": "Falta id_empresa en body o header X-Company-Id"}), 400

    try:
        res = servicio_crear_etiqueta_categoria(body, id_empresa=id_empresa, user_id=user_id)
        return jsonify(res), 201
    except ValidationError as ve:
        return jsonify({"success": False, "errors": ve.messages}), 400
    except IntegrityError as e:
        return jsonify({"success": False, "error": _mensaje_integridad(e, body)}), 409
    except SQLAlchemyError:
        return jsonify({"success": False, "error": "No se pudo crear la etiqueta/categoría. Intente de nuevo."}), 500
    except Exception as e:
        return jsonify({"success": False, "error": str(e) or "Error inesperado al crear la etiqueta/categoría"}), 500
