-- Naturaleza del producto (alineado a Dolibarr):
-- activos solo Materia prima / Producto manufacturado.
-- Idempotente.

UPDATE naturaleza_item_catalogo
SET estado = true,
    nombre = 'Materia prima',
    updated_at = NOW()
WHERE codigo = 'MATERIA_PRIMA';

UPDATE naturaleza_item_catalogo
SET estado = true,
    nombre = 'Producto manufacturado',
    descripcion = COALESCE(descripcion, 'Item listo para venta o distribución'),
    updated_at = NOW()
WHERE codigo = 'PRODUCTO_TERMINADO';

UPDATE naturaleza_item_catalogo
SET estado = false,
    updated_at = NOW()
WHERE codigo IN ('SERVICIO', 'CONSUMIBLE', 'ACTIVO', 'OTRO')
  AND estado = true;
