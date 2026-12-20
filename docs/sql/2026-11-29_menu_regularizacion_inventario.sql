-- Menú: Regularización de inventario (sección Productos | Servicios)
-- Ruta: /items/stock/regularizacion → CambioMasivoStock (AJUSTE_*)
-- Idempotente. UUID 000038 (000037 puede ser Transferencias en algunos entornos).

INSERT INTO public.menu_item (
  id_item, id_seccion, parent_id, etiqueta, icono, ruta, es_clickable, orden, estado
)
SELECT
  'b1c2d3e4-f5a6-4789-a012-697465000038'::uuid,
  '065855e9-6c56-427d-bb22-793718cc304e'::uuid,
  'b1c2d3e4-f5a6-4789-a012-697465000030'::uuid,
  'Regularización de inventario',
  'bi bi-clipboard-check',
  '/items/stock/regularizacion',
  true,
  7,
  true
WHERE NOT EXISTS (
  SELECT 1 FROM public.menu_item
  WHERE id_item = 'b1c2d3e4-f5a6-4789-a012-697465000038'::uuid
     OR ruta = '/items/stock/regularizacion'
);

-- Atributos de variantes también bajo Servicios (misma pantalla)
INSERT INTO public.menu_item (
  id_item, id_seccion, parent_id, etiqueta, icono, ruta, es_clickable, orden, estado
)
SELECT
  'b1c2d3e4-f5a6-4789-a012-697465000013'::uuid,
  '065855e9-6c56-427d-bb22-793718cc304e'::uuid,
  'b1c2d3e4-f5a6-4789-a012-697465000010'::uuid,
  'Atributos de variantes',
  'bi bi-tags',
  '/items/servicios/atributos',
  true,
  3,
  true
WHERE NOT EXISTS (
  SELECT 1 FROM public.menu_item
  WHERE id_item = 'b1c2d3e4-f5a6-4789-a012-697465000013'::uuid
     OR ruta = '/items/servicios/atributos'
);

INSERT INTO public.perfil_menu_permiso (id_perfil, id_item, permitido)
SELECT p.id_perfil, i.id_item, true
FROM public.perfil p
CROSS JOIN public.menu_item i
WHERE i.id_item IN (
  'b1c2d3e4-f5a6-4789-a012-697465000038'::uuid,
  'b1c2d3e4-f5a6-4789-a012-697465000013'::uuid
)
AND (
  LOWER(TRIM(p.nombre)) = 'admin'
  OR LOWER(p.nombre) LIKE '%admin%'
)
ON CONFLICT (id_perfil, id_item) DO UPDATE SET permitido = EXCLUDED.permitido;
