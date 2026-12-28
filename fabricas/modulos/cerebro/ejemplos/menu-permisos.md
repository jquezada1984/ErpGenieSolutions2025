# Bueno — menú + permisos idempotente

Referencia real: `docs/sql/2026-11-29_menu_comercial_pedidos_proveedor.sql`
(y `docs/sql/2026-12-23_permisos_admin_todos_items.sql` para el filtro de perfiles admin).

Forma (columnas reales de `menu_item` y `perfil_menu_permiso`):

```sql
-- 1) Padre (agrupador, no clicable) colgado de la sección por nombre
INSERT INTO public.menu_item (
  id_item, id_seccion, parent_id, etiqueta, icono, ruta, es_clickable, orden, estado
)
SELECT '<uuid-padre>'::uuid, ms.id_seccion, NULL, 'Presupuestos', 'bi bi-file-text', NULL, false, 20, true
FROM public.menu_seccion ms
WHERE ms.nombre = 'Comercial'
  AND NOT EXISTS (SELECT 1 FROM public.menu_item WHERE id_item = '<uuid-padre>'::uuid);

-- 2) Hijos clicables con ruta = rutas_front del manifiesto
INSERT INTO public.menu_item (
  id_item, id_seccion, parent_id, etiqueta, icono, ruta, es_clickable, orden, estado
)
SELECT '<uuid-hijo>'::uuid, padre.id_seccion, padre.id_item, 'Listado', 'bi bi-list',
       '/comercial/presupuestos', true, 1, true
FROM public.menu_item padre
WHERE padre.id_item = '<uuid-padre>'::uuid
  AND NOT EXISTS (
    SELECT 1 FROM public.menu_item
    WHERE id_item = '<uuid-hijo>'::uuid OR ruta = '/comercial/presupuestos'
  );

-- 3) Permisos: perfiles admin de TODAS las empresas, sin tocar los permisos existentes de otros items
INSERT INTO public.perfil_menu_permiso (id_perfil, id_item, permitido)
SELECT p.id_perfil, i.id_item, true
FROM public.perfil p
CROSS JOIN public.menu_item i
WHERE i.id_item IN ('<uuid-padre>'::uuid, '<uuid-hijo>'::uuid)
  AND (LOWER(TRIM(p.nombre)) = 'admin' OR LOWER(p.nombre) LIKE '%admin%')
ON CONFLICT (id_perfil, id_item) DO UPDATE SET permitido = EXCLUDED.permitido;
```

UUID fijos: generarlos nuevos (no reutilizar los de Comercial) y que cada uno del bloque 1–2 aparezca en el bloque 3.
