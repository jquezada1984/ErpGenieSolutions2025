"""Comprobaciones de pertenencia: ningún UUID del cliente autoriza por sí mismo."""
from marshmallow import ValidationError
from sqlalchemy import text
from utils.db import db


def cuenta_operativa(id_empresa, id_cuenta):
    if id_cuenta is None:
        return
    if not db.session.execute(text(
        'SELECT public.fn_contab_cuenta_operativa(CAST(:e AS uuid), CAST(:c AS uuid))'
    ), {'e': id_empresa, 'c': id_cuenta}).scalar():
        raise ValidationError({'id_cuenta_contable': ['Cuenta no operativa de la empresa']})


def plan_propio(id_empresa, id_plan):
    if not db.session.execute(text(
        'SELECT public.fn_contab_plan_propio(CAST(:e AS uuid), CAST(:p AS uuid))'
    ), {'e': id_empresa, 'p': id_plan}).scalar():
        raise ValidationError({'id_plan_contable': ['Plan no pertenece a la empresa']})
