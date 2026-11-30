-- Menú Comercial: Pedidos a proveedor (MVP compra)
-- Idempotente. Busca sección por nombre 'Comercial'.

INSERT INTO public.menu_item (
  id_item, id_seccion, parent_id, etiqueta, icono, ruta, es_clickable, orden, estado
)
SELECT
  'c0a1b2c3-d4e5-4678-9012-a3b4c5d6e001'::uuid,
  ms.id_seccion,
  NULL,
  'Pedidos a proveedor',
  'bi bi-cart-check',
  NULL,
  false,
  10,
  true
FROM public.menu_seccion ms
WHERE ms.nombre = 'Comercial'
  AND NOT EXISTS (
    SELECT 1 FROM public.menu_item WHERE id_item = 'c0a1b2c3-d4e5-4678-9012-a3b4c5d6e001'::uuid
  );

INSERT INTO public.menu_item (
  id_item, id_seccion, parent_id, etiqueta, icono, ruta, es_clickable, orden, estado
)
SELECT
  'c0a1b2c3-d4e5-4678-9012-a3b4c5d6e002'::uuid,
  padre.id_seccion,
  padre.id_item,
  'Listado',
  'bi bi-list',
  '/comercial/pedidos-proveedor',
  true,
  1,
  true
FROM public.menu_item padre
WHERE padre.id_item = 'c0a1b2c3-d4e5-4678-9012-a3b4c5d6e001'::uuid
  AND NOT EXISTS (
    SELECT 1 FROM public.menu_item
    WHERE id_item = 'c0a1b2c3-d4e5-4678-9012-a3b4c5d6e002'::uuid
       OR ruta = '/comercial/pedidos-proveedor'
  );

INSERT INTO public.menu_item (
  id_item, id_seccion, parent_id, etiqueta, icono, ruta, es_clickable, orden, estado
)
SELECT
  'c0a1b2c3-d4e5-4678-9012-a3b4c5d6e003'::uuid,
  padre.id_seccion,
  padre.id_item,
  'Nuevo pedido',
  'bi bi-plus-circle',
  '/comercial/pedidos-proveedor/nuevo',
  true,
  2,
  true
FROM public.menu_item padre
WHERE padre.id_item = 'c0a1b2c3-d4e5-4678-9012-a3b4c5d6e001'::uuid
  AND NOT EXISTS (
    SELECT 1 FROM public.menu_item
    WHERE id_item = 'c0a1b2c3-d4e5-4678-9012-a3b4c5d6e003'::uuid
       OR ruta = '/comercial/pedidos-proveedor/nuevo'
  );

INSERT INTO public.perfil_menu_permiso (id_perfil, id_item, permitido)
SELECT p.id_perfil, i.id_item, true
FROM public.perfil p
CROSS JOIN public.menu_item i
WHERE i.id_item IN (
  'c0a1b2c3-d4e5-4678-9012-a3b4c5d6e001'::uuid,
  'c0a1b2c3-d4e5-4678-9012-a3b4c5d6e002'::uuid,
  'c0a1b2c3-d4e5-4678-9012-a3b4c5d6e003'::uuid
)
AND (
  LOWER(TRIM(p.nombre)) = 'admin'
  OR LOWER(p.nombre) LIKE '%admin%'
)
ON CONFLICT (id_perfil, id_item) DO UPDATE SET permitido = EXCLUDED.permitido;
