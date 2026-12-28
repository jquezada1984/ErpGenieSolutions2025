# Malo — patrones a no repetir

| Qué | Por qué está mal | Criterio |
|---|---|---|
| `cur.execute("SELECT * FROM factura WHERE id_empresa = %s …")` en Python | SQL embebido: debe ser un SP | C-P1 |
| `db.session.add(obj); db.session.commit()` en código nuevo | escritura ORM nueva | C-P1 |
| `id_empresa = body.get('id_empresa')` para un usuario EMPRESA | el cliente elige la empresa; usar `resolve_id_empresa` | R-P1 |
| `UNIQUE (numero)` en una tabla multiempresa | dos empresas no pueden tener el mismo correlativo | C-S2 |
| `findOne({ where: { id } })` en Nest sin `id_empresa` | lectura cruzada entre empresas por id | R-N1 |
| Query GraphQL nueva fuera de `assert…EmpresaAlignment` | un usuario EMPRESA puede pedir datos de otra empresa | C-G3 |
| Mostrar siempre el combo de empresas | rompe `multiempresa-scope.mdc` para EMPRESA | R-F1 |
| `import Vista from '../views/…'` estático en `Router.tsx` | sin carga perezosa | C-F2 |
| `menu_item` nuevo sin `perfil_menu_permiso` | el menú no aparece a nadie | C-M2 |
| Pegar el `card.php` o el `.sql` de Dolibarr y traducir | GPLv3 y otro modelo de datos | R-X1 |
| Aprovechar para "arreglar" otro módulo | fuera de alcance, ensucia la revisión | R-X2 |
