-- =============================================================================
-- ERP Genie Solutions — Esquema "public" (Supabase / PostgreSQL)
-- =============================================================================
-- Contenido : SOLO estructura (DDL). Sin registros ni datos.
-- Origen    : catálogo de PostgreSQL (pg_catalog) vía MCP de Supabase, solo lectura.
-- Fecha     : 2026-10-18
-- Totales   : 117 tablas, 259 claves foráneas, 2 tipos ENUM, 6 secuencias.
--
-- Orden del archivo:
--   1. Índice de tablas y relaciones (comentarios)
--   2. Tipos ENUM
--   3. Secuencias
--   4. Tablas (columnas, PK, UNIQUE, CHECK) en orden alfabético
--   5. Índices adicionales
--   6. Claves foráneas (al final para que el orden de creación no importe)
--   7. Comentarios de tablas y columnas
--
-- Nota: ninguna tabla tiene Row Level Security (RLS) activado.
-- =============================================================================

-- =============================================================================
-- 1. ÍNDICE DE TABLAS Y RELACIONES
--    "->"  esta tabla referencia a otra (FK saliente)
--    "<-"  otras tablas que referencian a esta (FK entrante)
-- =============================================================================
-- almacen
--     -> empresa(id_empresa) por (id_empresa)  [ON UPDATE CASCADE ON DELETE RESTRICT]
--     -> provincia(id_provincia) por (id_provincia)
--     <- cambio_masivo_stock, inventario, item, item_lote_serie, movimiento_inventario, recepcion_detalle, stock_item_almacen, transferencia_stock
-- asiento_contable
--     -> asiento_contable(id_asiento_contable) por (reversed_entry_id)  [ON DELETE SET NULL]
--     -> diario_contable(id_diario_contable) por (id_diario_contable)  [ON DELETE RESTRICT]
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> usuario(id_usuario) por (id_usuario_aprobacion)  [ON DELETE SET NULL]
--     -> usuario(id_usuario) por (id_usuario_creacion)  [ON DELETE SET NULL]
--     <- documento_origen, factura, factura_linea, movimiento_bancario, movimiento_contable, movimiento_inventario, nota_credito, pago, retencion, asiento_contable (auto-referencia)
-- banco
--     <- cuenta_bancaria
-- cambio_masivo_stock
--     -> almacen(id_almacen) por (id_almacen)  [ON DELETE RESTRICT]
--     -> almacen(id_empresa, id_almacen) por (id_empresa, id_almacen)  [ON DELETE RESTRICT]
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     <- cambio_masivo_stock_detalle
-- cambio_masivo_stock_detalle
--     -> cambio_masivo_stock(id_cambio_masivo_stock) por (id_cambio_masivo_stock)  [ON DELETE RESTRICT]
--     -> item(id_item) por (id_item)  [ON DELETE RESTRICT]
-- categoria_gasto
--     -> empresa(id_empresa) por (id_empresa)
--     <- gasto
-- categoria_item
--     -> categoria_item(id_categoria_item) por (id_categoria_padre)
--     -> empresa(id_empresa) por (id_empresa)
--     <- item, categoria_item (auto-referencia)
-- centro_costo
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     <- movimiento_centro_costo
-- cierre_contable
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> periodo_contable(id_periodo_contable) por (id_periodo_contable)  [ON DELETE RESTRICT]
--     -> usuario(id_usuario) por (id_usuario_cierre)  [ON DELETE RESTRICT]
-- cierre_cuenta
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_contable)  [ON DELETE RESTRICT]
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> periodo_contable(id_periodo_contable) por (id_periodo_contable)  [ON DELETE RESTRICT]
--     -> usuario(id_usuario) por (id_usuario_cierre)  [ON DELETE SET NULL]
-- ciudad
--     -> provincia(id_provincia) por (id_provincia)  [ON UPDATE CASCADE ON DELETE CASCADE]
-- conciliacion_bancaria
--     -> cuenta_bancaria(id_cuenta_bancaria) por (id_cuenta_bancaria)  [ON DELETE RESTRICT]
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> periodo_contable(id_periodo_contable) por (id_periodo_contable)  [ON DELETE RESTRICT]
--     -> usuario(id_usuario) por (id_usuario_conciliacion)  [ON DELETE SET NULL]
--     <- movimiento_bancario
-- condicion_pago_catalogo
--     <- factura, tercero
-- configuracion_contabilidad
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_resultado_ganancia)
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_resultado_perdida)
--     -> diario_contable(id_diario_contable) por (id_diario_cierre)
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> moneda(id_moneda) por (id_moneda_base)  [ON DELETE RESTRICT]
-- contable_externo
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE CASCADE]
--     -> pais(id_pais) por (id_pais)  [ON DELETE SET NULL]
--     -> provincia(id_provincia) por (id_provincia)  [ON DELETE SET NULL]
--     -> usuario(id_usuario) por (created_by)
--     -> usuario(id_usuario) por (updated_by)
-- contacto_direccion
--     -> provincia(id_provincia) por (id_provincia)  [ON UPDATE CASCADE ON DELETE SET NULL]
--     -> tercero(id_tercero) por (id_tercero)  [ON DELETE CASCADE]
-- cotizacion
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> tercero(id_tercero) por (id_tercero)  [ON DELETE RESTRICT]
--     -> usuario(id_usuario) por (id_usuario_aprobacion)  [ON DELETE SET NULL]
--     -> usuario(id_usuario) por (id_usuario_creacion)  [ON DELETE SET NULL]
--     <- cotizacion_linea, cotizacion_prefactura, prefactura
-- cotizacion_linea
--     -> cotizacion(id_cotizacion) por (id_cotizacion)  [ON DELETE RESTRICT]
--     <- prefactura_linea
-- cotizacion_prefactura
--     -> cotizacion(id_cotizacion) por (id_cotizacion)  [ON DELETE RESTRICT]
--     -> prefactura(id_prefactura) por (id_prefactura)  [ON DELETE RESTRICT]
-- cuenta_bancaria
--     -> banco(id_banco) por (id_banco)  [ON UPDATE CASCADE ON DELETE RESTRICT]
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_contable)  [ON DELETE SET NULL]
--     -> diario_contable(id_diario_contable) por (id_diario_contable)
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> moneda(id_moneda) por (id_moneda)  [ON DELETE RESTRICT]
--     -> tercero(id_tercero) por (id_tercero)  [ON UPDATE CASCADE ON DELETE RESTRICT]
--     <- conciliacion_bancaria, factura, movimiento_bancario, pago, transferencia_bancaria
-- cuenta_contable
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_padre)  [ON DELETE SET NULL]
--     -> plan_contable(id_plan_contable) por (id_plan_contable)  [ON DELETE RESTRICT]
--     <- cierre_cuenta, configuracion_contabilidad, cuenta_bancaria, cuenta_contable_defecto, cuenta_contable_item, cuenta_grupo_personalizado, cuenta_impuesto, cuenta_iva, factura_linea, item, libro_mayor, movimiento_contable, saldo_cuenta, cuenta_contable (auto-referencia)
-- cuenta_contable_defecto
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_contable)  [ON DELETE RESTRICT]
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
-- cuenta_contable_item
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_contable)
--     -> empresa(id_empresa) por (id_empresa)
--     -> item(id_item) por (id_item)
--     -> tipo_movimiento_contable_item(id_tipo_movimiento_contable) por (id_tipo_movimiento_contable)
-- cuenta_grupo_personalizado
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_contable)  [ON DELETE RESTRICT]
--     -> grupo_cuenta_personalizado(id_grupo_cuenta_personalizado) por (id_grupo_cuenta_personalizado)  [ON DELETE RESTRICT]
-- cuenta_impuesto
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_contable)  [ON DELETE RESTRICT]
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
-- cuenta_iva
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_contable)  [ON DELETE RESTRICT]
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
-- diario_contable
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     <- asiento_contable, configuracion_contabilidad, cuenta_bancaria
-- directorio_documento
--     -> directorio_documento(id_directorio_documento) por (id_directorio_padre)
--     -> empresa(id_empresa) por (id_empresa)
--     <- media, directorio_documento (auto-referencia)
-- documento_origen
--     -> asiento_contable(id_asiento_contable) por (id_asiento_contable)  [ON DELETE SET NULL]
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> tercero(id_tercero) por (id_tercero)  [ON DELETE SET NULL]
--     -> usuario(id_usuario) por (id_usuario_contabilizacion)  [ON DELETE SET NULL]
-- duracion_unidad_catalogo
--     <- item
-- empresa
--     -> formato_papel_catalogo(id_formato_papel) por (id_formato_papel)
--     -> moneda(id_moneda) por (id_moneda)  [ON DELETE RESTRICT]
--     -> pais(id_pais) por (id_pais)  [ON DELETE RESTRICT]
--     -> provincia(id_provincia) por (id_provincia)  [ON DELETE SET NULL]
--     <- almacen, asiento_contable, cambio_masivo_stock, categoria_gasto, categoria_item, centro_costo, cierre_contable, cierre_cuenta, conciliacion_bancaria, configuracion_contabilidad, contable_externo, cotizacion, cuenta_bancaria, cuenta_contable_defecto, cuenta_contable_item, cuenta_impuesto, cuenta_iva, diario_contable, directorio_documento, documento_origen, empresa_config, empresa_horario_apertura, empresa_identificacion, empresa_red_social, factura, gasto, gasto_secuencia, grupo_cuenta_personalizado, historial_conversion, impuestos, informe_contable, item, libro_mayor, media, movimiento_bancario, movimiento_cuenta, movimiento_inventario, nota_credito, pago, perfil, periodo_contable, plan_contable, prefactura, presupuesto, retencion, saldo_cuenta, sucursal, tercero, tipo_cambio, usuario
-- empresa_config
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE CASCADE]
-- empresa_horario_apertura
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE CASCADE]
--     -> usuario(id_usuario) por (created_by)
--     -> usuario(id_usuario) por (updated_by)
-- empresa_identificacion
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE CASCADE]
--     -> tipo_entidad_comercial(id_tipo_entidad) por (id_tipo_entidad)
--     -> usuario(id_usuario) por (created_by)
--     -> usuario(id_usuario) por (updated_by)
-- empresa_red_social
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE CASCADE]
--     -> social_network(id_red_social) por (id_red_social)  [ON DELETE RESTRICT]
--     -> usuario(id_usuario) por (created_by)
--     -> usuario(id_usuario) por (updated_by)
-- entidad
-- envio
--     -> tercero(id_tercero) por (id_tercero)
--     <- envio_detalle
-- envio_detalle
--     -> envio(id_envio) por (id_envio)
--     -> item(id_item) por (id_item)
--     -> item_lote_serie(id_lote_serie) por (id_lote_serie)
-- estado_archivo
-- estado_compra_item
--     <- item
-- estado_venta_item
--     <- item
-- factura
--     -> asiento_contable(id_asiento_contable) por (id_asiento_contable)  [ON DELETE SET NULL]
--     -> condicion_pago_catalogo(id_condicion_pago) por (id_condicion_pago)
--     -> cuenta_bancaria(id_cuenta_bancaria) por (id_cuenta_bancaria)
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> forma_pago_catalogo(id_forma_pago) por (id_forma_pago)
--     -> moneda(id_moneda) por (id_moneda)
--     -> tercero(id_tercero) por (id_tercero)  [ON DELETE RESTRICT]
--     <- factura_linea, nota_credito, pago_factura, prefactura, prefactura_factura, presupuesto
-- factura_linea
--     -> asiento_contable(id_asiento_contable) por (id_asiento_contable)
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_contable)  [ON DELETE SET NULL]
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_sugerida)
--     -> factura(id_factura) por (id_factura)  [ON DELETE RESTRICT]
-- forma_pago_catalogo
--     <- factura, tercero
-- formato_papel_catalogo
--     <- empresa
-- gasto
--     -> categoria_gasto(id_categoria_gasto) por (id_categoria_gasto)
--     -> empresa(id_empresa) por (id_empresa)
--     -> tercero(id_tercero) por (id_tercero)
--     -> usuario(id_usuario) por (created_by)
--     -> usuario(id_usuario) por (updated_by)
--     <- gasto_detalle
-- gasto_detalle
--     -> gasto(id_gasto) por (id_gasto)  [ON DELETE CASCADE]
--     -> impuestos(id) por (impuesto_id)
--     -> item(id_item) por (id_item)
-- gasto_secuencia
--     -> empresa(id_empresa) por (id_empresa)
-- grupo_cuenta_personalizado
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     <- cuenta_grupo_personalizado
-- historial_conversion
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> usuario(id_usuario) por (id_usuario_conversion)  [ON DELETE SET NULL]
-- impuestos
--     -> empresa(id_empresa) por (id_empresa)
--     <- gasto_detalle, item
-- incoterm_catalogo
-- informe_contable
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
-- instancia_config
-- inventario
--     -> almacen(id_almacen) por (id_almacen)
--     <- inventario_detalle
-- inventario_detalle
--     -> inventario(id_inventario) por (id_inventario)
--     -> item(id_item) por (id_item)
--     -> item_lote_serie(id_lote_serie) por (id_lote_serie)
-- item
--     -> almacen(id_almacen) por (id_almacen_defecto)
--     -> categoria_item(id_categoria_item) por (id_categoria_item)
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_compra)
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_compra_importacion)
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_compra_intracomunitaria)
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_venta)
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_venta_exportacion)
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_venta_intracomunitaria)
--     -> duracion_unidad_catalogo(id_duration_unit) por (id_duration_unit)
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE CASCADE]
--     -> estado_compra_item(id_estado_compra) por (id_estado_compra)
--     -> estado_venta_item(id_estado_venta) por (id_estado_venta)
--     -> impuestos(id) por (impuesto_id)  [ON DELETE SET NULL]
--     -> naturaleza_item_catalogo(id_naturaleza_item) por (id_naturaleza_item)
--     -> pais(id_pais) por (id_pais)  [ON UPDATE CASCADE ON DELETE SET NULL]
--     -> provincia(id_provincia) por (id_provincia)  [ON UPDATE CASCADE ON DELETE SET NULL]
--     -> tipo_comportamiento_item(id_tipo_comportamiento) por (id_tipo_comportamiento)
--     -> tipo_control_caducidad_item(id_tipo_control_caducidad) por (id_tipo_control_caducidad)
--     -> tipo_control_inventario_item(id_tipo_control_inventario) por (id_tipo_control_inventario)
--     -> tipo_item_catalogo(id_tipo_item) por (id_tipo_item)
--     -> unidad_medida(id_unidad) por (id_unidad_longitud)  [ON UPDATE CASCADE ON DELETE RESTRICT]
--     -> unidad_medida(id_unidad) por (id_unidad_medida)  [ON UPDATE CASCADE ON DELETE RESTRICT]
--     -> unidad_medida(id_unidad) por (id_unidad_peso)  [ON UPDATE CASCADE ON DELETE RESTRICT]
--     -> unidad_medida(id_unidad) por (id_unidad_superficie)  [ON UPDATE CASCADE ON DELETE RESTRICT]
--     -> unidad_medida(id_unidad) por (id_unidad_volumen)  [ON UPDATE CASCADE ON DELETE RESTRICT]
--     <- cambio_masivo_stock_detalle, cuenta_contable_item, envio_detalle, gasto_detalle, inventario_detalle, item_etiqueta_categoria_det, item_lote_serie, movimiento_inventario, recepcion_detalle, stock_item_almacen, transferencia_stock_detalle
-- item_etiqueta_categoria
--     -> tipo_item_catalogo(id_tipo_item) por (id_tipo_item)
--     <- item_etiqueta_categoria_det
-- item_etiqueta_categoria_det
--     -> item(id_item) por (id_item)
--     -> item_etiqueta_categoria(id_etiqueta_categoria) por (id_etiqueta_categoria)
-- item_lote_serie
--     -> almacen(id_almacen) por (id_almacen)
--     -> item(id_item) por (id_item)
--     <- envio_detalle, inventario_detalle, movimiento_inventario, recepcion_detalle, transferencia_stock_detalle
-- libro_mayor
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_contable)  [ON DELETE RESTRICT]
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> periodo_contable(id_periodo_contable) por (id_periodo_contable)  [ON DELETE RESTRICT]
-- media
--     -> directorio_documento(id_directorio_documento) por (id_directorio_documento)
--     -> empresa(id_empresa) por (id_empresa)
-- menu_item
--     -> menu_item(id_item) por (parent_id)  [ON DELETE CASCADE]
--     -> menu_seccion(id_seccion) por (id_seccion)  [ON DELETE CASCADE]
--     <- perfil_menu_permiso, menu_item (auto-referencia)
-- menu_seccion
--     <- menu_item
-- miembros
--     -> tipos_miembro(id) por (tipo_miembro_id)
-- modelo_plan_contable
--     -> pais(id_pais) por (id_pais)
--     <- plan_contable
-- moneda
--     <- configuracion_contabilidad, cuenta_bancaria, empresa, factura, pago, tipo_cambio
-- movimiento_bancario
--     -> asiento_contable(id_asiento_contable) por (id_asiento_contable)  [ON DELETE SET NULL]
--     -> conciliacion_bancaria(id_conciliacion_bancaria) por (id_conciliacion_bancaria)  [ON DELETE SET NULL]
--     -> cuenta_bancaria(id_cuenta_bancaria) por (id_cuenta_bancaria)  [ON DELETE RESTRICT]
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> movimiento_bancario(id_movimiento_bancario) por (id_movimiento_reversado)
--     <- movimiento_bancario (auto-referencia)
-- movimiento_centro_costo
--     -> centro_costo(id_centro_costo) por (id_centro_costo)  [ON DELETE RESTRICT]
--     -> movimiento_contable(id_movimiento_contable) por (id_movimiento_contable)  [ON DELETE RESTRICT]
-- movimiento_contable
--     -> asiento_contable(id_asiento_contable) por (id_asiento_contable)  [ON DELETE RESTRICT]
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_contable)  [ON DELETE RESTRICT]
--     <- movimiento_centro_costo
-- movimiento_cuenta
--     -> empresa(id_empresa) por (id_empresa)
-- movimiento_inventario
--     -> almacen(id_almacen) por (id_almacen)
--     -> almacen(id_almacen) por (id_almacen_destino)
--     -> asiento_contable(id_asiento_contable) por (id_asiento_contable)  [ON DELETE SET NULL]
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> item(id_item) por (id_item)  [ON UPDATE CASCADE ON DELETE RESTRICT]
--     -> item_lote_serie(id_lote_serie) por (id_lote_serie)
-- naturaleza_item_catalogo
--     <- item
-- nota_credito
--     -> asiento_contable(id_asiento_contable) por (id_asiento_contable)  [ON DELETE SET NULL]
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> factura(id_factura) por (id_factura)  [ON DELETE RESTRICT]
--     -> tercero(id_tercero) por (id_tercero)  [ON DELETE RESTRICT]
--     <- nota_credito_linea
-- nota_credito_linea
--     -> nota_credito(id_nota_credito) por (id_nota_credito)  [ON DELETE RESTRICT]
-- pago
--     -> asiento_contable(id_asiento_contable) por (id_asiento_contable)  [ON DELETE SET NULL]
--     -> cuenta_bancaria(id_cuenta_bancaria) por (id_cuenta_bancaria)  [ON DELETE SET NULL]
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> moneda(id_moneda) por (id_moneda)  [ON DELETE RESTRICT]
--     -> tercero(id_tercero) por (id_tercero)  [ON DELETE RESTRICT]
--     <- pago_factura
-- pago_factura
--     -> factura(id_factura) por (id_factura)  [ON DELETE RESTRICT]
--     -> pago(id_pago) por (id_pago)  [ON DELETE RESTRICT]
-- pais
--     <- contable_externo, empresa, item, modelo_plan_contable, provincia, tercero, titular_cuenta, usuario
-- perfil
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     <- perfil_menu_permiso, usuario
-- perfil_menu_permiso
--     -> menu_item(id_item) por (id_item)
--     -> perfil(id_perfil) por (id_perfil)
-- periodo_contable
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> usuario(id_usuario) por (id_usuario_cierre)  [ON DELETE SET NULL]
--     <- cierre_contable, cierre_cuenta, conciliacion_bancaria, libro_mayor, saldo_cuenta
-- plan_contable
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> modelo_plan_contable(id_modelo_plan_contable) por (id_modelo_plan_contable)  [ON DELETE SET NULL]
--     <- cuenta_contable
-- prefactura
--     -> cotizacion(id_cotizacion) por (id_cotizacion)  [ON DELETE RESTRICT]
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> factura(id_factura) por (id_factura)  [ON DELETE SET NULL]
--     -> tercero(id_tercero) por (id_tercero)  [ON DELETE RESTRICT]
--     -> usuario(id_usuario) por (id_usuario_aprobacion)  [ON DELETE SET NULL]
--     -> usuario(id_usuario) por (id_usuario_creacion)  [ON DELETE SET NULL]
--     <- cotizacion_prefactura, prefactura_factura, prefactura_linea
-- prefactura_factura
--     -> factura(id_factura) por (id_factura)  [ON DELETE RESTRICT]
--     -> prefactura(id_prefactura) por (id_prefactura)  [ON DELETE RESTRICT]
-- prefactura_linea
--     -> cotizacion_linea(id_cotizacion_linea) por (id_cotizacion_linea)  [ON DELETE RESTRICT]
--     -> prefactura(id_prefactura) por (id_prefactura)  [ON DELETE RESTRICT]
-- presupuesto
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> factura(id_factura) por (id_factura)  [ON DELETE SET NULL]
--     -> tercero(id_tercero) por (id_tercero)  [ON DELETE RESTRICT]
--     <- presupuesto_linea
-- presupuesto_linea
--     -> presupuesto(id_presupuesto) por (id_presupuesto)  [ON DELETE RESTRICT]
-- provincia
--     -> pais(id_pais) por (id_pais)  [ON DELETE RESTRICT]
--     <- almacen, ciudad, contable_externo, contacto_direccion, empresa, item, usuario
-- recepcion
--     -> tercero(id_tercero) por (id_tercero)
--     <- recepcion_detalle
-- recepcion_detalle
--     -> almacen(id_almacen) por (id_almacen)
--     -> item(id_item) por (id_item)
--     -> item_lote_serie(id_lote_serie) por (id_lote_serie)
--     -> recepcion(id_recepcion) por (id_recepcion)
-- retencion
--     -> asiento_contable(id_asiento_contable) por (id_asiento_contable)  [ON DELETE SET NULL]
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> tercero(id_tercero) por (id_tercero)  [ON DELETE RESTRICT]
-- rol_socio
--     <- socio
-- saldo_cuenta
--     -> cuenta_contable(id_cuenta_contable) por (id_cuenta_contable)  [ON DELETE RESTRICT]
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> periodo_contable(id_periodo_contable) por (id_periodo_contable)  [ON DELETE RESTRICT]
-- secuencia_asiento
-- social_network
--     <- empresa_red_social
-- socio
--     -> rol_socio(id_rol_socio) por (id_rol_socio)
--     <- socio_tercero
-- socio_tercero
--     -> socio(id_socio) por (id_socio)  [ON DELETE CASCADE]
--     -> tercero(id_tercero) por (id_tercero)
-- stock_item_almacen
--     -> almacen(id_almacen) por (id_almacen)
--     -> almacen(id_empresa, id_almacen) por (id_empresa, id_almacen)
--     -> item(id_empresa, id_item) por (id_empresa, id_item)
--     -> item(id_item) por (id_item)
-- sucursal
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
-- tamano_empresa
--     <- tercero
-- tercero
--     -> condicion_pago_catalogo(id_condicion_pago) por (id_condicion_pago)
--     -> empresa(id_empresa) por (id_empresa)
--     -> forma_pago_catalogo(id_forma_pago) por (id_forma_pago)
--     -> pais(id_pais) por (id_pais)
--     -> tamano_empresa(id_tamano_empresa) por (id_tamano_empresa)
--     -> tercero(id_tercero) por (asignado_a)
--     -> tercero(id_tercero) por (sede_central)
--     -> tipo_entidad_comercial(id_tipo_entidad) por (id_tipo_entidad)  [ON UPDATE CASCADE ON DELETE SET NULL]
--     -> tipo_tercero_catalogo(id_tipo_tercero) por (id_tipo_tercero)
--     <- contacto_direccion, cotizacion, cuenta_bancaria, documento_origen, envio, factura, gasto, nota_credito, pago, prefactura, presupuesto, recepcion, retencion, socio_tercero, tercero (auto-referencia)
-- tipo_cambio
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> moneda(id_moneda) por (id_moneda_destino)  [ON DELETE RESTRICT]
--     -> moneda(id_moneda) por (id_moneda_origen)  [ON DELETE RESTRICT]
-- tipo_comportamiento_item
--     <- item
-- tipo_control_caducidad_item
--     <- item
-- tipo_control_inventario_item
--     <- item
-- tipo_entidad_comercial
--     <- empresa_identificacion, tercero
-- tipo_item_catalogo
--     <- item, item_etiqueta_categoria
-- tipo_movimiento_contable_item
--     <- cuenta_contable_item
-- tipo_tercero_catalogo
--     <- tercero
-- tipo_unidad_medida
--     <- unidad_medida
-- tipos_miembro
--     <- miembros
-- titular_cuenta
--     -> pais(id_pais) por (id_pais)
-- transferencia_bancaria
--     -> cuenta_bancaria(id_cuenta_bancaria) por (id_cuenta_destino)
--     -> cuenta_bancaria(id_cuenta_bancaria) por (id_cuenta_origen)
-- transferencia_stock
--     -> almacen(id_almacen) por (id_almacen_destino)
--     -> almacen(id_almacen) por (id_almacen_origen)
--     <- transferencia_stock_detalle
-- transferencia_stock_detalle
--     -> item(id_item) por (id_item)
--     -> item_lote_serie(id_lote_serie) por (id_lote_serie)
--     -> transferencia_stock(id_transferencia_stock) por (id_transferencia_stock)
-- unidad_medida
--     -> tipo_unidad_medida(id_tipo_unidad) por (id_tipo_unidad)
--     <- item
-- usuario
--     -> empresa(id_empresa) por (id_empresa)  [ON DELETE RESTRICT]
--     -> pais(id_pais) por (id_pais)  [ON DELETE SET NULL]
--     -> perfil(id_perfil) por (id_perfil)  [ON DELETE RESTRICT]
--     -> provincia(id_provincia) por (id_provincia)  [ON DELETE SET NULL]
--     -> usuario(id_usuario) por (id_supervisor)  [ON DELETE SET NULL]
--     -> usuario(id_usuario) por (id_validador_dias_libres)  [ON DELETE SET NULL]
--     -> usuario(id_usuario) por (id_validador_gastos)  [ON DELETE SET NULL]
--     <- asiento_contable, cierre_contable, cierre_cuenta, conciliacion_bancaria, contable_externo, cotizacion, documento_origen, empresa_horario_apertura, empresa_identificacion, empresa_red_social, gasto, historial_conversion, periodo_contable, prefactura, usuario (auto-referencia)

-- =============================================================================
-- 2. TIPOS ENUM
-- =============================================================================
CREATE TYPE public.estado_cuenta_enum AS ENUM ('abierta', 'cerrada');
CREATE TYPE public.tipo_cuenta_enum AS ENUM ('corriente', 'ahorros', 'caja', 'tarjeta_credito', 'otro');

-- =============================================================================
-- 3. SECUENCIAS
-- =============================================================================
CREATE SEQUENCE IF NOT EXISTS public.entidad_id_seq AS integer START WITH 1 INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 CACHE 1 NO CYCLE;
CREATE SEQUENCE IF NOT EXISTS public.impuestos_id_seq AS integer START WITH 1 INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 CACHE 1 NO CYCLE;
CREATE SEQUENCE IF NOT EXISTS public.miembros_id_seq AS integer START WITH 1 INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 CACHE 1 NO CYCLE;
CREATE SEQUENCE IF NOT EXISTS public.secuencia_asiento_id_seq AS integer START WITH 1 INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 CACHE 1 NO CYCLE;
CREATE SEQUENCE IF NOT EXISTS public.tipo_entidad_comercial_id_tipo_entidad_seq AS smallint START WITH 1 INCREMENT BY 1 MINVALUE 1 MAXVALUE 32767 CACHE 1 NO CYCLE;
CREATE SEQUENCE IF NOT EXISTS public.tipos_miembro_id_seq AS integer START WITH 1 INCREMENT BY 1 MINVALUE 1 MAXVALUE 2147483647 CACHE 1 NO CYCLE;

-- =============================================================================
-- 4. TABLAS
-- =============================================================================

-- -----------------------------------------------------------------------------
-- almacen
-- -----------------------------------------------------------------------------
CREATE TABLE public.almacen (
    id_almacen uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    almacen_ref character varying(100) NOT NULL,
    nombre character varying(150) NOT NULL,
    descripcion text,
    direccion text,
    codigo_postal character varying(20),
    poblacion character varying(200),
    id_pais uuid,
    telefono character varying(30),
    fax character varying(30),
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    id_provincia uuid,
    CONSTRAINT almacen_pkey PRIMARY KEY (id_almacen),
    CONSTRAINT uq_almacen_empresa_id UNIQUE (id_empresa, id_almacen),
    CONSTRAINT uq_almacen_empresa_ref UNIQUE (id_empresa, almacen_ref)
);

-- -----------------------------------------------------------------------------
-- asiento_contable
-- -----------------------------------------------------------------------------
CREATE TABLE public.asiento_contable (
    id_asiento_contable uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_diario_contable uuid NOT NULL,
    numero_asiento character varying(50) NOT NULL,
    fecha_asiento date NOT NULL,
    concepto text NOT NULL,
    referencia character varying(100),
    total_debe numeric(15,2) NOT NULL,
    total_haber numeric(15,2) NOT NULL,
    estado character varying(20) DEFAULT 'BORRADOR'::character varying,
    id_usuario_creacion uuid,
    id_usuario_aprobacion uuid,
    created_at timestamp without time zone DEFAULT now(),
    fecha_aprobacion timestamp without time zone,
    updated_at timestamp without time zone DEFAULT now(),
    reversed_entry_id uuid,
    fecha_exportacion timestamp without time zone,
    CONSTRAINT asiento_contable_pkey PRIMARY KEY (id_asiento_contable),
    CONSTRAINT asiento_contable_numero_unique UNIQUE (id_empresa, numero_asiento)
);

-- -----------------------------------------------------------------------------
-- banco
-- -----------------------------------------------------------------------------
CREATE TABLE public.banco (
    id_banco uuid DEFAULT gen_random_uuid() NOT NULL,
    nombre character varying(150) NOT NULL,
    codigo character varying(30),
    swift character varying(20),
    web character varying(200),
    estado boolean DEFAULT true NOT NULL,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT banco_pkey PRIMARY KEY (id_banco)
);

-- -----------------------------------------------------------------------------
-- cambio_masivo_stock
-- -----------------------------------------------------------------------------
CREATE TABLE public.cambio_masivo_stock (
    id_cambio_masivo_stock uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_almacen uuid NOT NULL,
    id_origen uuid NOT NULL,
    fecha_movimiento date NOT NULL,
    referencia character varying(100),
    concepto text,
    estado_operacion character varying(30) DEFAULT 'COMPLETADA'::character varying NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT cambio_masivo_stock_pkey PRIMARY KEY (id_cambio_masivo_stock),
    CONSTRAINT uq_cambio_masivo_stock_empresa_origen UNIQUE (id_empresa, id_origen)
);

-- -----------------------------------------------------------------------------
-- cambio_masivo_stock_detalle
-- -----------------------------------------------------------------------------
CREATE TABLE public.cambio_masivo_stock_detalle (
    id_cambio_masivo_stock_detalle uuid DEFAULT gen_random_uuid() NOT NULL,
    id_cambio_masivo_stock uuid NOT NULL,
    id_item uuid NOT NULL,
    tipo_ajuste character varying(20) NOT NULL,
    cantidad numeric(12,2) NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT cambio_masivo_stock_detalle_pkey PRIMARY KEY (id_cambio_masivo_stock_detalle),
    CONSTRAINT uq_cambio_masivo_stock_detalle_cabecera_item UNIQUE (id_cambio_masivo_stock, id_item),
    CONSTRAINT ck_cambio_masivo_stock_detalle_cantidad_positiva CHECK ((cantidad > (0)::numeric)),
    CONSTRAINT ck_cambio_masivo_stock_detalle_tipo_ajuste CHECK (((tipo_ajuste)::text = ANY ((ARRAY['POSITIVO'::character varying, 'NEGATIVO'::character varying])::text[])))
);

-- -----------------------------------------------------------------------------
-- categoria_gasto
-- -----------------------------------------------------------------------------
CREATE TABLE public.categoria_gasto (
    id_categoria_gasto uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    codigo character varying(20) NOT NULL,
    nombre character varying(100) NOT NULL,
    descripcion text,
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT categoria_gasto_pkey PRIMARY KEY (id_categoria_gasto),
    CONSTRAINT categoria_gasto_empresa_codigo_unique UNIQUE (id_empresa, codigo),
    CONSTRAINT categoria_gasto_empresa_nombre_unique UNIQUE (id_empresa, nombre)
);

-- -----------------------------------------------------------------------------
-- categoria_item
-- -----------------------------------------------------------------------------
CREATE TABLE public.categoria_item (
    id_categoria_item uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    codigo character varying(50),
    nombre character varying(100) NOT NULL,
    descripcion text,
    id_categoria_padre uuid,
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    created_by uuid,
    updated_by uuid,
    CONSTRAINT categoria_item_pkey PRIMARY KEY (id_categoria_item),
    CONSTRAINT uq_categoria_item_empresa_nombre UNIQUE (id_empresa, nombre)
);

-- -----------------------------------------------------------------------------
-- centro_costo
-- -----------------------------------------------------------------------------
CREATE TABLE public.centro_costo (
    id_centro_costo uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    codigo character varying(20) NOT NULL,
    nombre character varying(100) NOT NULL,
    descripcion text,
    estado boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT centro_costo_pkey PRIMARY KEY (id_centro_costo),
    CONSTRAINT centro_costo_codigo_unique UNIQUE (id_empresa, codigo)
);

-- -----------------------------------------------------------------------------
-- cierre_contable
-- -----------------------------------------------------------------------------
CREATE TABLE public.cierre_contable (
    id_cierre_contable uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_periodo_contable uuid NOT NULL,
    tipo_cierre character varying(20) NOT NULL,
    fecha_cierre timestamp without time zone DEFAULT now(),
    id_usuario_cierre uuid NOT NULL,
    observaciones text,
    estado character varying(20) DEFAULT 'PROCESANDO'::character varying,
    CONSTRAINT cierre_contable_pkey PRIMARY KEY (id_cierre_contable)
);

-- -----------------------------------------------------------------------------
-- cierre_cuenta
-- -----------------------------------------------------------------------------
CREATE TABLE public.cierre_cuenta (
    id_cierre_cuenta uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_periodo_contable uuid NOT NULL,
    id_cuenta_contable uuid NOT NULL,
    saldo_debe numeric(15,2) DEFAULT 0,
    saldo_haber numeric(15,2) DEFAULT 0,
    saldo_final numeric(15,2) DEFAULT 0,
    fecha_cierre timestamp without time zone DEFAULT now(),
    id_usuario_cierre uuid,
    CONSTRAINT cierre_cuenta_pkey PRIMARY KEY (id_cierre_cuenta),
    CONSTRAINT cierre_cuenta_unique UNIQUE (id_periodo_contable, id_cuenta_contable)
);

-- -----------------------------------------------------------------------------
-- ciudad
-- -----------------------------------------------------------------------------
CREATE TABLE public.ciudad (
    id_ciudad uuid DEFAULT gen_random_uuid() NOT NULL,
    id_provincia uuid NOT NULL,
    nombre character varying(100) NOT NULL,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT ciudad_pkey PRIMARY KEY (id_ciudad)
);

-- -----------------------------------------------------------------------------
-- conciliacion_bancaria
-- -----------------------------------------------------------------------------
CREATE TABLE public.conciliacion_bancaria (
    id_conciliacion_bancaria uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_cuenta_bancaria uuid NOT NULL,
    id_periodo_contable uuid NOT NULL,
    saldo_libro numeric(15,2) NOT NULL,
    saldo_banco numeric(15,2) NOT NULL,
    diferencia numeric(15,2) DEFAULT 0,
    estado character varying(20) DEFAULT 'PENDIENTE'::character varying,
    fecha_conciliacion date,
    id_usuario_conciliacion uuid,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT conciliacion_bancaria_pkey PRIMARY KEY (id_conciliacion_bancaria),
    CONSTRAINT conciliacion_bancaria_unique UNIQUE (id_cuenta_bancaria, id_periodo_contable)
);

-- -----------------------------------------------------------------------------
-- condicion_pago_catalogo
-- -----------------------------------------------------------------------------
CREATE TABLE public.condicion_pago_catalogo (
    id_condicion_pago uuid DEFAULT gen_random_uuid() NOT NULL,
    codigo character varying(32) NOT NULL,
    etiqueta character varying(100) NOT NULL,
    etiqueta_documento character varying(255),
    porcentaje_deposito numeric(5,2) DEFAULT 0,
    numero_dias integer DEFAULT 0,
    tipo_fin_mes character varying(20) DEFAULT 'ninguno'::character varying,
    decalaje_dias integer,
    orden integer DEFAULT 0,
    activo boolean DEFAULT true NOT NULL,
    id_empresa uuid NOT NULL,
    CONSTRAINT condicion_pago_catalogo_pkey PRIMARY KEY (id_condicion_pago)
);

-- -----------------------------------------------------------------------------
-- configuracion_contabilidad
-- -----------------------------------------------------------------------------
CREATE TABLE public.configuracion_contabilidad (
    id_configuracion_contabilidad uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_moneda_base uuid NOT NULL,
    formato_cuenta character varying(20) DEFAULT 'XXXX-XXXX-XXXX'::character varying,
    separador_cuenta character varying(5) DEFAULT '-'::character varying,
    longitud_nivel integer DEFAULT 4,
    usar_centavos boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    metodo_contable character varying(20) DEFAULT 'acumulacion'::character varying NOT NULL,
    desactivar_transacciones_directas boolean DEFAULT false NOT NULL,
    lista_combinada_subsidiaria boolean DEFAULT false NOT NULL,
    gestion_cero_final boolean DEFAULT false NOT NULL,
    longitud_cuentas_generales integer,
    longitud_subcuentas_terceros integer,
    periodo_por_defecto character varying(20) DEFAULT 'mes_anterior'::character varying NOT NULL,
    fecha_excluir_antes date,
    etiqueta_operacion_defecto character varying(40) DEFAULT 'tercero_apunte_desc'::character varying NOT NULL,
    deshabilitar_transferencia_ventas boolean DEFAULT false NOT NULL,
    deshabilitar_transferencia_compras boolean DEFAULT false NOT NULL,
    deshabilitar_informes_gastos boolean DEFAULT false NOT NULL,
    deshabilitar_activos_fijos boolean DEFAULT false NOT NULL,
    deshabilitar_descuentos boolean DEFAULT false NOT NULL,
    usar_fecha_fin_periodo_informe_gastos boolean DEFAULT false NOT NULL,
    solo_lineas_conciliadas_extracto boolean DEFAULT false NOT NULL,
    numeracion_modelo character varying(20) DEFAULT 'neon'::character varying NOT NULL,
    mascara_helium character varying(255),
    coincidencia_contable boolean DEFAULT false NOT NULL,
    iva_revertido_compras boolean DEFAULT false NOT NULL,
    tab_libro_auxiliar_terceros boolean DEFAULT false NOT NULL,
    prefijo_exportacion character varying(50),
    formato_exportacion character varying(40) DEFAULT 'csv_configurable'::character varying NOT NULL,
    formato_archivo character varying(10) DEFAULT 'csv'::character varying NOT NULL,
    separador_columnas character varying(5) DEFAULT ','::character varying NOT NULL,
    tipo_retorno_carro character varying(10) DEFAULT 'unix'::character varying NOT NULL,
    formato_fecha_exportacion character varying(20) DEFAULT '%Y-%m-%d'::character varying NOT NULL,
    id_cuenta_resultado_ganancia uuid,
    id_cuenta_resultado_perdida uuid,
    id_diario_cierre uuid,
    grupos_cuenta_balance text,
    grupos_cuenta_resultado text,
    CONSTRAINT configuracion_contabilidad_pkey PRIMARY KEY (id_configuracion_contabilidad),
    CONSTRAINT configuracion_contabilidad_id_empresa_unique UNIQUE (id_empresa),
    CONSTRAINT configuracion_contabilidad_metodo_contable_chk CHECK (((metodo_contable)::text = ANY ((ARRAY['acumulacion'::character varying, 'caja'::character varying])::text[]))),
    CONSTRAINT configuracion_contabilidad_numeracion_modelo_chk CHECK (((numeracion_modelo)::text = ANY ((ARRAY['neon'::character varying, 'argon'::character varying, 'helium'::character varying])::text[])))
);

-- -----------------------------------------------------------------------------
-- contable_externo
-- -----------------------------------------------------------------------------
CREATE TABLE public.contable_externo (
    id_contable uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    razon_social character varying(150) NOT NULL,
    direccion character varying(255),
    codigo_postal character varying(20),
    poblacion character varying(100),
    id_pais uuid,
    id_provincia uuid,
    telefono character varying(20),
    fax character varying(20),
    correo character varying(128),
    web character varying(255),
    codigo_contable character varying(50),
    nota text,
    created_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_by uuid,
    updated_at timestamp without time zone,
    CONSTRAINT contable_externo_pkey PRIMARY KEY (id_contable)
);

-- -----------------------------------------------------------------------------
-- contacto_direccion
-- -----------------------------------------------------------------------------
CREATE TABLE public.contacto_direccion (
    id_contacto uuid DEFAULT gen_random_uuid() NOT NULL,
    id_tercero uuid NOT NULL,
    apellidos_etiqueta character varying(150) NOT NULL,
    nombre character varying(150),
    titulo_cortesia character varying(50),
    puesto_trabajo character varying(150),
    direccion text,
    codigo_postal character varying(20),
    poblacion character varying(150),
    id_pais uuid,
    telefono_trabajo character varying(50),
    telefono_particular character varying(50),
    movil character varying(50),
    fax character varying(50),
    correo character varying(150),
    visibilidad character varying(50) DEFAULT 'Compartido'::character varying,
    fecha_nacimiento date,
    alerta_cumpleanos boolean DEFAULT false,
    estado boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone,
    id_provincia uuid,
    creado_por uuid,
    modificado_por uuid,
    CONSTRAINT contacto_direccion_pkey PRIMARY KEY (id_contacto)
);

-- -----------------------------------------------------------------------------
-- cotizacion
-- -----------------------------------------------------------------------------
CREATE TABLE public.cotizacion (
    id_cotizacion uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    numero_cotizacion character varying(50) NOT NULL,
    id_tercero uuid NOT NULL,
    fecha_cotizacion date NOT NULL,
    fecha_vencimiento date,
    subtotal numeric(15,2) NOT NULL,
    total_impuestos numeric(15,2) DEFAULT 0,
    total_descuentos numeric(15,2) DEFAULT 0,
    total_cotizacion numeric(15,2) NOT NULL,
    estado character varying(20) DEFAULT 'BORRADOR'::character varying,
    observaciones text,
    id_usuario_creacion uuid,
    id_usuario_aprobacion uuid,
    fecha_aprobacion timestamp without time zone,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT cotizacion_pkey PRIMARY KEY (id_cotizacion),
    CONSTRAINT cotizacion_numero_unique UNIQUE (id_empresa, numero_cotizacion)
);

-- -----------------------------------------------------------------------------
-- cotizacion_linea
-- -----------------------------------------------------------------------------
CREATE TABLE public.cotizacion_linea (
    id_cotizacion_linea uuid DEFAULT gen_random_uuid() NOT NULL,
    id_cotizacion uuid NOT NULL,
    id_item uuid,
    descripcion character varying(500) NOT NULL,
    cantidad numeric(10,3) NOT NULL,
    precio_unitario numeric(15,2) NOT NULL,
    descuento_porcentaje numeric(5,2) DEFAULT 0,
    descuento_valor numeric(15,2) DEFAULT 0,
    subtotal numeric(15,2) NOT NULL,
    orden integer NOT NULL,
    created_at timestamp without time zone DEFAULT now(),
    CONSTRAINT cotizacion_linea_pkey PRIMARY KEY (id_cotizacion_linea)
);

-- -----------------------------------------------------------------------------
-- cotizacion_prefactura
-- -----------------------------------------------------------------------------
CREATE TABLE public.cotizacion_prefactura (
    id_cotizacion_prefactura uuid DEFAULT gen_random_uuid() NOT NULL,
    id_cotizacion uuid NOT NULL,
    id_prefactura uuid NOT NULL,
    porcentaje_utilizado numeric(5,2) DEFAULT 100,
    created_at timestamp without time zone DEFAULT now(),
    CONSTRAINT cotizacion_prefactura_pkey PRIMARY KEY (id_cotizacion_prefactura),
    CONSTRAINT cotizacion_prefactura_unique UNIQUE (id_cotizacion, id_prefactura)
);

-- -----------------------------------------------------------------------------
-- cuenta_bancaria
-- -----------------------------------------------------------------------------
CREATE TABLE public.cuenta_bancaria (
    id_cuenta_bancaria uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_banco uuid NOT NULL,
    numero_cuenta character varying(50) NOT NULL,
    tipo_cuenta character varying(20) NOT NULL,
    id_moneda uuid NOT NULL,
    id_cuenta_contable uuid,
    saldo_inicial numeric(15,2) DEFAULT 0,
    saldo_actual numeric(15,2) DEFAULT 0,
    estado boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    created_by uuid,
    updated_by uuid,
    id_tercero uuid,
    referencia character varying(50),
    etiqueta_cuenta character varying(255),
    estado_cuenta character varying(20) DEFAULT 'abierta'::character varying,
    id_pais uuid,
    id_provincia uuid,
    direccion_banco text,
    web character varying(500),
    comentario text,
    comentario_html text,
    fecha_saldo_inicial date,
    saldo_minimo_autorizado numeric(15,2) DEFAULT 0,
    saldo_minimo_deseado numeric(15,2) DEFAULT 0,
    iban character varying(50),
    bic_swift character varying(20),
    codigo_contable character varying(50),
    id_diario_contable uuid,
    CONSTRAINT cuenta_bancaria_pkey PRIMARY KEY (id_cuenta_bancaria),
    CONSTRAINT cuenta_bancaria_unique UNIQUE (id_empresa, id_banco, numero_cuenta)
);

-- -----------------------------------------------------------------------------
-- cuenta_contable
-- -----------------------------------------------------------------------------
CREATE TABLE public.cuenta_contable (
    id_cuenta_contable uuid DEFAULT gen_random_uuid() NOT NULL,
    id_plan_contable uuid NOT NULL,
    codigo character varying(50) NOT NULL,
    nombre character varying(200) NOT NULL,
    descripcion text,
    tipo_cuenta character varying(50) NOT NULL,
    nivel integer DEFAULT 1 NOT NULL,
    id_cuenta_padre uuid,
    permite_movimientos boolean DEFAULT true,
    estado boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT cuenta_contable_pkey PRIMARY KEY (id_cuenta_contable),
    CONSTRAINT cuenta_contable_codigo_unique UNIQUE (id_plan_contable, codigo)
);

-- -----------------------------------------------------------------------------
-- cuenta_contable_defecto
-- -----------------------------------------------------------------------------
CREATE TABLE public.cuenta_contable_defecto (
    id_cuenta_contable_defecto uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    tipo_operacion character varying(50) NOT NULL,
    id_cuenta_contable uuid NOT NULL,
    descripcion text,
    estado boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT cuenta_contable_defecto_pkey PRIMARY KEY (id_cuenta_contable_defecto),
    CONSTRAINT cuenta_contable_defecto_unique UNIQUE (id_empresa, tipo_operacion)
);

-- -----------------------------------------------------------------------------
-- cuenta_contable_item
-- -----------------------------------------------------------------------------
CREATE TABLE public.cuenta_contable_item (
    id_cuenta_contable_item uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_cuenta_contable uuid NOT NULL,
    estado boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    id_item uuid,
    id_tipo_movimiento_contable uuid,
    created_by uuid,
    updated_by uuid,
    CONSTRAINT cuenta_contable_item_pkey PRIMARY KEY (id_cuenta_contable_item),
    CONSTRAINT uq_cuenta_contable_item UNIQUE (id_item, id_empresa, id_tipo_movimiento_contable)
);

-- -----------------------------------------------------------------------------
-- cuenta_grupo_personalizado
-- -----------------------------------------------------------------------------
CREATE TABLE public.cuenta_grupo_personalizado (
    id_cuenta_grupo_personalizado uuid DEFAULT gen_random_uuid() NOT NULL,
    id_grupo_cuenta_personalizado uuid NOT NULL,
    id_cuenta_contable uuid NOT NULL,
    created_at timestamp without time zone DEFAULT now(),
    CONSTRAINT cuenta_grupo_personalizado_pkey PRIMARY KEY (id_cuenta_grupo_personalizado),
    CONSTRAINT cuenta_grupo_personalizado_unique UNIQUE (id_grupo_cuenta_personalizado, id_cuenta_contable)
);

-- -----------------------------------------------------------------------------
-- cuenta_impuesto
-- -----------------------------------------------------------------------------
CREATE TABLE public.cuenta_impuesto (
    id_cuenta_impuesto uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    tipo_impuesto character varying(50) NOT NULL,
    porcentaje numeric(5,2) NOT NULL,
    id_cuenta_contable uuid NOT NULL,
    estado boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT cuenta_impuesto_pkey PRIMARY KEY (id_cuenta_impuesto),
    CONSTRAINT cuenta_impuesto_unique UNIQUE (id_empresa, tipo_impuesto, porcentaje)
);

-- -----------------------------------------------------------------------------
-- cuenta_iva
-- -----------------------------------------------------------------------------
CREATE TABLE public.cuenta_iva (
    id_cuenta_iva uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    tipo_iva character varying(50) NOT NULL,
    porcentaje numeric(5,2) NOT NULL,
    id_cuenta_contable uuid NOT NULL,
    estado boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT cuenta_iva_pkey PRIMARY KEY (id_cuenta_iva),
    CONSTRAINT cuenta_iva_unique UNIQUE (id_empresa, tipo_iva, porcentaje)
);

-- -----------------------------------------------------------------------------
-- diario_contable
-- -----------------------------------------------------------------------------
CREATE TABLE public.diario_contable (
    id_diario_contable uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    codigo character varying(20) NOT NULL,
    nombre character varying(100) NOT NULL,
    descripcion text,
    tipo_diario character varying(50) NOT NULL,
    estado boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT diario_contable_pkey PRIMARY KEY (id_diario_contable),
    CONSTRAINT diario_contable_codigo_unique UNIQUE (id_empresa, codigo)
);

-- -----------------------------------------------------------------------------
-- directorio_documento
-- -----------------------------------------------------------------------------
CREATE TABLE public.directorio_documento (
    id_directorio_documento uuid DEFAULT gen_random_uuid() NOT NULL,
    nombre character varying(150) NOT NULL,
    descripcion text,
    id_directorio_padre uuid,
    modulo character varying(50),
    orden integer DEFAULT 0,
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone,
    created_by uuid,
    updated_by uuid,
    id_empresa uuid,
    tipo_directorio character varying(20) DEFAULT 'MANUAL'::character varying,
    CONSTRAINT directorio_documento_pkey PRIMARY KEY (id_directorio_documento),
    CONSTRAINT uq_directorio_nombre_empresa UNIQUE (nombre, id_empresa)
);

-- -----------------------------------------------------------------------------
-- documento_origen
-- -----------------------------------------------------------------------------
CREATE TABLE public.documento_origen (
    id_documento_origen uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    tipo_documento character varying(50) NOT NULL,
    numero_documento character varying(100) NOT NULL,
    fecha_documento date NOT NULL,
    id_tercero uuid,
    valor_total numeric(15,2) NOT NULL,
    estado_contabilizacion character varying(20) DEFAULT 'PENDIENTE'::character varying,
    id_asiento_contable uuid,
    fecha_contabilizacion timestamp without time zone,
    id_usuario_contabilizacion uuid,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT documento_origen_pkey PRIMARY KEY (id_documento_origen),
    CONSTRAINT documento_origen_unique UNIQUE (id_empresa, tipo_documento, numero_documento)
);

-- -----------------------------------------------------------------------------
-- duracion_unidad_catalogo
-- -----------------------------------------------------------------------------
CREATE TABLE public.duracion_unidad_catalogo (
    id_duration_unit uuid DEFAULT gen_random_uuid() NOT NULL,
    codigo character varying(50) NOT NULL,
    nombre character varying(100) NOT NULL,
    descripcion text,
    orden integer,
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    created_by uuid,
    updated_by uuid,
    CONSTRAINT duracion_unidad_catalogo_pkey PRIMARY KEY (id_duration_unit),
    CONSTRAINT uq_duracion_unidad_catalogo_codigo UNIQUE (codigo),
    CONSTRAINT uq_duracion_unidad_catalogo_nombre UNIQUE (nombre)
);

-- -----------------------------------------------------------------------------
-- empresa
-- -----------------------------------------------------------------------------
CREATE TABLE public.empresa (
    id_empresa uuid DEFAULT gen_random_uuid() NOT NULL,
    nombre character varying(100) NOT NULL,
    ruc character varying(13) NOT NULL,
    direccion character varying(255),
    telefono character varying(20),
    email character varying(128),
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    id_moneda uuid,
    id_pais uuid,
    codigo_postal character varying(20),
    poblacion character varying(100),
    movil character varying(20),
    fax character varying(20),
    web character varying(255),
    logo bytea,
    logotipo_cuadrado bytea,
    nota text,
    sujeto_iva boolean DEFAULT true NOT NULL,
    id_provincia uuid,
    fiscal_year_start_month smallint DEFAULT 1 NOT NULL,
    fiscal_year_start_day smallint DEFAULT 1 NOT NULL,
    created_by uuid,
    updated_by uuid,
    decimales_precio smallint DEFAULT 2 NOT NULL,
    decimales_cantidad smallint DEFAULT 2 NOT NULL,
    decimales_total smallint DEFAULT 2 NOT NULL,
    pdf_mostrar_ruc boolean DEFAULT true NOT NULL,
    pdf_pie_texto text,
    id_formato_papel uuid,
    CONSTRAINT empresa_pkey PRIMARY KEY (id_empresa),
    CONSTRAINT empresa_ruc_key UNIQUE (ruc),
    CONSTRAINT empresa_decimales_cantidad_check CHECK (((decimales_cantidad >= 0) AND (decimales_cantidad <= 6))),
    CONSTRAINT empresa_decimales_precio_check CHECK (((decimales_precio >= 0) AND (decimales_precio <= 6))),
    CONSTRAINT empresa_decimales_total_check CHECK (((decimales_total >= 0) AND (decimales_total <= 6))),
    CONSTRAINT empresa_fiscal_year_start_day_check CHECK (((fiscal_year_start_day >= 1) AND (fiscal_year_start_day <= 31))),
    CONSTRAINT empresa_fiscal_year_start_month_check CHECK (((fiscal_year_start_month >= 1) AND (fiscal_year_start_month <= 12)))
);

-- -----------------------------------------------------------------------------
-- empresa_config
-- -----------------------------------------------------------------------------
CREATE TABLE public.empresa_config (
    id_empresa uuid NOT NULL,
    paneles jsonb DEFAULT '[]'::jsonb NOT NULL,
    alertas jsonb DEFAULT '{}'::jsonb NOT NULL,
    emails jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_by uuid,
    CONSTRAINT empresa_config_pkey PRIMARY KEY (id_empresa)
);

-- -----------------------------------------------------------------------------
-- empresa_horario_apertura
-- -----------------------------------------------------------------------------
CREATE TABLE public.empresa_horario_apertura (
    id_horario uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    dia smallint NOT NULL,
    valor character varying(50),
    created_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_by uuid,
    updated_at timestamp without time zone,
    CONSTRAINT empresa_horario_apertura_pkey PRIMARY KEY (id_horario),
    CONSTRAINT uq_empresa_dia UNIQUE (id_empresa, dia),
    CONSTRAINT empresa_horario_apertura_dia_check CHECK (((dia >= 1) AND (dia <= 7)))
);

-- -----------------------------------------------------------------------------
-- empresa_identificacion
-- -----------------------------------------------------------------------------
CREATE TABLE public.empresa_identificacion (
    id_identificacion uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    administradores character varying(255),
    delegado_datos character varying(255),
    capital numeric(14,2),
    id_tipo_entidad smallint,
    objeto_empresa text,
    cif_intra character varying(64),
    id_profesional1 character varying(100),
    id_profesional2 character varying(100),
    id_profesional3 character varying(100),
    id_profesional4 character varying(100),
    id_profesional5 character varying(100),
    id_profesional6 character varying(100),
    id_profesional7 character varying(100),
    id_profesional8 character varying(100),
    id_profesional9 character varying(100),
    id_profesional10 character varying(100),
    created_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_by uuid,
    updated_at timestamp without time zone,
    CONSTRAINT empresa_identificacion_pkey PRIMARY KEY (id_identificacion)
);

-- -----------------------------------------------------------------------------
-- empresa_red_social
-- -----------------------------------------------------------------------------
CREATE TABLE public.empresa_red_social (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_red_social uuid NOT NULL,
    identificador character varying(100),
    url character varying(255),
    es_principal boolean DEFAULT false NOT NULL,
    created_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_by uuid,
    updated_at timestamp without time zone,
    CONSTRAINT empresa_red_social_pkey PRIMARY KEY (id)
);

-- -----------------------------------------------------------------------------
-- entidad
-- -----------------------------------------------------------------------------
CREATE TABLE public.entidad (
    id integer DEFAULT nextval('entidad_id_seq'::regclass) NOT NULL,
    nombre character varying(120) NOT NULL,
    CONSTRAINT entidad_pkey PRIMARY KEY (id)
);

-- -----------------------------------------------------------------------------
-- envio
-- -----------------------------------------------------------------------------
CREATE TABLE public.envio (
    id_envio uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    envio_ref character varying(100) NOT NULL,
    id_tercero uuid NOT NULL,
    ref_cliente character varying(100),
    poblacion character varying(200),
    fecha_prevista_entrega date,
    fecha_envio date,
    metodo_envio character varying(100),
    numero_seguimiento character varying(100),
    estado_envio character varying(30) DEFAULT 'BORRADOR'::character varying NOT NULL,
    facturado boolean DEFAULT false NOT NULL,
    modulo_origen character varying(50),
    id_origen uuid,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    CONSTRAINT envio_pkey PRIMARY KEY (id_envio)
);

-- -----------------------------------------------------------------------------
-- envio_detalle
-- -----------------------------------------------------------------------------
CREATE TABLE public.envio_detalle (
    id_envio_detalle uuid DEFAULT gen_random_uuid() NOT NULL,
    id_envio uuid NOT NULL,
    id_item uuid NOT NULL,
    id_lote_serie uuid,
    cantidad numeric(12,2) NOT NULL,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    CONSTRAINT envio_detalle_pkey PRIMARY KEY (id_envio_detalle)
);

-- -----------------------------------------------------------------------------
-- estado_archivo
-- -----------------------------------------------------------------------------
CREATE TABLE public.estado_archivo (
    id_estado_archivo uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    nombre character varying(100) NOT NULL,
    codigo character varying(50) NOT NULL,
    orden integer DEFAULT 0,
    estado boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT estado_archivo_pkey PRIMARY KEY (id_estado_archivo)
);

-- -----------------------------------------------------------------------------
-- estado_compra_item
-- -----------------------------------------------------------------------------
CREATE TABLE public.estado_compra_item (
    id_estado_compra uuid DEFAULT gen_random_uuid() NOT NULL,
    codigo character varying(50) NOT NULL,
    nombre character varying(100) NOT NULL,
    descripcion text,
    orden integer,
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    created_by uuid,
    updated_by uuid,
    CONSTRAINT estado_compra_item_pkey PRIMARY KEY (id_estado_compra),
    CONSTRAINT uq_estado_compra_item_codigo UNIQUE (codigo),
    CONSTRAINT uq_estado_compra_item_nombre UNIQUE (nombre)
);

-- -----------------------------------------------------------------------------
-- estado_venta_item
-- -----------------------------------------------------------------------------
CREATE TABLE public.estado_venta_item (
    id_estado_venta uuid DEFAULT gen_random_uuid() NOT NULL,
    codigo character varying(50) NOT NULL,
    nombre character varying(100) NOT NULL,
    descripcion text,
    orden integer,
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    created_by uuid,
    updated_by uuid,
    CONSTRAINT estado_venta_item_pkey PRIMARY KEY (id_estado_venta),
    CONSTRAINT uq_estado_venta_item_codigo UNIQUE (codigo),
    CONSTRAINT uq_estado_venta_item_nombre UNIQUE (nombre)
);

-- -----------------------------------------------------------------------------
-- factura
-- -----------------------------------------------------------------------------
CREATE TABLE public.factura (
    id_factura uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    numero_factura character varying(50),
    tipo_factura character varying(20) DEFAULT 'estandar'::character varying NOT NULL,
    id_tercero uuid NOT NULL,
    fecha_factura date NOT NULL,
    fecha_vencimiento date,
    subtotal numeric(15,2),
    total_impuestos numeric(15,2) DEFAULT 0,
    total_descuentos numeric(15,2) DEFAULT 0,
    total_factura numeric(15,2),
    estado character varying(20) DEFAULT 'BORRADOR'::character varying,
    id_asiento_contable uuid,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    id_condicion_pago uuid,
    id_forma_pago uuid,
    id_cuenta_bancaria uuid,
    origen character varying(100),
    id_proyecto uuid,
    categorias text[] DEFAULT '{}'::text[] NOT NULL,
    plantilla_documento character varying(50) DEFAULT 'crabe'::character varying NOT NULL,
    id_moneda uuid,
    nota_publica text,
    nota_privada text,
    CONSTRAINT factura_pkey PRIMARY KEY (id_factura),
    CONSTRAINT factura_tipo_factura_chk CHECK (((tipo_factura)::text = ANY ((ARRAY['estandar'::character varying, 'anticipo'::character varying, 'rectificativa'::character varying, 'abono'::character varying, 'plantilla'::character varying])::text[])))
);

-- -----------------------------------------------------------------------------
-- factura_linea
-- -----------------------------------------------------------------------------
CREATE TABLE public.factura_linea (
    id_factura_linea uuid DEFAULT gen_random_uuid() NOT NULL,
    id_factura uuid NOT NULL,
    id_item uuid,
    descripcion character varying(500) NOT NULL,
    cantidad numeric(10,3) NOT NULL,
    precio_unitario numeric(15,2) NOT NULL,
    descuento_porcentaje numeric(5,2) DEFAULT 0,
    descuento_valor numeric(15,2) DEFAULT 0,
    subtotal numeric(15,2) NOT NULL,
    id_cuenta_contable uuid,
    orden integer NOT NULL,
    created_at timestamp without time zone DEFAULT now(),
    tasa_iva numeric(5,2) DEFAULT 0,
    id_cuenta_sugerida uuid,
    vinculado boolean DEFAULT false,
    transferido boolean DEFAULT false,
    id_asiento_contable uuid,
    CONSTRAINT factura_linea_pkey PRIMARY KEY (id_factura_linea)
);

-- -----------------------------------------------------------------------------
-- forma_pago_catalogo
-- -----------------------------------------------------------------------------
CREATE TABLE public.forma_pago_catalogo (
    id_forma_pago uuid DEFAULT gen_random_uuid() NOT NULL,
    codigo character varying(16) NOT NULL,
    etiqueta character varying(100) NOT NULL,
    tipo_uso character varying(30) DEFAULT 'cliente_proveedor'::character varying NOT NULL,
    orden integer DEFAULT 0,
    activo boolean DEFAULT true NOT NULL,
    id_empresa uuid NOT NULL,
    CONSTRAINT forma_pago_catalogo_pkey PRIMARY KEY (id_forma_pago)
);

-- -----------------------------------------------------------------------------
-- formato_papel_catalogo
-- -----------------------------------------------------------------------------
CREATE TABLE public.formato_papel_catalogo (
    id_formato_papel uuid DEFAULT gen_random_uuid() NOT NULL,
    codigo character varying(32) NOT NULL,
    etiqueta character varying(100) NOT NULL,
    largo numeric(10,2) NOT NULL,
    alto numeric(10,2) NOT NULL,
    unidad_medida character varying(10) DEFAULT 'mm'::character varying NOT NULL,
    orden integer DEFAULT 0,
    activo boolean DEFAULT true NOT NULL,
    id_empresa uuid NOT NULL,
    CONSTRAINT formato_papel_catalogo_pkey PRIMARY KEY (id_formato_papel)
);

-- -----------------------------------------------------------------------------
-- gasto
-- -----------------------------------------------------------------------------
CREATE TABLE public.gasto (
    id_gasto uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    numero_gasto character varying(50) NOT NULL,
    id_tercero uuid,
    id_categoria_gasto uuid NOT NULL,
    tipo_documento character varying(50),
    numero_documento character varying(100),
    fecha_gasto date NOT NULL,
    fecha_vencimiento date,
    concepto text NOT NULL,
    observacion text,
    subtotal numeric(15,2) DEFAULT 0 NOT NULL,
    descuento numeric(15,2) DEFAULT 0 NOT NULL,
    impuesto numeric(15,2) DEFAULT 0 NOT NULL,
    total numeric(15,2) DEFAULT 0 NOT NULL,
    estado_gasto character varying(20) DEFAULT 'BORRADOR'::character varying NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT gasto_pkey PRIMARY KEY (id_gasto),
    CONSTRAINT gasto_empresa_numero_unique UNIQUE (id_empresa, numero_gasto),
    CONSTRAINT gasto_estado_gasto_check CHECK (((estado_gasto)::text = ANY ((ARRAY['BORRADOR'::character varying, 'PENDIENTE'::character varying, 'APROBADO'::character varying, 'RECHAZADO'::character varying, 'ANULADO'::character varying])::text[]))),
    CONSTRAINT gasto_fecha_vencimiento_check CHECK (((fecha_vencimiento IS NULL) OR (fecha_vencimiento >= fecha_gasto))),
    CONSTRAINT gasto_valores_check CHECK (((subtotal >= (0)::numeric) AND (descuento >= (0)::numeric) AND (impuesto >= (0)::numeric) AND (total >= (0)::numeric) AND (descuento <= subtotal)))
);

-- -----------------------------------------------------------------------------
-- gasto_detalle
-- -----------------------------------------------------------------------------
CREATE TABLE public.gasto_detalle (
    id_gasto_detalle uuid DEFAULT gen_random_uuid() NOT NULL,
    id_gasto uuid NOT NULL,
    id_item uuid,
    impuesto_id integer,
    descripcion text NOT NULL,
    cantidad numeric(15,4) DEFAULT 1 NOT NULL,
    precio_unitario numeric(15,4) DEFAULT 0 NOT NULL,
    descuento numeric(15,2) DEFAULT 0 NOT NULL,
    subtotal numeric(15,2) DEFAULT 0 NOT NULL,
    valor_impuesto numeric(15,2) DEFAULT 0 NOT NULL,
    total numeric(15,2) DEFAULT 0 NOT NULL,
    orden integer DEFAULT 1 NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT gasto_detalle_pkey PRIMARY KEY (id_gasto_detalle),
    CONSTRAINT gasto_detalle_orden_check CHECK ((orden > 0)),
    CONSTRAINT gasto_detalle_valores_check CHECK (((cantidad > (0)::numeric) AND (precio_unitario >= (0)::numeric) AND (descuento >= (0)::numeric) AND (subtotal >= (0)::numeric) AND (valor_impuesto >= (0)::numeric) AND (total >= (0)::numeric) AND (descuento <= subtotal)))
);

-- -----------------------------------------------------------------------------
-- gasto_secuencia
-- -----------------------------------------------------------------------------
CREATE TABLE public.gasto_secuencia (
    id_empresa uuid NOT NULL,
    anio integer NOT NULL,
    ultimo_numero integer DEFAULT 0 NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT pk_gasto_secuencia PRIMARY KEY (id_empresa, anio),
    CONSTRAINT gasto_secuencia_anio_check CHECK ((anio > 0)),
    CONSTRAINT gasto_secuencia_ultimo_numero_check CHECK ((ultimo_numero >= 0))
);

-- -----------------------------------------------------------------------------
-- grupo_cuenta_personalizado
-- -----------------------------------------------------------------------------
CREATE TABLE public.grupo_cuenta_personalizado (
    id_grupo_cuenta_personalizado uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    nombre character varying(100) NOT NULL,
    descripcion text,
    estado boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    codigo character varying(20),
    etiqueta character varying(100),
    comentario text,
    calculado boolean DEFAULT false,
    formula text,
    posicion integer DEFAULT 0,
    id_pais uuid,
    CONSTRAINT grupo_cuenta_personalizado_pkey PRIMARY KEY (id_grupo_cuenta_personalizado),
    CONSTRAINT grupo_cuenta_personalizado_unique UNIQUE (id_empresa, nombre)
);

-- -----------------------------------------------------------------------------
-- historial_conversion
-- -----------------------------------------------------------------------------
CREATE TABLE public.historial_conversion (
    id_historial_conversion uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    tipo_origen character varying(20) NOT NULL,
    id_documento_origen uuid NOT NULL,
    tipo_destino character varying(20) NOT NULL,
    id_documento_destino uuid NOT NULL,
    fecha_conversion timestamp without time zone DEFAULT now(),
    id_usuario_conversion uuid,
    observaciones text,
    created_at timestamp without time zone DEFAULT now(),
    CONSTRAINT historial_conversion_pkey PRIMARY KEY (id_historial_conversion)
);

-- -----------------------------------------------------------------------------
-- impuestos
-- -----------------------------------------------------------------------------
CREATE TABLE public.impuestos (
    id integer DEFAULT nextval('impuestos_id_seq'::regclass) NOT NULL,
    nombre character varying(100) NOT NULL,
    tasa numeric(5,2) NOT NULL,
    creado_en timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    actualizado_en timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    id_empresa uuid NOT NULL,
    codigo character varying(32) NOT NULL,
    activo boolean DEFAULT true NOT NULL,
    CONSTRAINT impuestos_pkey PRIMARY KEY (id),
    CONSTRAINT impuestos_id_empresa_codigo_key UNIQUE (id_empresa, codigo)
);

-- -----------------------------------------------------------------------------
-- incoterm_catalogo
-- -----------------------------------------------------------------------------
CREATE TABLE public.incoterm_catalogo (
    id_incoterm uuid DEFAULT gen_random_uuid() NOT NULL,
    codigo character varying(10) NOT NULL,
    descripcion character varying(100),
    CONSTRAINT incoterm_catalogo_pkey PRIMARY KEY (id_incoterm),
    CONSTRAINT incoterm_catalogo_codigo_key UNIQUE (codigo)
);

-- -----------------------------------------------------------------------------
-- informe_contable
-- -----------------------------------------------------------------------------
CREATE TABLE public.informe_contable (
    id_informe_contable uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    nombre character varying(100) NOT NULL,
    tipo_informe character varying(50) NOT NULL,
    configuracion jsonb,
    estado boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT informe_contable_pkey PRIMARY KEY (id_informe_contable),
    CONSTRAINT informe_contable_unique UNIQUE (id_empresa, nombre)
);

-- -----------------------------------------------------------------------------
-- instancia_config
-- -----------------------------------------------------------------------------
CREATE TABLE public.instancia_config (
    id smallint DEFAULT 1 NOT NULL,
    seguridad jsonb DEFAULT '{}'::jsonb NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_by uuid,
    CONSTRAINT instancia_config_pkey PRIMARY KEY (id),
    CONSTRAINT instancia_config_id_check CHECK ((id = 1))
);

-- -----------------------------------------------------------------------------
-- inventario
-- -----------------------------------------------------------------------------
CREATE TABLE public.inventario (
    id_inventario uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    inventario_ref character varying(100) NOT NULL,
    etiqueta character varying(150) NOT NULL,
    id_almacen uuid NOT NULL,
    estado_inventario character varying(30) DEFAULT 'BORRADOR'::character varying NOT NULL,
    fecha_inicio timestamp without time zone,
    fecha_cierre timestamp without time zone,
    observacion text,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    CONSTRAINT inventario_pkey PRIMARY KEY (id_inventario)
);

-- -----------------------------------------------------------------------------
-- inventario_detalle
-- -----------------------------------------------------------------------------
CREATE TABLE public.inventario_detalle (
    id_inventario_detalle uuid DEFAULT gen_random_uuid() NOT NULL,
    id_inventario uuid NOT NULL,
    id_item uuid NOT NULL,
    id_lote_serie uuid,
    stock_sistema numeric(12,2) DEFAULT 0 NOT NULL,
    stock_contado numeric(12,2) DEFAULT 0 NOT NULL,
    diferencia numeric(12,2) DEFAULT 0 NOT NULL,
    observacion text,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    CONSTRAINT inventario_detalle_pkey PRIMARY KEY (id_inventario_detalle)
);

-- -----------------------------------------------------------------------------
-- item
-- -----------------------------------------------------------------------------
CREATE TABLE public.item (
    id_item uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    producto_ref character varying(100) NOT NULL,
    etiqueta character varying(100),
    estado boolean DEFAULT true NOT NULL,
    descripcion text,
    url_publica text,
    peso numeric(10,2),
    longitud numeric(10,2),
    anchura numeric(10,2),
    altura numeric(10,2),
    superficie numeric(10,2),
    volumen numeric(10,2),
    nomenclatura_aduanera character varying(50),
    nota_interna text,
    precio_venta numeric(12,2),
    precio_minimo numeric(12,2),
    impuesto_id integer,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    inventariable boolean DEFAULT true NOT NULL,
    duration_value numeric(10,2),
    mandatory_periods boolean DEFAULT false,
    created_by uuid,
    updated_by uuid,
    id_pais uuid,
    id_provincia uuid,
    poblacion character varying(50),
    id_unidad_medida uuid,
    id_unidad_peso uuid,
    id_unidad_longitud uuid,
    id_unidad_superficie uuid,
    id_unidad_volumen uuid,
    codigo_barras character varying(100),
    precio_compra numeric(12,2),
    stock_minimo_alerta numeric(12,2),
    stock_deseado numeric(12,2),
    id_almacen_defecto uuid,
    id_categoria_item uuid,
    id_estado_venta uuid NOT NULL,
    id_estado_compra uuid,
    id_tipo_control_caducidad uuid,
    id_tipo_item uuid,
    id_duration_unit uuid,
    id_tipo_control_inventario uuid,
    id_naturaleza_item uuid NOT NULL,
    id_cuenta_venta uuid,
    id_cuenta_venta_intracomunitaria uuid,
    id_cuenta_venta_exportacion uuid,
    id_cuenta_compra uuid,
    id_cuenta_compra_intracomunitaria uuid,
    id_cuenta_compra_importacion uuid,
    id_tipo_comportamiento uuid,
    CONSTRAINT item_pkey PRIMARY KEY (id_item),
    CONSTRAINT uq_item_codigo_barras UNIQUE (codigo_barras),
    CONSTRAINT uq_item_empresa_id UNIQUE (id_empresa, id_item),
    CONSTRAINT uq_item_producto_empresa UNIQUE (id_empresa, producto_ref),
    CONSTRAINT uq_item_producto_ref UNIQUE (producto_ref),
    CONSTRAINT chk_item_precio_compra CHECK (((precio_compra IS NULL) OR (precio_compra >= (0)::numeric))),
    CONSTRAINT chk_item_stock_deseado CHECK (((stock_deseado IS NULL) OR (stock_deseado >= (0)::numeric))),
    CONSTRAINT chk_item_stock_logico CHECK (((stock_minimo_alerta IS NULL) OR (stock_deseado IS NULL) OR (stock_minimo_alerta <= stock_deseado))),
    CONSTRAINT chk_item_stock_minimo_alerta CHECK (((stock_minimo_alerta IS NULL) OR (stock_minimo_alerta >= (0)::numeric)))
);

-- -----------------------------------------------------------------------------
-- item_etiqueta_categoria
-- -----------------------------------------------------------------------------
CREATE TABLE public.item_etiqueta_categoria (
    id_etiqueta_categoria uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    ref character varying(100),
    nombre character varying(150) NOT NULL,
    descripcion text,
    color character varying(20),
    posicion integer DEFAULT 1,
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    created_by uuid,
    updated_by uuid,
    id_tipo_item uuid,
    CONSTRAINT item_etiqueta_categoria_pkey PRIMARY KEY (id_etiqueta_categoria)
);

-- -----------------------------------------------------------------------------
-- item_etiqueta_categoria_det
-- -----------------------------------------------------------------------------
CREATE TABLE public.item_etiqueta_categoria_det (
    id_item_etiqueta_categoria uuid DEFAULT gen_random_uuid() NOT NULL,
    id_item uuid NOT NULL,
    id_etiqueta_categoria uuid NOT NULL,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    created_by uuid,
    updated_by uuid,
    CONSTRAINT item_etiqueta_categoria_det_pkey PRIMARY KEY (id_item_etiqueta_categoria),
    CONSTRAINT uq_item_etiqueta UNIQUE (id_item, id_etiqueta_categoria)
);

-- -----------------------------------------------------------------------------
-- item_lote_serie
-- -----------------------------------------------------------------------------
CREATE TABLE public.item_lote_serie (
    id_lote_serie uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_item uuid NOT NULL,
    id_almacen uuid NOT NULL,
    codigo_lote_serie character varying(150) NOT NULL,
    fecha_limite_venta date,
    fecha_caducidad date,
    cantidad_actual numeric(12,2) DEFAULT 0 NOT NULL,
    observacion text,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    CONSTRAINT item_lote_serie_pkey PRIMARY KEY (id_lote_serie),
    CONSTRAINT uq_lote_item UNIQUE (id_empresa, id_item, id_almacen, codigo_lote_serie)
);

-- -----------------------------------------------------------------------------
-- libro_mayor
-- -----------------------------------------------------------------------------
CREATE TABLE public.libro_mayor (
    id_libro_mayor uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_cuenta_contable uuid NOT NULL,
    id_periodo_contable uuid NOT NULL,
    saldo_inicial numeric(15,2) DEFAULT 0,
    total_debe numeric(15,2) DEFAULT 0,
    total_haber numeric(15,2) DEFAULT 0,
    saldo_final numeric(15,2) DEFAULT 0,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT libro_mayor_pkey PRIMARY KEY (id_libro_mayor),
    CONSTRAINT libro_mayor_unique UNIQUE (id_cuenta_contable, id_periodo_contable)
);

-- -----------------------------------------------------------------------------
-- media
-- -----------------------------------------------------------------------------
CREATE TABLE public.media (
    id_media uuid DEFAULT gen_random_uuid() NOT NULL,
    module character varying(50) NOT NULL,
    module_id uuid NOT NULL,
    url character varying(500) NOT NULL,
    filename character varying(255),
    mimetype character varying(100),
    size integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone,
    tipo character varying(50) DEFAULT 'general'::character varying,
    es_principal boolean DEFAULT true,
    estado_archivo character varying(20) DEFAULT 'activo'::character varying,
    id_directorio_documento uuid,
    estado boolean DEFAULT true NOT NULL,
    id_empresa uuid,
    CONSTRAINT media_pkey PRIMARY KEY (id_media)
);

-- -----------------------------------------------------------------------------
-- menu_item
-- -----------------------------------------------------------------------------
CREATE TABLE public.menu_item (
    id_item uuid DEFAULT gen_random_uuid() NOT NULL,
    id_seccion uuid NOT NULL,
    parent_id uuid,
    etiqueta character varying(100) NOT NULL,
    icono character varying(100),
    ruta character varying(255),
    es_clickable boolean DEFAULT true NOT NULL,
    orden integer DEFAULT 0 NOT NULL,
    muestra_badge boolean DEFAULT false NOT NULL,
    badge_text character varying(20),
    estado boolean DEFAULT true NOT NULL,
    created_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_by uuid,
    updated_at timestamp without time zone,
    CONSTRAINT menu_item_pkey PRIMARY KEY (id_item)
);

-- -----------------------------------------------------------------------------
-- menu_seccion
-- -----------------------------------------------------------------------------
CREATE TABLE public.menu_seccion (
    id_seccion uuid DEFAULT gen_random_uuid() NOT NULL,
    nombre character varying(100) NOT NULL,
    orden integer DEFAULT 0 NOT NULL,
    icono character varying(100),
    estado boolean DEFAULT true,
    CONSTRAINT menu_seccion_pkey PRIMARY KEY (id_seccion),
    CONSTRAINT menu_seccion_nombre_key UNIQUE (nombre)
);

-- -----------------------------------------------------------------------------
-- miembros
-- -----------------------------------------------------------------------------
CREATE TABLE public.miembros (
    id integer DEFAULT nextval('miembros_id_seq'::regclass) NOT NULL,
    tipo_miembro_id integer,
    naturaleza character varying(20),
    empresa character varying(150),
    titulo_cortesia character varying(20),
    apellidos character varying(100),
    nombres character varying(100),
    sexo character varying(10),
    correo character varying(150),
    web character varying(200),
    direccion text,
    codigo_postal character varying(20),
    poblacion character varying(100),
    pais character varying(100),
    provincia character varying(100),
    telefono_trabajo character varying(20),
    telefono_particular character varying(20),
    movil character varying(20),
    fecha_nacimiento date,
    membresia_publica boolean DEFAULT false,
    creado_en timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT miembros_pkey PRIMARY KEY (id)
);

-- -----------------------------------------------------------------------------
-- modelo_plan_contable
-- -----------------------------------------------------------------------------
CREATE TABLE public.modelo_plan_contable (
    id_modelo_plan_contable uuid DEFAULT gen_random_uuid() NOT NULL,
    nombre character varying(100) NOT NULL,
    descripcion text,
    codigo character varying(20) NOT NULL,
    estado boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    id_pais uuid,
    CONSTRAINT modelo_plan_contable_pkey PRIMARY KEY (id_modelo_plan_contable),
    CONSTRAINT modelo_plan_contable_codigo_key UNIQUE (codigo)
);

-- -----------------------------------------------------------------------------
-- moneda
-- -----------------------------------------------------------------------------
CREATE TABLE public.moneda (
    id_moneda uuid DEFAULT gen_random_uuid() NOT NULL,
    codigo character varying(3) NOT NULL,
    nombre character varying(50) NOT NULL,
    simbolo_unicode character varying(10),
    activo boolean DEFAULT true NOT NULL,
    CONSTRAINT moneda_pkey PRIMARY KEY (id_moneda),
    CONSTRAINT moneda_codigo_key UNIQUE (codigo)
);

-- -----------------------------------------------------------------------------
-- movimiento_bancario
-- -----------------------------------------------------------------------------
CREATE TABLE public.movimiento_bancario (
    id_movimiento_bancario uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_cuenta_bancaria uuid NOT NULL,
    fecha_movimiento date NOT NULL,
    numero_documento character varying(100),
    concepto text NOT NULL,
    tipo_movimiento character varying(30) NOT NULL,
    monto numeric(15,2) NOT NULL,
    saldo_anterior numeric(15,2) NOT NULL,
    saldo_nuevo numeric(15,2) NOT NULL,
    conciliado boolean DEFAULT false,
    id_conciliacion_bancaria uuid,
    id_asiento_contable uuid,
    created_at timestamp without time zone DEFAULT now(),
    id_movimiento_reversado uuid,
    id_transferencia_bancaria uuid,
    CONSTRAINT movimiento_bancario_pkey PRIMARY KEY (id_movimiento_bancario)
);

-- -----------------------------------------------------------------------------
-- movimiento_centro_costo
-- -----------------------------------------------------------------------------
CREATE TABLE public.movimiento_centro_costo (
    id_movimiento_centro_costo uuid DEFAULT gen_random_uuid() NOT NULL,
    id_movimiento_contable uuid NOT NULL,
    id_centro_costo uuid NOT NULL,
    porcentaje numeric(5,2) DEFAULT 100,
    monto numeric(15,2) NOT NULL,
    created_at timestamp without time zone DEFAULT now(),
    CONSTRAINT movimiento_centro_costo_pkey PRIMARY KEY (id_movimiento_centro_costo)
);

-- -----------------------------------------------------------------------------
-- movimiento_contable
-- -----------------------------------------------------------------------------
CREATE TABLE public.movimiento_contable (
    id_movimiento_contable uuid DEFAULT gen_random_uuid() NOT NULL,
    id_asiento_contable uuid NOT NULL,
    id_cuenta_contable uuid NOT NULL,
    concepto text NOT NULL,
    debe numeric(15,2) DEFAULT 0,
    haber numeric(15,2) DEFAULT 0,
    orden integer NOT NULL,
    created_at timestamp without time zone DEFAULT now(),
    fecha_exportacion timestamp without time zone,
    CONSTRAINT movimiento_contable_pkey PRIMARY KEY (id_movimiento_contable)
);

-- -----------------------------------------------------------------------------
-- movimiento_cuenta
-- -----------------------------------------------------------------------------
CREATE TABLE public.movimiento_cuenta (
    id_movimiento_cuenta uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_cuenta_financiera uuid NOT NULL,
    fecha_movimiento date NOT NULL,
    descripcion character varying(240) NOT NULL,
    importe numeric(18,2) NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT movimiento_cuenta_pkey PRIMARY KEY (id_movimiento_cuenta)
);

-- -----------------------------------------------------------------------------
-- movimiento_inventario
-- -----------------------------------------------------------------------------
CREATE TABLE public.movimiento_inventario (
    id_movimiento_inventario uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_item uuid NOT NULL,
    tipo_movimiento character varying(20) NOT NULL,
    cantidad numeric(10,3) NOT NULL,
    costo_unitario numeric(15,2) NOT NULL,
    costo_total numeric(15,2) NOT NULL,
    fecha_movimiento date NOT NULL,
    referencia character varying(100),
    concepto text,
    id_asiento_contable uuid,
    created_at timestamp without time zone DEFAULT now(),
    id_almacen uuid,
    id_lote_serie uuid,
    modulo_origen character varying(50),
    id_origen uuid,
    updated_by uuid,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    id_almacen_destino uuid,
    CONSTRAINT movimiento_inventario_pkey PRIMARY KEY (id_movimiento_inventario)
);

-- -----------------------------------------------------------------------------
-- naturaleza_item_catalogo
-- -----------------------------------------------------------------------------
CREATE TABLE public.naturaleza_item_catalogo (
    id_naturaleza_item uuid DEFAULT gen_random_uuid() NOT NULL,
    codigo character varying(50) NOT NULL,
    nombre character varying(100) NOT NULL,
    descripcion text,
    orden integer DEFAULT 1 NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    created_by uuid,
    updated_by uuid,
    CONSTRAINT naturaleza_item_catalogo_pkey PRIMARY KEY (id_naturaleza_item),
    CONSTRAINT uq_naturaleza_item_catalogo_codigo UNIQUE (codigo)
);

-- -----------------------------------------------------------------------------
-- nota_credito
-- -----------------------------------------------------------------------------
CREATE TABLE public.nota_credito (
    id_nota_credito uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    numero_nota character varying(50) NOT NULL,
    tipo_nota character varying(20) NOT NULL,
    id_tercero uuid NOT NULL,
    id_factura uuid NOT NULL,
    fecha_nota date NOT NULL,
    motivo text NOT NULL,
    subtotal numeric(15,2) NOT NULL,
    total_impuestos numeric(15,2) DEFAULT 0,
    total_descuentos numeric(15,2) DEFAULT 0,
    total_nota numeric(15,2) NOT NULL,
    estado character varying(20) DEFAULT 'BORRADOR'::character varying,
    id_asiento_contable uuid,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT nota_credito_pkey PRIMARY KEY (id_nota_credito),
    CONSTRAINT nota_credito_numero_unique UNIQUE (id_empresa, numero_nota)
);

-- -----------------------------------------------------------------------------
-- nota_credito_linea
-- -----------------------------------------------------------------------------
CREATE TABLE public.nota_credito_linea (
    id_nota_credito_linea uuid DEFAULT gen_random_uuid() NOT NULL,
    id_nota_credito uuid NOT NULL,
    id_item uuid,
    descripcion character varying(500) NOT NULL,
    cantidad numeric(10,3) NOT NULL,
    precio_unitario numeric(15,2) NOT NULL,
    descuento_porcentaje numeric(5,2) DEFAULT 0,
    descuento_valor numeric(15,2) DEFAULT 0,
    subtotal numeric(15,2) NOT NULL,
    orden integer NOT NULL,
    created_at timestamp without time zone DEFAULT now(),
    CONSTRAINT nota_credito_linea_pkey PRIMARY KEY (id_nota_credito_linea)
);

-- -----------------------------------------------------------------------------
-- pago
-- -----------------------------------------------------------------------------
CREATE TABLE public.pago (
    id_pago uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    numero_pago character varying(50) NOT NULL,
    tipo_pago character varying(20) NOT NULL,
    id_tercero uuid NOT NULL,
    id_cuenta_bancaria uuid,
    fecha_pago date NOT NULL,
    monto numeric(15,2) NOT NULL,
    id_moneda uuid NOT NULL,
    tipo_cambio numeric(10,4) DEFAULT 1,
    concepto text,
    estado character varying(20) DEFAULT 'BORRADOR'::character varying,
    id_asiento_contable uuid,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT pago_pkey PRIMARY KEY (id_pago),
    CONSTRAINT pago_numero_unique UNIQUE (id_empresa, numero_pago)
);

-- -----------------------------------------------------------------------------
-- pago_factura
-- -----------------------------------------------------------------------------
CREATE TABLE public.pago_factura (
    id_pago_factura uuid DEFAULT gen_random_uuid() NOT NULL,
    id_pago uuid NOT NULL,
    id_factura uuid NOT NULL,
    monto_aplicado numeric(15,2) NOT NULL,
    created_at timestamp without time zone DEFAULT now(),
    CONSTRAINT pago_factura_pkey PRIMARY KEY (id_pago_factura),
    CONSTRAINT pago_factura_unique UNIQUE (id_pago, id_factura)
);

-- -----------------------------------------------------------------------------
-- pais
-- -----------------------------------------------------------------------------
CREATE TABLE public.pais (
    id_pais uuid DEFAULT gen_random_uuid() NOT NULL,
    nombre character varying(100) NOT NULL,
    codigo_iso character(2) NOT NULL,
    icono text DEFAULT ''::text NOT NULL,
    CONSTRAINT pais_pkey PRIMARY KEY (id_pais),
    CONSTRAINT pais_codigo_iso_key UNIQUE (codigo_iso),
    CONSTRAINT pais_nombre_key UNIQUE (nombre)
);

-- -----------------------------------------------------------------------------
-- perfil
-- -----------------------------------------------------------------------------
CREATE TABLE public.perfil (
    id_perfil uuid DEFAULT gen_random_uuid() NOT NULL,
    nombre character varying(50) NOT NULL,
    descripcion text,
    estado boolean DEFAULT true NOT NULL,
    id_empresa uuid NOT NULL,
    CONSTRAINT perfil_pkey PRIMARY KEY (id_perfil),
    CONSTRAINT perfil_empresa_nombre_key UNIQUE (id_empresa, nombre)
);

-- -----------------------------------------------------------------------------
-- perfil_menu_permiso
-- -----------------------------------------------------------------------------
CREATE TABLE public.perfil_menu_permiso (
    id_perfil uuid NOT NULL,
    id_item uuid NOT NULL,
    permitido boolean DEFAULT true NOT NULL,
    CONSTRAINT perfil_menu_permiso_pkey PRIMARY KEY (id_perfil, id_item)
);

-- -----------------------------------------------------------------------------
-- periodo_contable
-- -----------------------------------------------------------------------------
CREATE TABLE public.periodo_contable (
    id_periodo_contable uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    "año" integer NOT NULL,
    mes integer NOT NULL,
    fecha_inicio date NOT NULL,
    fecha_fin date NOT NULL,
    estado character varying(20) DEFAULT 'ABIERTO'::character varying,
    fecha_cierre timestamp without time zone,
    id_usuario_cierre uuid,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    etiqueta character varying(100),
    CONSTRAINT periodo_contable_pkey PRIMARY KEY (id_periodo_contable),
    CONSTRAINT periodo_contable_unique UNIQUE (id_empresa, "año", mes)
);

-- -----------------------------------------------------------------------------
-- plan_contable
-- -----------------------------------------------------------------------------
CREATE TABLE public.plan_contable (
    id_plan_contable uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_modelo_plan_contable uuid,
    nombre character varying(100) NOT NULL,
    descripcion text,
    estado boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT plan_contable_pkey PRIMARY KEY (id_plan_contable)
);

-- -----------------------------------------------------------------------------
-- prefactura
-- -----------------------------------------------------------------------------
CREATE TABLE public.prefactura (
    id_prefactura uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    numero_prefactura character varying(50) NOT NULL,
    id_cotizacion uuid NOT NULL,
    id_tercero uuid NOT NULL,
    fecha_prefactura date NOT NULL,
    fecha_vencimiento date,
    subtotal numeric(15,2) NOT NULL,
    total_impuestos numeric(15,2) DEFAULT 0,
    total_descuentos numeric(15,2) DEFAULT 0,
    total_prefactura numeric(15,2) NOT NULL,
    estado character varying(20) DEFAULT 'BORRADOR'::character varying,
    observaciones text,
    id_factura uuid,
    id_usuario_creacion uuid,
    id_usuario_aprobacion uuid,
    fecha_aprobacion timestamp without time zone,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT prefactura_pkey PRIMARY KEY (id_prefactura),
    CONSTRAINT prefactura_numero_unique UNIQUE (id_empresa, numero_prefactura)
);

-- -----------------------------------------------------------------------------
-- prefactura_factura
-- -----------------------------------------------------------------------------
CREATE TABLE public.prefactura_factura (
    id_prefactura_factura uuid DEFAULT gen_random_uuid() NOT NULL,
    id_prefactura uuid NOT NULL,
    id_factura uuid NOT NULL,
    porcentaje_utilizado numeric(5,2) DEFAULT 100,
    created_at timestamp without time zone DEFAULT now(),
    CONSTRAINT prefactura_factura_pkey PRIMARY KEY (id_prefactura_factura),
    CONSTRAINT prefactura_factura_unique UNIQUE (id_prefactura, id_factura)
);

-- -----------------------------------------------------------------------------
-- prefactura_linea
-- -----------------------------------------------------------------------------
CREATE TABLE public.prefactura_linea (
    id_prefactura_linea uuid DEFAULT gen_random_uuid() NOT NULL,
    id_prefactura uuid NOT NULL,
    id_cotizacion_linea uuid NOT NULL,
    id_item uuid,
    descripcion character varying(500) NOT NULL,
    cantidad numeric(10,3) NOT NULL,
    precio_unitario numeric(15,2) NOT NULL,
    descuento_porcentaje numeric(5,2) DEFAULT 0,
    descuento_valor numeric(15,2) DEFAULT 0,
    subtotal numeric(15,2) NOT NULL,
    orden integer NOT NULL,
    created_at timestamp without time zone DEFAULT now(),
    CONSTRAINT prefactura_linea_pkey PRIMARY KEY (id_prefactura_linea)
);

-- -----------------------------------------------------------------------------
-- presupuesto
-- -----------------------------------------------------------------------------
CREATE TABLE public.presupuesto (
    id_presupuesto uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    numero_presupuesto character varying(50) NOT NULL,
    id_tercero uuid NOT NULL,
    fecha_presupuesto date NOT NULL,
    fecha_vencimiento date,
    subtotal numeric(15,2) NOT NULL,
    total_impuestos numeric(15,2) DEFAULT 0,
    total_descuentos numeric(15,2) DEFAULT 0,
    total_presupuesto numeric(15,2) NOT NULL,
    estado character varying(20) DEFAULT 'BORRADOR'::character varying,
    id_factura uuid,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT presupuesto_pkey PRIMARY KEY (id_presupuesto),
    CONSTRAINT presupuesto_numero_unique UNIQUE (id_empresa, numero_presupuesto)
);

-- -----------------------------------------------------------------------------
-- presupuesto_linea
-- -----------------------------------------------------------------------------
CREATE TABLE public.presupuesto_linea (
    id_presupuesto_linea uuid DEFAULT gen_random_uuid() NOT NULL,
    id_presupuesto uuid NOT NULL,
    id_item uuid,
    descripcion character varying(500) NOT NULL,
    cantidad numeric(10,3) NOT NULL,
    precio_unitario numeric(15,2) NOT NULL,
    descuento_porcentaje numeric(5,2) DEFAULT 0,
    descuento_valor numeric(15,2) DEFAULT 0,
    subtotal numeric(15,2) NOT NULL,
    orden integer NOT NULL,
    created_at timestamp without time zone DEFAULT now(),
    CONSTRAINT presupuesto_linea_pkey PRIMARY KEY (id_presupuesto_linea)
);

-- -----------------------------------------------------------------------------
-- provincia
-- -----------------------------------------------------------------------------
CREATE TABLE public.provincia (
    id_provincia uuid DEFAULT gen_random_uuid() NOT NULL,
    id_pais uuid NOT NULL,
    nombre character varying(100) NOT NULL,
    CONSTRAINT provincia_pkey PRIMARY KEY (id_provincia),
    CONSTRAINT uix_provincia_pais_nombre UNIQUE (id_pais, nombre)
);

-- -----------------------------------------------------------------------------
-- recepcion
-- -----------------------------------------------------------------------------
CREATE TABLE public.recepcion (
    id_recepcion uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    recepcion_ref character varying(100) NOT NULL,
    id_tercero uuid NOT NULL,
    ref_proveedor character varying(100),
    poblacion character varying(200),
    codigo_postal character varying(20),
    fecha_prevista_entrega date,
    fecha_recepcion date,
    estado_recepcion character varying(30) DEFAULT 'BORRADOR'::character varying NOT NULL,
    facturado boolean DEFAULT false NOT NULL,
    modulo_origen character varying(50),
    id_origen uuid,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    CONSTRAINT recepcion_pkey PRIMARY KEY (id_recepcion)
);

-- -----------------------------------------------------------------------------
-- recepcion_detalle
-- -----------------------------------------------------------------------------
CREATE TABLE public.recepcion_detalle (
    id_recepcion_detalle uuid DEFAULT gen_random_uuid() NOT NULL,
    id_recepcion uuid NOT NULL,
    id_item uuid NOT NULL,
    id_almacen uuid NOT NULL,
    id_lote_serie uuid,
    cantidad numeric(12,2) NOT NULL,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    CONSTRAINT recepcion_detalle_pkey PRIMARY KEY (id_recepcion_detalle)
);

-- -----------------------------------------------------------------------------
-- retencion
-- -----------------------------------------------------------------------------
CREATE TABLE public.retencion (
    id_retencion uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    tipo_retencion character varying(50) NOT NULL,
    porcentaje numeric(5,2) NOT NULL,
    base_retencion numeric(15,2) NOT NULL,
    valor_retencion numeric(15,2) NOT NULL,
    id_tercero uuid NOT NULL,
    id_documento_origen uuid,
    tipo_documento_origen character varying(50) NOT NULL,
    fecha_retencion date NOT NULL,
    numero_certificado character varying(50),
    estado character varying(20) DEFAULT 'PENDIENTE'::character varying,
    id_asiento_contable uuid,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT retencion_pkey PRIMARY KEY (id_retencion)
);

-- -----------------------------------------------------------------------------
-- rol_socio
-- -----------------------------------------------------------------------------
CREATE TABLE public.rol_socio (
    id_rol_socio uuid DEFAULT gen_random_uuid() NOT NULL,
    nombre character varying(100) NOT NULL,
    descripcion text,
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    CONSTRAINT rol_socio_pkey PRIMARY KEY (id_rol_socio)
);

-- -----------------------------------------------------------------------------
-- saldo_cuenta
-- -----------------------------------------------------------------------------
CREATE TABLE public.saldo_cuenta (
    id_saldo_cuenta uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_cuenta_contable uuid NOT NULL,
    id_periodo_contable uuid NOT NULL,
    saldo_debe numeric(15,2) DEFAULT 0,
    saldo_haber numeric(15,2) DEFAULT 0,
    saldo_final numeric(15,2) DEFAULT 0,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    CONSTRAINT saldo_cuenta_pkey PRIMARY KEY (id_saldo_cuenta),
    CONSTRAINT saldo_cuenta_unique UNIQUE (id_cuenta_contable, id_periodo_contable)
);

-- -----------------------------------------------------------------------------
-- secuencia_asiento
-- -----------------------------------------------------------------------------
CREATE TABLE public.secuencia_asiento (
    id integer DEFAULT nextval('secuencia_asiento_id_seq'::regclass) NOT NULL,
    empresa_id integer NOT NULL,
    prefijo_diario character varying(20) DEFAULT 'GEN'::character varying NOT NULL,
    anio integer NOT NULL,
    mes integer NOT NULL,
    valor_actual integer DEFAULT 0 NOT NULL,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT secuencia_asiento_pkey PRIMARY KEY (id),
    CONSTRAINT secuencia_asiento_empresa_id_prefijo_diario_anio_mes_key UNIQUE (empresa_id, prefijo_diario, anio, mes)
);

-- -----------------------------------------------------------------------------
-- social_network
-- -----------------------------------------------------------------------------
CREATE TABLE public.social_network (
    id_red_social uuid DEFAULT gen_random_uuid() NOT NULL,
    nombre character varying(50) NOT NULL,
    icono character varying(10) NOT NULL,
    orden smallint DEFAULT 0 NOT NULL,
    CONSTRAINT social_network_pkey PRIMARY KEY (id_red_social),
    CONSTRAINT social_network_nombre_key UNIQUE (nombre)
);

-- -----------------------------------------------------------------------------
-- socio
-- -----------------------------------------------------------------------------
CREATE TABLE public.socio (
    id_socio uuid DEFAULT gen_random_uuid() NOT NULL,
    id_rol_socio uuid,
    fecha_inicio date,
    fecha_fin date,
    estado boolean DEFAULT true NOT NULL,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    CONSTRAINT socio_pkey PRIMARY KEY (id_socio),
    CONSTRAINT chk_fechas_socio CHECK (((fecha_fin IS NULL) OR (fecha_inicio IS NULL) OR (fecha_fin >= fecha_inicio)))
);

-- -----------------------------------------------------------------------------
-- socio_tercero
-- -----------------------------------------------------------------------------
CREATE TABLE public.socio_tercero (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    id_socio uuid NOT NULL,
    id_tercero uuid NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    CONSTRAINT socio_tercero_pkey PRIMARY KEY (id),
    CONSTRAINT uq_socio_tercero_id_tercero UNIQUE (id_tercero)
);

-- -----------------------------------------------------------------------------
-- stock_item_almacen
-- -----------------------------------------------------------------------------
CREATE TABLE public.stock_item_almacen (
    id_stock_producto_almacen uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_item uuid NOT NULL,
    id_almacen uuid NOT NULL,
    stock_fisico numeric(12,2) DEFAULT 0 NOT NULL,
    stock_reservado numeric(12,2) DEFAULT 0 NOT NULL,
    stock_virtual numeric(12,2) DEFAULT 0 NOT NULL,
    stock_disponible numeric(12,2) DEFAULT 0 NOT NULL,
    stock_alerta numeric(12,2),
    stock_deseado numeric(12,2),
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    CONSTRAINT stock_item_almacen_pkey PRIMARY KEY (id_stock_producto_almacen),
    CONSTRAINT uq_stock_item_almacen UNIQUE (id_item, id_almacen)
);

-- -----------------------------------------------------------------------------
-- sucursal
-- -----------------------------------------------------------------------------
CREATE TABLE public.sucursal (
    id_sucursal uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    nombre character varying(100) NOT NULL,
    direccion character varying(255),
    telefono character varying(20),
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    codigo_establecimiento character(3) DEFAULT '001'::bpchar NOT NULL,
    CONSTRAINT sucursal_pkey PRIMARY KEY (id_sucursal),
    CONSTRAINT sucursal_codigo_establecimiento_check CHECK ((codigo_establecimiento ~ '^[0-9]{3}$'::text))
);

-- -----------------------------------------------------------------------------
-- tamano_empresa
-- -----------------------------------------------------------------------------
CREATE TABLE public.tamano_empresa (
    id_tamano_empresa uuid DEFAULT gen_random_uuid() NOT NULL,
    codigo character varying(10) NOT NULL,
    nombre character varying(50) NOT NULL,
    descripcion character varying(150),
    orden smallint DEFAULT 0 NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone,
    CONSTRAINT tamano_empresa_pkey PRIMARY KEY (id_tamano_empresa),
    CONSTRAINT uq_tamano_empresa_codigo UNIQUE (codigo)
);

-- -----------------------------------------------------------------------------
-- tercero
-- -----------------------------------------------------------------------------
CREATE TABLE public.tercero (
    id_tercero uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    cliente_potencial boolean DEFAULT false,
    cliente boolean DEFAULT false,
    proveedor boolean DEFAULT false,
    nombre character varying(150) NOT NULL,
    apodo character varying(150),
    codigo_cliente character varying(20),
    direccion text,
    poblacion character varying(100),
    codigo_postal character varying(20),
    id_pais uuid,
    telefono character varying(20),
    movil character varying(20),
    fax character varying(20),
    correo character varying(150),
    web character varying(150),
    id_profesional_1 character varying(50),
    id_profesional_2 character varying(50),
    cif_intra character varying(50),
    sujeto_iva boolean DEFAULT true,
    capital numeric(18,2),
    id_condicion_pago uuid,
    id_forma_pago uuid,
    sede_central uuid,
    asignado_a uuid,
    id_tipo_tercero uuid,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    estado boolean DEFAULT true NOT NULL,
    id_tipo_entidad smallint,
    id_provincia uuid,
    codigo_proveedor character varying(20),
    id_tamano_empresa uuid,
    CONSTRAINT tercero_pkey PRIMARY KEY (id_tercero)
);

-- -----------------------------------------------------------------------------
-- tipo_cambio
-- -----------------------------------------------------------------------------
CREATE TABLE public.tipo_cambio (
    id_tipo_cambio uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_moneda_origen uuid NOT NULL,
    id_moneda_destino uuid NOT NULL,
    fecha_cambio date NOT NULL,
    tasa_cambio numeric(10,4) NOT NULL,
    created_at timestamp without time zone DEFAULT now(),
    CONSTRAINT tipo_cambio_pkey PRIMARY KEY (id_tipo_cambio),
    CONSTRAINT tipo_cambio_unique UNIQUE (id_empresa, id_moneda_origen, id_moneda_destino, fecha_cambio)
);

-- -----------------------------------------------------------------------------
-- tipo_comportamiento_item
-- -----------------------------------------------------------------------------
CREATE TABLE public.tipo_comportamiento_item (
    id_tipo_comportamiento uuid DEFAULT gen_random_uuid() NOT NULL,
    codigo character varying(50) NOT NULL,
    nombre character varying(100) NOT NULL,
    descripcion text,
    orden integer,
    estado boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT now(),
    updated_at timestamp without time zone DEFAULT now(),
    created_by uuid,
    updated_by uuid,
    CONSTRAINT tipo_comportamiento_item_pkey PRIMARY KEY (id_tipo_comportamiento),
    CONSTRAINT uq_tipo_comportamiento_item_codigo UNIQUE (codigo)
);

-- -----------------------------------------------------------------------------
-- tipo_control_caducidad_item
-- -----------------------------------------------------------------------------
CREATE TABLE public.tipo_control_caducidad_item (
    id_tipo_control_caducidad uuid DEFAULT gen_random_uuid() NOT NULL,
    codigo character varying(50) NOT NULL,
    nombre character varying(100) NOT NULL,
    descripcion text,
    orden integer,
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    created_by uuid,
    updated_by uuid,
    CONSTRAINT tipo_control_caducidad_item_pkey PRIMARY KEY (id_tipo_control_caducidad),
    CONSTRAINT uq_tipo_control_caducidad_item_codigo UNIQUE (codigo),
    CONSTRAINT uq_tipo_control_caducidad_item_nombre UNIQUE (nombre)
);

-- -----------------------------------------------------------------------------
-- tipo_control_inventario_item
-- -----------------------------------------------------------------------------
CREATE TABLE public.tipo_control_inventario_item (
    id_tipo_control_inventario uuid DEFAULT gen_random_uuid() NOT NULL,
    codigo character varying(50) NOT NULL,
    nombre character varying(100) NOT NULL,
    descripcion text,
    orden integer DEFAULT 1 NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    created_by uuid,
    updated_by uuid,
    CONSTRAINT tipo_control_inventario_item_pkey PRIMARY KEY (id_tipo_control_inventario),
    CONSTRAINT uq_tipo_control_inventario_item_codigo UNIQUE (codigo)
);

-- -----------------------------------------------------------------------------
-- tipo_entidad_comercial
-- -----------------------------------------------------------------------------
CREATE TABLE public.tipo_entidad_comercial (
    id_tipo_entidad smallint DEFAULT nextval('tipo_entidad_comercial_id_tipo_entidad_seq'::regclass) NOT NULL,
    nombre character varying(100) NOT NULL,
    descripcion text,
    activo boolean DEFAULT true NOT NULL,
    CONSTRAINT tipo_entidad_comercial_pkey PRIMARY KEY (id_tipo_entidad),
    CONSTRAINT tipo_entidad_comercial_nombre_key UNIQUE (nombre)
);

-- -----------------------------------------------------------------------------
-- tipo_item_catalogo
-- -----------------------------------------------------------------------------
CREATE TABLE public.tipo_item_catalogo (
    id_tipo_item uuid DEFAULT gen_random_uuid() NOT NULL,
    codigo character varying(50) NOT NULL,
    nombre character varying(100) NOT NULL,
    descripcion text,
    orden integer,
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    created_by uuid,
    updated_by uuid,
    CONSTRAINT tipo_item_catalogo_pkey PRIMARY KEY (id_tipo_item),
    CONSTRAINT uq_tipo_item_catalogo_codigo UNIQUE (codigo),
    CONSTRAINT uq_tipo_item_catalogo_nombre UNIQUE (nombre)
);

-- -----------------------------------------------------------------------------
-- tipo_movimiento_contable_item
-- -----------------------------------------------------------------------------
CREATE TABLE public.tipo_movimiento_contable_item (
    id_tipo_movimiento_contable uuid DEFAULT gen_random_uuid() NOT NULL,
    codigo character varying(50) NOT NULL,
    nombre character varying(100) NOT NULL,
    descripcion text,
    orden integer,
    estado boolean DEFAULT true NOT NULL,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    CONSTRAINT tipo_movimiento_contable_item_pkey PRIMARY KEY (id_tipo_movimiento_contable),
    CONSTRAINT uq_tipo_movimiento_contable_item_codigo UNIQUE (codigo),
    CONSTRAINT uq_tipo_movimiento_contable_item_nombre UNIQUE (nombre)
);

-- -----------------------------------------------------------------------------
-- tipo_tercero_catalogo
-- -----------------------------------------------------------------------------
CREATE TABLE public.tipo_tercero_catalogo (
    id_tipo_tercero uuid DEFAULT gen_random_uuid() NOT NULL,
    nombre character varying(50) NOT NULL,
    CONSTRAINT tipo_tercero_catalogo_pkey PRIMARY KEY (id_tipo_tercero),
    CONSTRAINT tipo_tercero_catalogo_nombre_key UNIQUE (nombre)
);

-- -----------------------------------------------------------------------------
-- tipo_unidad_medida
-- -----------------------------------------------------------------------------
CREATE TABLE public.tipo_unidad_medida (
    id_tipo_unidad uuid NOT NULL,
    codigo character varying(20) NOT NULL,
    nombre character varying(50) NOT NULL,
    descripcion text,
    activo boolean DEFAULT true,
    CONSTRAINT tipo_unidad_medida_pkey PRIMARY KEY (id_tipo_unidad),
    CONSTRAINT tipo_unidad_medida_codigo_key UNIQUE (codigo)
);

-- -----------------------------------------------------------------------------
-- tipos_miembro
-- -----------------------------------------------------------------------------
CREATE TABLE public.tipos_miembro (
    id integer DEFAULT nextval('tipos_miembro_id_seq'::regclass) NOT NULL,
    etiqueta character varying(100) NOT NULL,
    estado character varying(20) DEFAULT 'Activo'::character varying,
    naturaleza character varying(100),
    sujeto_cotizacion boolean DEFAULT true,
    importe numeric(10,2) DEFAULT 0.00,
    cualquier_importe boolean DEFAULT false,
    voto_autorizado boolean DEFAULT true,
    duracion integer DEFAULT 0,
    descripcion text,
    email_bienvenida text,
    creado_en timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT tipos_miembro_pkey PRIMARY KEY (id)
);

-- -----------------------------------------------------------------------------
-- titular_cuenta
-- -----------------------------------------------------------------------------
CREATE TABLE public.titular_cuenta (
    id_titular_cuenta uuid DEFAULT gen_random_uuid() NOT NULL,
    nombre_completo character varying(160) NOT NULL,
    direccion character varying(240),
    codigo_postal character varying(24),
    ciudad character varying(120),
    id_pais uuid,
    CONSTRAINT titular_cuenta_pkey PRIMARY KEY (id_titular_cuenta)
);

-- -----------------------------------------------------------------------------
-- transferencia_bancaria
-- -----------------------------------------------------------------------------
CREATE TABLE public.transferencia_bancaria (
    id_transferencia_bancaria uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_cuenta_origen uuid NOT NULL,
    id_cuenta_destino uuid NOT NULL,
    fecha_movimiento date NOT NULL,
    numero_documento character varying(100),
    concepto text,
    tipo_movimiento character varying(30) DEFAULT 'transferencia_bancaria'::character varying NOT NULL,
    monto numeric(15,2) NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    id_asiento_contable uuid,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    CONSTRAINT transferencia_bancaria_pkey PRIMARY KEY (id_transferencia_bancaria),
    CONSTRAINT chk_transferencia_cuentas_distintas CHECK ((id_cuenta_origen <> id_cuenta_destino)),
    CONSTRAINT chk_transferencia_monto_positivo CHECK ((monto > (0)::numeric))
);

-- -----------------------------------------------------------------------------
-- transferencia_stock
-- -----------------------------------------------------------------------------
CREATE TABLE public.transferencia_stock (
    id_transferencia_stock uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    transferencia_ref character varying(100) NOT NULL,
    id_almacen_origen uuid NOT NULL,
    id_almacen_destino uuid NOT NULL,
    estado_transferencia character varying(30) DEFAULT 'BORRADOR'::character varying NOT NULL,
    fecha_transferencia timestamp without time zone DEFAULT now() NOT NULL,
    observacion text,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    CONSTRAINT transferencia_stock_pkey PRIMARY KEY (id_transferencia_stock)
);

-- -----------------------------------------------------------------------------
-- transferencia_stock_detalle
-- -----------------------------------------------------------------------------
CREATE TABLE public.transferencia_stock_detalle (
    id_transferencia_stock_detalle uuid DEFAULT gen_random_uuid() NOT NULL,
    id_transferencia_stock uuid NOT NULL,
    id_item uuid NOT NULL,
    id_lote_serie uuid,
    cantidad numeric(12,2) NOT NULL,
    created_by uuid,
    updated_by uuid,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    estado boolean DEFAULT true NOT NULL,
    CONSTRAINT transferencia_stock_detalle_pkey PRIMARY KEY (id_transferencia_stock_detalle)
);

-- -----------------------------------------------------------------------------
-- unidad_medida
-- -----------------------------------------------------------------------------
CREATE TABLE public.unidad_medida (
    id_unidad uuid DEFAULT gen_random_uuid() NOT NULL,
    id_tipo_unidad uuid NOT NULL,
    codigo character varying(20) NOT NULL,
    nombre character varying(100) NOT NULL,
    simbolo character varying(20) NOT NULL,
    descripcion text,
    activo boolean DEFAULT true,
    CONSTRAINT unidad_medida_pkey PRIMARY KEY (id_unidad),
    CONSTRAINT unidad_medida_codigo_key UNIQUE (codigo)
);

-- -----------------------------------------------------------------------------
-- usuario
-- -----------------------------------------------------------------------------
CREATE TABLE public.usuario (
    id_usuario uuid DEFAULT gen_random_uuid() NOT NULL,
    id_empresa uuid NOT NULL,
    id_perfil uuid NOT NULL,
    username character varying(50) NOT NULL,
    password_hash character varying(255) NOT NULL,
    nombre_completo character varying(100),
    email character varying(128),
    estado boolean DEFAULT true NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    updated_at timestamp without time zone DEFAULT now() NOT NULL,
    scope_acceso character varying(20) DEFAULT 'EMPRESA'::character varying NOT NULL,
    titulo_cortesia character varying(20),
    apellidos character varying(100),
    nombre character varying(100),
    sexo character varying(1),
    es_empleado boolean DEFAULT false,
    id_supervisor uuid,
    id_validador_gastos uuid,
    id_validador_dias_libres uuid,
    usuario_externo boolean DEFAULT false,
    fecha_validez_desde date,
    fecha_validez_hasta date,
    direccion character varying(255),
    codigo_postal character varying(20),
    poblacion character varying(100),
    id_pais uuid,
    id_provincia uuid,
    telefono_trabajo character varying(30),
    movil character varying(30),
    fax character varying(30),
    codigo_contable character varying(50),
    color character varying(20),
    etiquetas_categorias character varying(255),
    idioma_default character varying(10),
    firma text,
    nota_publica text,
    nota_privada text,
    puesto_trabajo character varying(100),
    tasa_hora numeric(12,2),
    tasa_dia numeric(12,2),
    salario numeric(14,2),
    horas_semana numeric(5,2),
    fecha_empleo_desde date,
    fecha_empleo_hasta date,
    fecha_nacimiento date,
    CONSTRAINT usuario_pkey PRIMARY KEY (id_usuario),
    CONSTRAINT usuario_username_key UNIQUE (username),
    CONSTRAINT usuario_scope_acceso_check CHECK (((scope_acceso)::text = ANY ((ARRAY['EMPRESA'::character varying, 'GLOBAL'::character varying])::text[])))
);

-- =============================================================================
-- 5. ÍNDICES ADICIONALES (los de PK/UNIQUE ya están en las tablas)
-- =============================================================================
-- almacen
CREATE INDEX idx_almacen_id_empresa ON public.almacen USING btree (id_empresa);
-- asiento_contable
CREATE INDEX idx_asiento_contable_empresa ON public.asiento_contable USING btree (id_empresa);
CREATE INDEX idx_asiento_contable_fecha ON public.asiento_contable USING btree (fecha_asiento);
-- categoria_gasto
CREATE INDEX idx_categoria_gasto_id_empresa ON public.categoria_gasto USING btree (id_empresa);
-- centro_costo
CREATE INDEX idx_centro_costo_empresa ON public.centro_costo USING btree (id_empresa);
-- cierre_contable
CREATE INDEX idx_cierre_contable_periodo ON public.cierre_contable USING btree (id_periodo_contable);
-- condicion_pago_catalogo
CREATE UNIQUE INDEX condicion_pago_catalogo_empresa_codigo_key ON public.condicion_pago_catalogo USING btree (id_empresa, codigo);
-- contable_externo
CREATE UNIQUE INDEX uk_contable_externo_empresa ON public.contable_externo USING btree (id_empresa);
-- contacto_direccion
CREATE INDEX idx_contacto_direccion_id_provincia ON public.contacto_direccion USING btree (id_provincia);
-- cotizacion
CREATE INDEX idx_cotizacion_empresa ON public.cotizacion USING btree (id_empresa);
CREATE INDEX idx_cotizacion_estado ON public.cotizacion USING btree (estado);
CREATE INDEX idx_cotizacion_fecha ON public.cotizacion USING btree (fecha_cotizacion);
CREATE INDEX idx_cotizacion_tercero ON public.cotizacion USING btree (id_tercero);
-- cotizacion_linea
CREATE INDEX idx_cotizacion_linea_cotizacion ON public.cotizacion_linea USING btree (id_cotizacion);
CREATE INDEX idx_cotizacion_linea_item ON public.cotizacion_linea USING btree (id_item);
-- cotizacion_prefactura
CREATE INDEX idx_cotizacion_prefactura_cotizacion ON public.cotizacion_prefactura USING btree (id_cotizacion);
CREATE INDEX idx_cotizacion_prefactura_prefactura ON public.cotizacion_prefactura USING btree (id_prefactura);
-- cuenta_contable
CREATE INDEX idx_cuenta_contable_codigo ON public.cuenta_contable USING btree (codigo);
CREATE INDEX idx_cuenta_contable_plan ON public.cuenta_contable USING btree (id_plan_contable);
-- cuenta_contable_item
CREATE INDEX idx_cuenta_contable_item_id_item ON public.cuenta_contable_item USING btree (id_item);
CREATE INDEX idx_cuenta_contable_item_tipo_mov ON public.cuenta_contable_item USING btree (id_tipo_movimiento_contable);
-- directorio_documento
CREATE INDEX idx_directorio_documento_estado ON public.directorio_documento USING btree (estado);
CREATE INDEX idx_directorio_documento_modulo ON public.directorio_documento USING btree (modulo);
CREATE INDEX idx_directorio_documento_orden ON public.directorio_documento USING btree (orden);
CREATE INDEX idx_directorio_documento_padre ON public.directorio_documento USING btree (id_directorio_padre);
-- documento_origen
CREATE INDEX idx_documento_origen_empresa ON public.documento_origen USING btree (id_empresa);
-- empresa_identificacion
CREATE UNIQUE INDEX uk_empresa_identificacion_empresa ON public.empresa_identificacion USING btree (id_empresa);
-- empresa_red_social
CREATE INDEX idx_ers_empresa ON public.empresa_red_social USING btree (id_empresa);
CREATE INDEX idx_ers_red_social ON public.empresa_red_social USING btree (id_red_social);
-- envio
CREATE INDEX idx_envio_tercero ON public.envio USING btree (id_tercero);
-- factura
CREATE UNIQUE INDEX factura_numero_unique_idx ON public.factura USING btree (id_empresa, numero_factura) WHERE (numero_factura IS NOT NULL);
CREATE INDEX idx_factura_empresa ON public.factura USING btree (id_empresa);
CREATE INDEX idx_factura_estado ON public.factura USING btree (estado);
CREATE INDEX idx_factura_fecha ON public.factura USING btree (fecha_factura);
CREATE INDEX idx_factura_tercero ON public.factura USING btree (id_tercero);
-- factura_linea
CREATE INDEX idx_factura_linea_cuenta ON public.factura_linea USING btree (id_cuenta_contable);
CREATE INDEX idx_factura_linea_vinculado ON public.factura_linea USING btree (vinculado, transferido);
-- forma_pago_catalogo
CREATE UNIQUE INDEX forma_pago_catalogo_empresa_codigo_key ON public.forma_pago_catalogo USING btree (id_empresa, codigo);
-- formato_papel_catalogo
CREATE UNIQUE INDEX formato_papel_catalogo_empresa_codigo_key ON public.formato_papel_catalogo USING btree (id_empresa, codigo);
-- gasto
CREATE INDEX idx_gasto_estado_gasto ON public.gasto USING btree (estado_gasto);
CREATE INDEX idx_gasto_fecha ON public.gasto USING btree (fecha_gasto);
CREATE INDEX idx_gasto_id_categoria ON public.gasto USING btree (id_categoria_gasto);
CREATE INDEX idx_gasto_id_empresa ON public.gasto USING btree (id_empresa);
CREATE INDEX idx_gasto_id_tercero ON public.gasto USING btree (id_tercero);
-- gasto_detalle
CREATE INDEX idx_gasto_detalle_id_gasto ON public.gasto_detalle USING btree (id_gasto);
CREATE INDEX idx_gasto_detalle_id_item ON public.gasto_detalle USING btree (id_item);
CREATE INDEX idx_gasto_detalle_impuesto ON public.gasto_detalle USING btree (impuesto_id);
-- historial_conversion
CREATE INDEX idx_historial_conversion_destino ON public.historial_conversion USING btree (tipo_destino, id_documento_destino);
CREATE INDEX idx_historial_conversion_empresa ON public.historial_conversion USING btree (id_empresa);
CREATE INDEX idx_historial_conversion_origen ON public.historial_conversion USING btree (tipo_origen, id_documento_origen);
-- impuestos
CREATE INDEX idx_impuestos_empresa_activo ON public.impuestos USING btree (id_empresa, activo);
-- inventario
CREATE INDEX idx_inventario_almacen ON public.inventario USING btree (id_almacen);
-- inventario_detalle
CREATE INDEX idx_inventario_detalle_item ON public.inventario_detalle USING btree (id_item);
-- item
CREATE INDEX idx_item_almacen_defecto ON public.item USING btree (id_almacen_defecto);
CREATE INDEX idx_item_categoria ON public.item USING btree (id_categoria_item);
CREATE INDEX idx_item_codigo_barras ON public.item USING btree (codigo_barras);
CREATE INDEX idx_item_id_empresa ON public.item USING btree (id_empresa);
CREATE INDEX idx_item_id_unidad_longitud ON public.item USING btree (id_unidad_longitud);
CREATE INDEX idx_item_id_unidad_medida ON public.item USING btree (id_unidad_medida);
CREATE INDEX idx_item_id_unidad_peso ON public.item USING btree (id_unidad_peso);
CREATE INDEX idx_item_id_unidad_superficie ON public.item USING btree (id_unidad_superficie);
CREATE INDEX idx_item_id_unidad_volumen ON public.item USING btree (id_unidad_volumen);
CREATE INDEX idx_item_producto_ref ON public.item USING btree (producto_ref);
CREATE INDEX idx_item_tipo_comportamiento ON public.item USING btree (id_tipo_comportamiento);
CREATE UNIQUE INDEX uq_item_empresa_codigo_barras ON public.item USING btree (id_empresa, codigo_barras) WHERE (codigo_barras IS NOT NULL);
-- item_etiqueta_categoria
CREATE INDEX idx_item_etiqueta_categoria_empresa_tipo ON public.item_etiqueta_categoria USING btree (id_empresa, id_tipo_item);
CREATE INDEX idx_item_etiqueta_categoria_tipo ON public.item_etiqueta_categoria USING btree (id_tipo_item);
-- item_lote_serie
CREATE INDEX idx_item_lote_almacen ON public.item_lote_serie USING btree (id_almacen);
CREATE INDEX idx_lote_item ON public.item_lote_serie USING btree (id_item);
-- media
CREATE INDEX idx_media_estado ON public.media USING btree (estado);
CREATE INDEX idx_media_id_directorio_documento ON public.media USING btree (id_directorio_documento);
CREATE INDEX idx_media_module ON public.media USING btree (module);
CREATE INDEX idx_media_module_id ON public.media USING btree (module_id);
CREATE INDEX idx_media_module_module_id ON public.media USING btree (module, module_id);
-- menu_item
CREATE INDEX idx_menu_item_created_by ON public.menu_item USING btree (created_by);
CREATE INDEX idx_menu_item_es_clickable ON public.menu_item USING btree (es_clickable);
CREATE INDEX idx_menu_item_muestra_badge ON public.menu_item USING btree (muestra_badge);
CREATE INDEX idx_menu_item_parent ON public.menu_item USING btree (parent_id);
CREATE INDEX idx_menu_item_seccion_orden ON public.menu_item USING btree (id_seccion, orden);
-- movimiento_bancario
CREATE INDEX idx_movimiento_bancario_cuenta ON public.movimiento_bancario USING btree (id_cuenta_bancaria);
CREATE INDEX idx_movimiento_bancario_fecha ON public.movimiento_bancario USING btree (fecha_movimiento);
CREATE INDEX idx_movimiento_bancario_reversa ON public.movimiento_bancario USING btree (id_movimiento_reversado) WHERE (id_movimiento_reversado IS NOT NULL);
CREATE INDEX idx_movimiento_bancario_reversado ON public.movimiento_bancario USING btree (id_movimiento_reversado);
CREATE INDEX idx_movimiento_bancario_transferencia ON public.movimiento_bancario USING btree (id_transferencia_bancaria) WHERE (id_transferencia_bancaria IS NOT NULL);
-- movimiento_contable
CREATE INDEX idx_movimiento_contable_asiento ON public.movimiento_contable USING btree (id_asiento_contable);
-- movimiento_cuenta
CREATE INDEX idx_mov_empresa_cuenta_fecha ON public.movimiento_cuenta USING btree (id_empresa, id_cuenta_financiera, fecha_movimiento);
-- movimiento_inventario
CREATE INDEX idx_movimiento_inventario_almacen ON public.movimiento_inventario USING btree (id_almacen);
CREATE INDEX idx_movimiento_inventario_fecha ON public.movimiento_inventario USING btree (fecha_movimiento);
CREATE INDEX idx_movimiento_inventario_item ON public.movimiento_inventario USING btree (id_item);
CREATE UNIQUE INDEX uq_mov_inv_ajuste_stock_idempotencia ON public.movimiento_inventario USING btree (id_empresa, id_origen) WHERE (((modulo_origen)::text = 'AJUSTE_STOCK'::text) AND (id_origen IS NOT NULL));
CREATE UNIQUE INDEX uq_mov_inv_cambio_masivo_stock_idempotencia ON public.movimiento_inventario USING btree (id_empresa, id_origen) WHERE (((modulo_origen)::text = 'CAMBIO_MASIVO_STOCK'::text) AND (id_origen IS NOT NULL));
CREATE UNIQUE INDEX uq_mov_inv_entrada_stock_idempotencia ON public.movimiento_inventario USING btree (id_empresa, modulo_origen, id_origen) WHERE (((modulo_origen)::text = 'ENTRADA_STOCK'::text) AND ((tipo_movimiento)::text = 'ENTRADA'::text) AND (id_origen IS NOT NULL));
CREATE UNIQUE INDEX uq_mov_inv_salida_stock_idempotencia ON public.movimiento_inventario USING btree (id_empresa, modulo_origen, id_origen) WHERE (((modulo_origen)::text = 'SALIDA_STOCK'::text) AND ((tipo_movimiento)::text = 'SALIDA'::text) AND (id_origen IS NOT NULL));
CREATE UNIQUE INDEX uq_mov_inv_stock_inicial_idempotencia ON public.movimiento_inventario USING btree (id_empresa, modulo_origen, id_origen) WHERE (((modulo_origen)::text = 'STOCK_INICIAL'::text) AND ((tipo_movimiento)::text = 'INICIAL'::text) AND (id_origen IS NOT NULL));
CREATE UNIQUE INDEX uq_mov_inv_transferencia_stock_idempotencia ON public.movimiento_inventario USING btree (id_empresa, id_origen, tipo_movimiento) WHERE (((modulo_origen)::text = 'TRANSFERENCIA_STOCK'::text) AND (id_origen IS NOT NULL));
-- nota_credito
CREATE INDEX idx_nota_credito_empresa ON public.nota_credito USING btree (id_empresa);
CREATE INDEX idx_nota_credito_factura ON public.nota_credito USING btree (id_factura);
-- pago
CREATE INDEX idx_pago_empresa ON public.pago USING btree (id_empresa);
CREATE INDEX idx_pago_fecha ON public.pago USING btree (fecha_pago);
CREATE INDEX idx_pago_tercero ON public.pago USING btree (id_tercero);
-- periodo_contable
CREATE INDEX idx_periodo_contable_empresa ON public.periodo_contable USING btree (id_empresa);
-- prefactura
CREATE INDEX idx_prefactura_cotizacion ON public.prefactura USING btree (id_cotizacion);
CREATE INDEX idx_prefactura_empresa ON public.prefactura USING btree (id_empresa);
CREATE INDEX idx_prefactura_estado ON public.prefactura USING btree (estado);
CREATE INDEX idx_prefactura_fecha ON public.prefactura USING btree (fecha_prefactura);
CREATE INDEX idx_prefactura_tercero ON public.prefactura USING btree (id_tercero);
-- prefactura_factura
CREATE INDEX idx_prefactura_factura_factura ON public.prefactura_factura USING btree (id_factura);
CREATE INDEX idx_prefactura_factura_prefactura ON public.prefactura_factura USING btree (id_prefactura);
-- prefactura_linea
CREATE INDEX idx_prefactura_linea_cotizacion_linea ON public.prefactura_linea USING btree (id_cotizacion_linea);
CREATE INDEX idx_prefactura_linea_prefactura ON public.prefactura_linea USING btree (id_prefactura);
-- presupuesto
CREATE INDEX idx_presupuesto_empresa ON public.presupuesto USING btree (id_empresa);
CREATE INDEX idx_presupuesto_tercero ON public.presupuesto USING btree (id_tercero);
-- recepcion
CREATE INDEX idx_recepcion_tercero ON public.recepcion USING btree (id_tercero);
-- retencion
CREATE INDEX idx_retencion_empresa ON public.retencion USING btree (id_empresa);
CREATE INDEX idx_retencion_tercero ON public.retencion USING btree (id_tercero);
-- secuencia_asiento
CREATE INDEX idx_secuencia_asiento_empresa_prefijo ON public.secuencia_asiento USING btree (empresa_id, prefijo_diario, anio, mes);
-- socio
CREATE INDEX idx_socio_estado ON public.socio USING btree (estado);
CREATE INDEX idx_socio_rol ON public.socio USING btree (id_rol_socio);
-- socio_tercero
CREATE INDEX idx_socio_tercero_socio ON public.socio_tercero USING btree (id_socio);
CREATE INDEX idx_socio_tercero_tercero ON public.socio_tercero USING btree (id_tercero);
-- stock_item_almacen
CREATE INDEX idx_stock_item_almacen_almacen ON public.stock_item_almacen USING btree (id_almacen);
CREATE INDEX idx_stock_item_almacen_item ON public.stock_item_almacen USING btree (id_item);
-- tercero
CREATE INDEX idx_tercero_id_provincia ON public.tercero USING btree (id_provincia);
-- tipo_cambio
CREATE INDEX idx_tipo_cambio_fecha ON public.tipo_cambio USING btree (fecha_cambio);
-- transferencia_bancaria
CREATE INDEX idx_transferencia_bancaria_activas ON public.transferencia_bancaria USING btree (id_empresa, fecha_movimiento DESC) WHERE (estado = true);
CREATE INDEX idx_transferencia_bancaria_destino ON public.transferencia_bancaria USING btree (id_cuenta_destino);
CREATE INDEX idx_transferencia_bancaria_empresa ON public.transferencia_bancaria USING btree (id_empresa);
CREATE INDEX idx_transferencia_bancaria_fecha ON public.transferencia_bancaria USING btree (fecha_movimiento DESC);
CREATE INDEX idx_transferencia_bancaria_origen ON public.transferencia_bancaria USING btree (id_cuenta_origen);

-- =============================================================================
-- 6. CLAVES FORÁNEAS (RELACIONES)
-- =============================================================================
-- almacen
ALTER TABLE ONLY public.almacen ADD CONSTRAINT fk_almacen_empresa FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY public.almacen ADD CONSTRAINT fk_almacen_provincia FOREIGN KEY (id_provincia) REFERENCES provincia(id_provincia);
-- asiento_contable
ALTER TABLE ONLY public.asiento_contable ADD CONSTRAINT asiento_contable_id_diario_contable_fkey FOREIGN KEY (id_diario_contable) REFERENCES diario_contable(id_diario_contable) ON DELETE RESTRICT;
ALTER TABLE ONLY public.asiento_contable ADD CONSTRAINT asiento_contable_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.asiento_contable ADD CONSTRAINT asiento_contable_id_usuario_aprobacion_fkey FOREIGN KEY (id_usuario_aprobacion) REFERENCES usuario(id_usuario) ON DELETE SET NULL;
ALTER TABLE ONLY public.asiento_contable ADD CONSTRAINT asiento_contable_id_usuario_creacion_fkey FOREIGN KEY (id_usuario_creacion) REFERENCES usuario(id_usuario) ON DELETE SET NULL;
ALTER TABLE ONLY public.asiento_contable ADD CONSTRAINT asiento_contable_reversed_entry_id_fkey FOREIGN KEY (reversed_entry_id) REFERENCES asiento_contable(id_asiento_contable) ON DELETE SET NULL;
-- cambio_masivo_stock
ALTER TABLE ONLY public.cambio_masivo_stock ADD CONSTRAINT fk_cambio_masivo_stock_almacen FOREIGN KEY (id_almacen) REFERENCES almacen(id_almacen) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cambio_masivo_stock ADD CONSTRAINT fk_cambio_masivo_stock_empresa FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cambio_masivo_stock ADD CONSTRAINT fk_cambio_masivo_stock_empresa_almacen FOREIGN KEY (id_empresa, id_almacen) REFERENCES almacen(id_empresa, id_almacen) ON DELETE RESTRICT;
-- cambio_masivo_stock_detalle
ALTER TABLE ONLY public.cambio_masivo_stock_detalle ADD CONSTRAINT fk_cambio_masivo_stock_detalle_cabecera FOREIGN KEY (id_cambio_masivo_stock) REFERENCES cambio_masivo_stock(id_cambio_masivo_stock) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cambio_masivo_stock_detalle ADD CONSTRAINT fk_cambio_masivo_stock_detalle_item FOREIGN KEY (id_item) REFERENCES item(id_item) ON DELETE RESTRICT;
-- categoria_gasto
ALTER TABLE ONLY public.categoria_gasto ADD CONSTRAINT categoria_gasto_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa);
-- categoria_item
ALTER TABLE ONLY public.categoria_item ADD CONSTRAINT fk_categoria_item_empresa FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa);
ALTER TABLE ONLY public.categoria_item ADD CONSTRAINT fk_categoria_item_padre FOREIGN KEY (id_categoria_padre) REFERENCES categoria_item(id_categoria_item);
-- centro_costo
ALTER TABLE ONLY public.centro_costo ADD CONSTRAINT centro_costo_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
-- cierre_contable
ALTER TABLE ONLY public.cierre_contable ADD CONSTRAINT cierre_contable_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cierre_contable ADD CONSTRAINT cierre_contable_id_periodo_contable_fkey FOREIGN KEY (id_periodo_contable) REFERENCES periodo_contable(id_periodo_contable) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cierre_contable ADD CONSTRAINT cierre_contable_id_usuario_cierre_fkey FOREIGN KEY (id_usuario_cierre) REFERENCES usuario(id_usuario) ON DELETE RESTRICT;
-- cierre_cuenta
ALTER TABLE ONLY public.cierre_cuenta ADD CONSTRAINT cierre_cuenta_id_cuenta_contable_fkey FOREIGN KEY (id_cuenta_contable) REFERENCES cuenta_contable(id_cuenta_contable) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cierre_cuenta ADD CONSTRAINT cierre_cuenta_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cierre_cuenta ADD CONSTRAINT cierre_cuenta_id_periodo_contable_fkey FOREIGN KEY (id_periodo_contable) REFERENCES periodo_contable(id_periodo_contable) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cierre_cuenta ADD CONSTRAINT cierre_cuenta_id_usuario_cierre_fkey FOREIGN KEY (id_usuario_cierre) REFERENCES usuario(id_usuario) ON DELETE SET NULL;
-- ciudad
ALTER TABLE ONLY public.ciudad ADD CONSTRAINT fk_ciudad_provincia FOREIGN KEY (id_provincia) REFERENCES provincia(id_provincia) ON UPDATE CASCADE ON DELETE CASCADE;
-- conciliacion_bancaria
ALTER TABLE ONLY public.conciliacion_bancaria ADD CONSTRAINT conciliacion_bancaria_id_cuenta_bancaria_fkey FOREIGN KEY (id_cuenta_bancaria) REFERENCES cuenta_bancaria(id_cuenta_bancaria) ON DELETE RESTRICT;
ALTER TABLE ONLY public.conciliacion_bancaria ADD CONSTRAINT conciliacion_bancaria_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.conciliacion_bancaria ADD CONSTRAINT conciliacion_bancaria_id_periodo_contable_fkey FOREIGN KEY (id_periodo_contable) REFERENCES periodo_contable(id_periodo_contable) ON DELETE RESTRICT;
ALTER TABLE ONLY public.conciliacion_bancaria ADD CONSTRAINT conciliacion_bancaria_id_usuario_conciliacion_fkey FOREIGN KEY (id_usuario_conciliacion) REFERENCES usuario(id_usuario) ON DELETE SET NULL;
-- configuracion_contabilidad
ALTER TABLE ONLY public.configuracion_contabilidad ADD CONSTRAINT configuracion_contabilidad_id_cuenta_resultado_ganancia_fkey FOREIGN KEY (id_cuenta_resultado_ganancia) REFERENCES cuenta_contable(id_cuenta_contable);
ALTER TABLE ONLY public.configuracion_contabilidad ADD CONSTRAINT configuracion_contabilidad_id_cuenta_resultado_perdida_fkey FOREIGN KEY (id_cuenta_resultado_perdida) REFERENCES cuenta_contable(id_cuenta_contable);
ALTER TABLE ONLY public.configuracion_contabilidad ADD CONSTRAINT configuracion_contabilidad_id_diario_cierre_fkey FOREIGN KEY (id_diario_cierre) REFERENCES diario_contable(id_diario_contable);
ALTER TABLE ONLY public.configuracion_contabilidad ADD CONSTRAINT configuracion_contabilidad_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.configuracion_contabilidad ADD CONSTRAINT configuracion_contabilidad_id_moneda_base_fkey FOREIGN KEY (id_moneda_base) REFERENCES moneda(id_moneda) ON DELETE RESTRICT;
-- contable_externo
ALTER TABLE ONLY public.contable_externo ADD CONSTRAINT contable_externo_created_by_fkey FOREIGN KEY (created_by) REFERENCES usuario(id_usuario);
ALTER TABLE ONLY public.contable_externo ADD CONSTRAINT contable_externo_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE CASCADE;
ALTER TABLE ONLY public.contable_externo ADD CONSTRAINT contable_externo_id_pais_fkey FOREIGN KEY (id_pais) REFERENCES pais(id_pais) ON DELETE SET NULL;
ALTER TABLE ONLY public.contable_externo ADD CONSTRAINT contable_externo_id_provincia_fkey FOREIGN KEY (id_provincia) REFERENCES provincia(id_provincia) ON DELETE SET NULL;
ALTER TABLE ONLY public.contable_externo ADD CONSTRAINT contable_externo_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES usuario(id_usuario);
-- contacto_direccion
ALTER TABLE ONLY public.contacto_direccion ADD CONSTRAINT fk_contacto_direccion_provincia FOREIGN KEY (id_provincia) REFERENCES provincia(id_provincia) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE ONLY public.contacto_direccion ADD CONSTRAINT fk_contacto_tercero FOREIGN KEY (id_tercero) REFERENCES tercero(id_tercero) ON DELETE CASCADE;
-- cotizacion
ALTER TABLE ONLY public.cotizacion ADD CONSTRAINT cotizacion_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cotizacion ADD CONSTRAINT cotizacion_id_tercero_fkey FOREIGN KEY (id_tercero) REFERENCES tercero(id_tercero) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cotizacion ADD CONSTRAINT cotizacion_id_usuario_aprobacion_fkey FOREIGN KEY (id_usuario_aprobacion) REFERENCES usuario(id_usuario) ON DELETE SET NULL;
ALTER TABLE ONLY public.cotizacion ADD CONSTRAINT cotizacion_id_usuario_creacion_fkey FOREIGN KEY (id_usuario_creacion) REFERENCES usuario(id_usuario) ON DELETE SET NULL;
-- cotizacion_linea
ALTER TABLE ONLY public.cotizacion_linea ADD CONSTRAINT cotizacion_linea_id_cotizacion_fkey FOREIGN KEY (id_cotizacion) REFERENCES cotizacion(id_cotizacion) ON DELETE RESTRICT;
-- cotizacion_prefactura
ALTER TABLE ONLY public.cotizacion_prefactura ADD CONSTRAINT cotizacion_prefactura_id_cotizacion_fkey FOREIGN KEY (id_cotizacion) REFERENCES cotizacion(id_cotizacion) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cotizacion_prefactura ADD CONSTRAINT cotizacion_prefactura_id_prefactura_fkey FOREIGN KEY (id_prefactura) REFERENCES prefactura(id_prefactura) ON DELETE RESTRICT;
-- cuenta_bancaria
ALTER TABLE ONLY public.cuenta_bancaria ADD CONSTRAINT cuenta_bancaria_id_cuenta_contable_fkey FOREIGN KEY (id_cuenta_contable) REFERENCES cuenta_contable(id_cuenta_contable) ON DELETE SET NULL;
ALTER TABLE ONLY public.cuenta_bancaria ADD CONSTRAINT cuenta_bancaria_id_diario_contable_fkey FOREIGN KEY (id_diario_contable) REFERENCES diario_contable(id_diario_contable);
ALTER TABLE ONLY public.cuenta_bancaria ADD CONSTRAINT cuenta_bancaria_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cuenta_bancaria ADD CONSTRAINT cuenta_bancaria_id_moneda_fkey FOREIGN KEY (id_moneda) REFERENCES moneda(id_moneda) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cuenta_bancaria ADD CONSTRAINT fk_cuenta_bancaria_banco FOREIGN KEY (id_banco) REFERENCES banco(id_banco) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY public.cuenta_bancaria ADD CONSTRAINT fk_cuenta_bancaria_tercero FOREIGN KEY (id_tercero) REFERENCES tercero(id_tercero) ON UPDATE CASCADE ON DELETE RESTRICT;
-- cuenta_contable
ALTER TABLE ONLY public.cuenta_contable ADD CONSTRAINT cuenta_contable_id_cuenta_padre_fkey FOREIGN KEY (id_cuenta_padre) REFERENCES cuenta_contable(id_cuenta_contable) ON DELETE SET NULL;
ALTER TABLE ONLY public.cuenta_contable ADD CONSTRAINT cuenta_contable_id_plan_contable_fkey FOREIGN KEY (id_plan_contable) REFERENCES plan_contable(id_plan_contable) ON DELETE RESTRICT;
-- cuenta_contable_defecto
ALTER TABLE ONLY public.cuenta_contable_defecto ADD CONSTRAINT cuenta_contable_defecto_id_cuenta_contable_fkey FOREIGN KEY (id_cuenta_contable) REFERENCES cuenta_contable(id_cuenta_contable) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cuenta_contable_defecto ADD CONSTRAINT cuenta_contable_defecto_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
-- cuenta_contable_item
ALTER TABLE ONLY public.cuenta_contable_item ADD CONSTRAINT fk_cuenta_contable_item_cuenta FOREIGN KEY (id_cuenta_contable) REFERENCES cuenta_contable(id_cuenta_contable);
ALTER TABLE ONLY public.cuenta_contable_item ADD CONSTRAINT fk_cuenta_contable_item_empresa FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa);
ALTER TABLE ONLY public.cuenta_contable_item ADD CONSTRAINT fk_cuenta_contable_item_item FOREIGN KEY (id_item) REFERENCES item(id_item);
ALTER TABLE ONLY public.cuenta_contable_item ADD CONSTRAINT fk_cuenta_contable_item_tipo_movimiento FOREIGN KEY (id_tipo_movimiento_contable) REFERENCES tipo_movimiento_contable_item(id_tipo_movimiento_contable);
-- cuenta_grupo_personalizado
ALTER TABLE ONLY public.cuenta_grupo_personalizado ADD CONSTRAINT cuenta_grupo_personalizado_id_cuenta_contable_fkey FOREIGN KEY (id_cuenta_contable) REFERENCES cuenta_contable(id_cuenta_contable) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cuenta_grupo_personalizado ADD CONSTRAINT cuenta_grupo_personalizado_id_grupo_fkey FOREIGN KEY (id_grupo_cuenta_personalizado) REFERENCES grupo_cuenta_personalizado(id_grupo_cuenta_personalizado) ON DELETE RESTRICT;
-- cuenta_impuesto
ALTER TABLE ONLY public.cuenta_impuesto ADD CONSTRAINT cuenta_impuesto_id_cuenta_contable_fkey FOREIGN KEY (id_cuenta_contable) REFERENCES cuenta_contable(id_cuenta_contable) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cuenta_impuesto ADD CONSTRAINT cuenta_impuesto_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
-- cuenta_iva
ALTER TABLE ONLY public.cuenta_iva ADD CONSTRAINT cuenta_iva_id_cuenta_contable_fkey FOREIGN KEY (id_cuenta_contable) REFERENCES cuenta_contable(id_cuenta_contable) ON DELETE RESTRICT;
ALTER TABLE ONLY public.cuenta_iva ADD CONSTRAINT cuenta_iva_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
-- diario_contable
ALTER TABLE ONLY public.diario_contable ADD CONSTRAINT diario_contable_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
-- directorio_documento
ALTER TABLE ONLY public.directorio_documento ADD CONSTRAINT fk_directorio_documento_padre FOREIGN KEY (id_directorio_padre) REFERENCES directorio_documento(id_directorio_documento);
ALTER TABLE ONLY public.directorio_documento ADD CONSTRAINT fk_directorio_empresa FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa);
-- documento_origen
ALTER TABLE ONLY public.documento_origen ADD CONSTRAINT documento_origen_id_asiento_contable_fkey FOREIGN KEY (id_asiento_contable) REFERENCES asiento_contable(id_asiento_contable) ON DELETE SET NULL;
ALTER TABLE ONLY public.documento_origen ADD CONSTRAINT documento_origen_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.documento_origen ADD CONSTRAINT documento_origen_id_tercero_fkey FOREIGN KEY (id_tercero) REFERENCES tercero(id_tercero) ON DELETE SET NULL;
ALTER TABLE ONLY public.documento_origen ADD CONSTRAINT documento_origen_id_usuario_contabilizacion_fkey FOREIGN KEY (id_usuario_contabilizacion) REFERENCES usuario(id_usuario) ON DELETE SET NULL;
-- empresa
ALTER TABLE ONLY public.empresa ADD CONSTRAINT empresa_id_formato_papel_fkey FOREIGN KEY (id_formato_papel) REFERENCES formato_papel_catalogo(id_formato_papel);
ALTER TABLE ONLY public.empresa ADD CONSTRAINT empresa_id_moneda_fkey FOREIGN KEY (id_moneda) REFERENCES moneda(id_moneda) ON DELETE RESTRICT;
ALTER TABLE ONLY public.empresa ADD CONSTRAINT empresa_id_pais_fkey FOREIGN KEY (id_pais) REFERENCES pais(id_pais) ON DELETE RESTRICT;
ALTER TABLE ONLY public.empresa ADD CONSTRAINT empresa_id_provincia_fkey FOREIGN KEY (id_provincia) REFERENCES provincia(id_provincia) ON DELETE SET NULL;
-- empresa_config
ALTER TABLE ONLY public.empresa_config ADD CONSTRAINT empresa_config_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE CASCADE;
-- empresa_horario_apertura
ALTER TABLE ONLY public.empresa_horario_apertura ADD CONSTRAINT empresa_horario_apertura_created_by_fkey FOREIGN KEY (created_by) REFERENCES usuario(id_usuario);
ALTER TABLE ONLY public.empresa_horario_apertura ADD CONSTRAINT empresa_horario_apertura_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE CASCADE;
ALTER TABLE ONLY public.empresa_horario_apertura ADD CONSTRAINT empresa_horario_apertura_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES usuario(id_usuario);
-- empresa_identificacion
ALTER TABLE ONLY public.empresa_identificacion ADD CONSTRAINT empresa_identificacion_created_by_fkey FOREIGN KEY (created_by) REFERENCES usuario(id_usuario);
ALTER TABLE ONLY public.empresa_identificacion ADD CONSTRAINT empresa_identificacion_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE CASCADE;
ALTER TABLE ONLY public.empresa_identificacion ADD CONSTRAINT empresa_identificacion_id_tipo_entidad_fkey FOREIGN KEY (id_tipo_entidad) REFERENCES tipo_entidad_comercial(id_tipo_entidad);
ALTER TABLE ONLY public.empresa_identificacion ADD CONSTRAINT empresa_identificacion_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES usuario(id_usuario);
-- empresa_red_social
ALTER TABLE ONLY public.empresa_red_social ADD CONSTRAINT empresa_red_social_created_by_fkey FOREIGN KEY (created_by) REFERENCES usuario(id_usuario);
ALTER TABLE ONLY public.empresa_red_social ADD CONSTRAINT empresa_red_social_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE CASCADE;
ALTER TABLE ONLY public.empresa_red_social ADD CONSTRAINT empresa_red_social_id_red_social_fkey FOREIGN KEY (id_red_social) REFERENCES social_network(id_red_social) ON DELETE RESTRICT;
ALTER TABLE ONLY public.empresa_red_social ADD CONSTRAINT empresa_red_social_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES usuario(id_usuario);
-- envio
ALTER TABLE ONLY public.envio ADD CONSTRAINT fk_envio_tercero FOREIGN KEY (id_tercero) REFERENCES tercero(id_tercero);
-- envio_detalle
ALTER TABLE ONLY public.envio_detalle ADD CONSTRAINT fk_envio_detalle_envio FOREIGN KEY (id_envio) REFERENCES envio(id_envio);
ALTER TABLE ONLY public.envio_detalle ADD CONSTRAINT fk_envio_detalle_item FOREIGN KEY (id_item) REFERENCES item(id_item);
ALTER TABLE ONLY public.envio_detalle ADD CONSTRAINT fk_envio_detalle_lote FOREIGN KEY (id_lote_serie) REFERENCES item_lote_serie(id_lote_serie);
-- factura
ALTER TABLE ONLY public.factura ADD CONSTRAINT factura_id_asiento_contable_fkey FOREIGN KEY (id_asiento_contable) REFERENCES asiento_contable(id_asiento_contable) ON DELETE SET NULL;
ALTER TABLE ONLY public.factura ADD CONSTRAINT factura_id_condicion_pago_fkey FOREIGN KEY (id_condicion_pago) REFERENCES condicion_pago_catalogo(id_condicion_pago);
ALTER TABLE ONLY public.factura ADD CONSTRAINT factura_id_cuenta_bancaria_fkey FOREIGN KEY (id_cuenta_bancaria) REFERENCES cuenta_bancaria(id_cuenta_bancaria);
ALTER TABLE ONLY public.factura ADD CONSTRAINT factura_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.factura ADD CONSTRAINT factura_id_forma_pago_fkey FOREIGN KEY (id_forma_pago) REFERENCES forma_pago_catalogo(id_forma_pago);
ALTER TABLE ONLY public.factura ADD CONSTRAINT factura_id_moneda_fkey FOREIGN KEY (id_moneda) REFERENCES moneda(id_moneda);
ALTER TABLE ONLY public.factura ADD CONSTRAINT factura_id_tercero_fkey FOREIGN KEY (id_tercero) REFERENCES tercero(id_tercero) ON DELETE RESTRICT;
-- factura_linea
ALTER TABLE ONLY public.factura_linea ADD CONSTRAINT factura_linea_id_asiento_contable_fkey FOREIGN KEY (id_asiento_contable) REFERENCES asiento_contable(id_asiento_contable);
ALTER TABLE ONLY public.factura_linea ADD CONSTRAINT factura_linea_id_cuenta_contable_fkey FOREIGN KEY (id_cuenta_contable) REFERENCES cuenta_contable(id_cuenta_contable) ON DELETE SET NULL;
ALTER TABLE ONLY public.factura_linea ADD CONSTRAINT factura_linea_id_cuenta_sugerida_fkey FOREIGN KEY (id_cuenta_sugerida) REFERENCES cuenta_contable(id_cuenta_contable);
ALTER TABLE ONLY public.factura_linea ADD CONSTRAINT factura_linea_id_factura_fkey FOREIGN KEY (id_factura) REFERENCES factura(id_factura) ON DELETE RESTRICT;
-- gasto
ALTER TABLE ONLY public.gasto ADD CONSTRAINT gasto_created_by_fkey FOREIGN KEY (created_by) REFERENCES usuario(id_usuario);
ALTER TABLE ONLY public.gasto ADD CONSTRAINT gasto_id_categoria_gasto_fkey FOREIGN KEY (id_categoria_gasto) REFERENCES categoria_gasto(id_categoria_gasto);
ALTER TABLE ONLY public.gasto ADD CONSTRAINT gasto_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa);
ALTER TABLE ONLY public.gasto ADD CONSTRAINT gasto_id_tercero_fkey FOREIGN KEY (id_tercero) REFERENCES tercero(id_tercero);
ALTER TABLE ONLY public.gasto ADD CONSTRAINT gasto_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES usuario(id_usuario);
-- gasto_detalle
ALTER TABLE ONLY public.gasto_detalle ADD CONSTRAINT gasto_detalle_id_gasto_fkey FOREIGN KEY (id_gasto) REFERENCES gasto(id_gasto) ON DELETE CASCADE;
ALTER TABLE ONLY public.gasto_detalle ADD CONSTRAINT gasto_detalle_id_item_fkey FOREIGN KEY (id_item) REFERENCES item(id_item);
ALTER TABLE ONLY public.gasto_detalle ADD CONSTRAINT gasto_detalle_impuesto_id_fkey FOREIGN KEY (impuesto_id) REFERENCES impuestos(id);
-- gasto_secuencia
ALTER TABLE ONLY public.gasto_secuencia ADD CONSTRAINT fk_gasto_secuencia_empresa FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa);
-- grupo_cuenta_personalizado
ALTER TABLE ONLY public.grupo_cuenta_personalizado ADD CONSTRAINT grupo_cuenta_personalizado_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
-- historial_conversion
ALTER TABLE ONLY public.historial_conversion ADD CONSTRAINT historial_conversion_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.historial_conversion ADD CONSTRAINT historial_conversion_id_usuario_conversion_fkey FOREIGN KEY (id_usuario_conversion) REFERENCES usuario(id_usuario) ON DELETE SET NULL;
-- impuestos
ALTER TABLE ONLY public.impuestos ADD CONSTRAINT impuestos_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa);
-- informe_contable
ALTER TABLE ONLY public.informe_contable ADD CONSTRAINT informe_contable_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
-- inventario
ALTER TABLE ONLY public.inventario ADD CONSTRAINT fk_inventario_almacen FOREIGN KEY (id_almacen) REFERENCES almacen(id_almacen);
-- inventario_detalle
ALTER TABLE ONLY public.inventario_detalle ADD CONSTRAINT fk_inventario_detalle_inventario FOREIGN KEY (id_inventario) REFERENCES inventario(id_inventario);
ALTER TABLE ONLY public.inventario_detalle ADD CONSTRAINT fk_inventario_detalle_item FOREIGN KEY (id_item) REFERENCES item(id_item);
ALTER TABLE ONLY public.inventario_detalle ADD CONSTRAINT fk_inventario_detalle_lote FOREIGN KEY (id_lote_serie) REFERENCES item_lote_serie(id_lote_serie);
-- item
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_almacen_defecto FOREIGN KEY (id_almacen_defecto) REFERENCES almacen(id_almacen);
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_categoria FOREIGN KEY (id_categoria_item) REFERENCES categoria_item(id_categoria_item);
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_cuenta_compra FOREIGN KEY (id_cuenta_compra) REFERENCES cuenta_contable(id_cuenta_contable);
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_cuenta_compra_importacion FOREIGN KEY (id_cuenta_compra_importacion) REFERENCES cuenta_contable(id_cuenta_contable);
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_cuenta_compra_intracomunitaria FOREIGN KEY (id_cuenta_compra_intracomunitaria) REFERENCES cuenta_contable(id_cuenta_contable);
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_cuenta_venta FOREIGN KEY (id_cuenta_venta) REFERENCES cuenta_contable(id_cuenta_contable);
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_cuenta_venta_exportacion FOREIGN KEY (id_cuenta_venta_exportacion) REFERENCES cuenta_contable(id_cuenta_contable);
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_cuenta_venta_intracomunitaria FOREIGN KEY (id_cuenta_venta_intracomunitaria) REFERENCES cuenta_contable(id_cuenta_contable);
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_duration_unit FOREIGN KEY (id_duration_unit) REFERENCES duracion_unidad_catalogo(id_duration_unit);
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_empresa FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE CASCADE;
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_estado_compra FOREIGN KEY (id_estado_compra) REFERENCES estado_compra_item(id_estado_compra);
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_estado_venta FOREIGN KEY (id_estado_venta) REFERENCES estado_venta_item(id_estado_venta);
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_impuesto FOREIGN KEY (impuesto_id) REFERENCES impuestos(id) ON DELETE SET NULL;
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_naturaleza FOREIGN KEY (id_naturaleza_item) REFERENCES naturaleza_item_catalogo(id_naturaleza_item);
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_pais FOREIGN KEY (id_pais) REFERENCES pais(id_pais) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_provincia FOREIGN KEY (id_provincia) REFERENCES provincia(id_provincia) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_tipo_comportamiento FOREIGN KEY (id_tipo_comportamiento) REFERENCES tipo_comportamiento_item(id_tipo_comportamiento);
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_tipo_control_caducidad FOREIGN KEY (id_tipo_control_caducidad) REFERENCES tipo_control_caducidad_item(id_tipo_control_caducidad);
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_tipo_control_inventario FOREIGN KEY (id_tipo_control_inventario) REFERENCES tipo_control_inventario_item(id_tipo_control_inventario);
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_tipo_item FOREIGN KEY (id_tipo_item) REFERENCES tipo_item_catalogo(id_tipo_item);
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_unidad_longitud FOREIGN KEY (id_unidad_longitud) REFERENCES unidad_medida(id_unidad) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_unidad_medida FOREIGN KEY (id_unidad_medida) REFERENCES unidad_medida(id_unidad) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_unidad_peso FOREIGN KEY (id_unidad_peso) REFERENCES unidad_medida(id_unidad) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_unidad_superficie FOREIGN KEY (id_unidad_superficie) REFERENCES unidad_medida(id_unidad) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY public.item ADD CONSTRAINT fk_item_unidad_volumen FOREIGN KEY (id_unidad_volumen) REFERENCES unidad_medida(id_unidad) ON UPDATE CASCADE ON DELETE RESTRICT;
-- item_etiqueta_categoria
ALTER TABLE ONLY public.item_etiqueta_categoria ADD CONSTRAINT fk_item_etiqueta_categoria_tipo_item FOREIGN KEY (id_tipo_item) REFERENCES tipo_item_catalogo(id_tipo_item);
-- item_etiqueta_categoria_det
ALTER TABLE ONLY public.item_etiqueta_categoria_det ADD CONSTRAINT fk_item_etq_categoria FOREIGN KEY (id_etiqueta_categoria) REFERENCES item_etiqueta_categoria(id_etiqueta_categoria);
ALTER TABLE ONLY public.item_etiqueta_categoria_det ADD CONSTRAINT fk_item_etq_item FOREIGN KEY (id_item) REFERENCES item(id_item);
-- item_lote_serie
ALTER TABLE ONLY public.item_lote_serie ADD CONSTRAINT fk_lote_almacen FOREIGN KEY (id_almacen) REFERENCES almacen(id_almacen);
ALTER TABLE ONLY public.item_lote_serie ADD CONSTRAINT fk_lote_item FOREIGN KEY (id_item) REFERENCES item(id_item);
-- libro_mayor
ALTER TABLE ONLY public.libro_mayor ADD CONSTRAINT libro_mayor_id_cuenta_contable_fkey FOREIGN KEY (id_cuenta_contable) REFERENCES cuenta_contable(id_cuenta_contable) ON DELETE RESTRICT;
ALTER TABLE ONLY public.libro_mayor ADD CONSTRAINT libro_mayor_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.libro_mayor ADD CONSTRAINT libro_mayor_id_periodo_contable_fkey FOREIGN KEY (id_periodo_contable) REFERENCES periodo_contable(id_periodo_contable) ON DELETE RESTRICT;
-- media
ALTER TABLE ONLY public.media ADD CONSTRAINT fk_media_directorio_documento FOREIGN KEY (id_directorio_documento) REFERENCES directorio_documento(id_directorio_documento);
ALTER TABLE ONLY public.media ADD CONSTRAINT fk_media_empresa FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa);
-- menu_item
ALTER TABLE ONLY public.menu_item ADD CONSTRAINT menu_item_id_seccion_fkey FOREIGN KEY (id_seccion) REFERENCES menu_seccion(id_seccion) ON DELETE CASCADE;
ALTER TABLE ONLY public.menu_item ADD CONSTRAINT menu_item_parent_id_fkey FOREIGN KEY (parent_id) REFERENCES menu_item(id_item) ON DELETE CASCADE;
-- miembros
ALTER TABLE ONLY public.miembros ADD CONSTRAINT fk_tipo_miembro FOREIGN KEY (tipo_miembro_id) REFERENCES tipos_miembro(id);
-- modelo_plan_contable
ALTER TABLE ONLY public.modelo_plan_contable ADD CONSTRAINT modelo_plan_contable_id_pais_fkey FOREIGN KEY (id_pais) REFERENCES pais(id_pais);
-- movimiento_bancario
ALTER TABLE ONLY public.movimiento_bancario ADD CONSTRAINT fk_movimiento_bancario_reverso FOREIGN KEY (id_movimiento_reversado) REFERENCES movimiento_bancario(id_movimiento_bancario);
ALTER TABLE ONLY public.movimiento_bancario ADD CONSTRAINT movimiento_bancario_id_asiento_contable_fkey FOREIGN KEY (id_asiento_contable) REFERENCES asiento_contable(id_asiento_contable) ON DELETE SET NULL;
ALTER TABLE ONLY public.movimiento_bancario ADD CONSTRAINT movimiento_bancario_id_conciliacion_bancaria_fkey FOREIGN KEY (id_conciliacion_bancaria) REFERENCES conciliacion_bancaria(id_conciliacion_bancaria) ON DELETE SET NULL;
ALTER TABLE ONLY public.movimiento_bancario ADD CONSTRAINT movimiento_bancario_id_cuenta_bancaria_fkey FOREIGN KEY (id_cuenta_bancaria) REFERENCES cuenta_bancaria(id_cuenta_bancaria) ON DELETE RESTRICT;
ALTER TABLE ONLY public.movimiento_bancario ADD CONSTRAINT movimiento_bancario_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
-- movimiento_centro_costo
ALTER TABLE ONLY public.movimiento_centro_costo ADD CONSTRAINT movimiento_centro_costo_id_centro_costo_fkey FOREIGN KEY (id_centro_costo) REFERENCES centro_costo(id_centro_costo) ON DELETE RESTRICT;
ALTER TABLE ONLY public.movimiento_centro_costo ADD CONSTRAINT movimiento_centro_costo_id_movimiento_contable_fkey FOREIGN KEY (id_movimiento_contable) REFERENCES movimiento_contable(id_movimiento_contable) ON DELETE RESTRICT;
-- movimiento_contable
ALTER TABLE ONLY public.movimiento_contable ADD CONSTRAINT movimiento_contable_id_asiento_contable_fkey FOREIGN KEY (id_asiento_contable) REFERENCES asiento_contable(id_asiento_contable) ON DELETE RESTRICT;
ALTER TABLE ONLY public.movimiento_contable ADD CONSTRAINT movimiento_contable_id_cuenta_contable_fkey FOREIGN KEY (id_cuenta_contable) REFERENCES cuenta_contable(id_cuenta_contable) ON DELETE RESTRICT;
-- movimiento_cuenta
ALTER TABLE ONLY public.movimiento_cuenta ADD CONSTRAINT movimiento_cuenta_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa);
-- movimiento_inventario
ALTER TABLE ONLY public.movimiento_inventario ADD CONSTRAINT fk_movimiento_almacen_destino FOREIGN KEY (id_almacen_destino) REFERENCES almacen(id_almacen);
ALTER TABLE ONLY public.movimiento_inventario ADD CONSTRAINT fk_movimiento_inventario_almacen FOREIGN KEY (id_almacen) REFERENCES almacen(id_almacen);
ALTER TABLE ONLY public.movimiento_inventario ADD CONSTRAINT fk_movimiento_inventario_item FOREIGN KEY (id_item) REFERENCES item(id_item) ON UPDATE CASCADE ON DELETE RESTRICT;
ALTER TABLE ONLY public.movimiento_inventario ADD CONSTRAINT fk_movimiento_inventario_lote FOREIGN KEY (id_lote_serie) REFERENCES item_lote_serie(id_lote_serie);
ALTER TABLE ONLY public.movimiento_inventario ADD CONSTRAINT movimiento_inventario_id_asiento_contable_fkey FOREIGN KEY (id_asiento_contable) REFERENCES asiento_contable(id_asiento_contable) ON DELETE SET NULL;
ALTER TABLE ONLY public.movimiento_inventario ADD CONSTRAINT movimiento_inventario_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
-- nota_credito
ALTER TABLE ONLY public.nota_credito ADD CONSTRAINT nota_credito_id_asiento_contable_fkey FOREIGN KEY (id_asiento_contable) REFERENCES asiento_contable(id_asiento_contable) ON DELETE SET NULL;
ALTER TABLE ONLY public.nota_credito ADD CONSTRAINT nota_credito_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.nota_credito ADD CONSTRAINT nota_credito_id_factura_fkey FOREIGN KEY (id_factura) REFERENCES factura(id_factura) ON DELETE RESTRICT;
ALTER TABLE ONLY public.nota_credito ADD CONSTRAINT nota_credito_id_tercero_fkey FOREIGN KEY (id_tercero) REFERENCES tercero(id_tercero) ON DELETE RESTRICT;
-- nota_credito_linea
ALTER TABLE ONLY public.nota_credito_linea ADD CONSTRAINT nota_credito_linea_id_nota_credito_fkey FOREIGN KEY (id_nota_credito) REFERENCES nota_credito(id_nota_credito) ON DELETE RESTRICT;
-- pago
ALTER TABLE ONLY public.pago ADD CONSTRAINT pago_id_asiento_contable_fkey FOREIGN KEY (id_asiento_contable) REFERENCES asiento_contable(id_asiento_contable) ON DELETE SET NULL;
ALTER TABLE ONLY public.pago ADD CONSTRAINT pago_id_cuenta_bancaria_fkey FOREIGN KEY (id_cuenta_bancaria) REFERENCES cuenta_bancaria(id_cuenta_bancaria) ON DELETE SET NULL;
ALTER TABLE ONLY public.pago ADD CONSTRAINT pago_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.pago ADD CONSTRAINT pago_id_moneda_fkey FOREIGN KEY (id_moneda) REFERENCES moneda(id_moneda) ON DELETE RESTRICT;
ALTER TABLE ONLY public.pago ADD CONSTRAINT pago_id_tercero_fkey FOREIGN KEY (id_tercero) REFERENCES tercero(id_tercero) ON DELETE RESTRICT;
-- pago_factura
ALTER TABLE ONLY public.pago_factura ADD CONSTRAINT pago_factura_id_factura_fkey FOREIGN KEY (id_factura) REFERENCES factura(id_factura) ON DELETE RESTRICT;
ALTER TABLE ONLY public.pago_factura ADD CONSTRAINT pago_factura_id_pago_fkey FOREIGN KEY (id_pago) REFERENCES pago(id_pago) ON DELETE RESTRICT;
-- perfil
ALTER TABLE ONLY public.perfil ADD CONSTRAINT fk_perfil_empresa FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
-- perfil_menu_permiso
ALTER TABLE ONLY public.perfil_menu_permiso ADD CONSTRAINT perfil_menu_permiso_id_item_fkey FOREIGN KEY (id_item) REFERENCES menu_item(id_item);
ALTER TABLE ONLY public.perfil_menu_permiso ADD CONSTRAINT perfil_menu_permiso_id_perfil_fkey FOREIGN KEY (id_perfil) REFERENCES perfil(id_perfil);
-- periodo_contable
ALTER TABLE ONLY public.periodo_contable ADD CONSTRAINT periodo_contable_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.periodo_contable ADD CONSTRAINT periodo_contable_id_usuario_cierre_fkey FOREIGN KEY (id_usuario_cierre) REFERENCES usuario(id_usuario) ON DELETE SET NULL;
-- plan_contable
ALTER TABLE ONLY public.plan_contable ADD CONSTRAINT plan_contable_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.plan_contable ADD CONSTRAINT plan_contable_id_modelo_plan_contable_fkey FOREIGN KEY (id_modelo_plan_contable) REFERENCES modelo_plan_contable(id_modelo_plan_contable) ON DELETE SET NULL;
-- prefactura
ALTER TABLE ONLY public.prefactura ADD CONSTRAINT prefactura_id_cotizacion_fkey FOREIGN KEY (id_cotizacion) REFERENCES cotizacion(id_cotizacion) ON DELETE RESTRICT;
ALTER TABLE ONLY public.prefactura ADD CONSTRAINT prefactura_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.prefactura ADD CONSTRAINT prefactura_id_factura_fkey FOREIGN KEY (id_factura) REFERENCES factura(id_factura) ON DELETE SET NULL;
ALTER TABLE ONLY public.prefactura ADD CONSTRAINT prefactura_id_tercero_fkey FOREIGN KEY (id_tercero) REFERENCES tercero(id_tercero) ON DELETE RESTRICT;
ALTER TABLE ONLY public.prefactura ADD CONSTRAINT prefactura_id_usuario_aprobacion_fkey FOREIGN KEY (id_usuario_aprobacion) REFERENCES usuario(id_usuario) ON DELETE SET NULL;
ALTER TABLE ONLY public.prefactura ADD CONSTRAINT prefactura_id_usuario_creacion_fkey FOREIGN KEY (id_usuario_creacion) REFERENCES usuario(id_usuario) ON DELETE SET NULL;
-- prefactura_factura
ALTER TABLE ONLY public.prefactura_factura ADD CONSTRAINT prefactura_factura_id_factura_fkey FOREIGN KEY (id_factura) REFERENCES factura(id_factura) ON DELETE RESTRICT;
ALTER TABLE ONLY public.prefactura_factura ADD CONSTRAINT prefactura_factura_id_prefactura_fkey FOREIGN KEY (id_prefactura) REFERENCES prefactura(id_prefactura) ON DELETE RESTRICT;
-- prefactura_linea
ALTER TABLE ONLY public.prefactura_linea ADD CONSTRAINT prefactura_linea_id_cotizacion_linea_fkey FOREIGN KEY (id_cotizacion_linea) REFERENCES cotizacion_linea(id_cotizacion_linea) ON DELETE RESTRICT;
ALTER TABLE ONLY public.prefactura_linea ADD CONSTRAINT prefactura_linea_id_prefactura_fkey FOREIGN KEY (id_prefactura) REFERENCES prefactura(id_prefactura) ON DELETE RESTRICT;
-- presupuesto
ALTER TABLE ONLY public.presupuesto ADD CONSTRAINT presupuesto_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.presupuesto ADD CONSTRAINT presupuesto_id_factura_fkey FOREIGN KEY (id_factura) REFERENCES factura(id_factura) ON DELETE SET NULL;
ALTER TABLE ONLY public.presupuesto ADD CONSTRAINT presupuesto_id_tercero_fkey FOREIGN KEY (id_tercero) REFERENCES tercero(id_tercero) ON DELETE RESTRICT;
-- presupuesto_linea
ALTER TABLE ONLY public.presupuesto_linea ADD CONSTRAINT presupuesto_linea_id_presupuesto_fkey FOREIGN KEY (id_presupuesto) REFERENCES presupuesto(id_presupuesto) ON DELETE RESTRICT;
-- provincia
ALTER TABLE ONLY public.provincia ADD CONSTRAINT provincia_id_pais_fkey FOREIGN KEY (id_pais) REFERENCES pais(id_pais) ON DELETE RESTRICT;
-- recepcion
ALTER TABLE ONLY public.recepcion ADD CONSTRAINT fk_recepcion_tercero FOREIGN KEY (id_tercero) REFERENCES tercero(id_tercero);
-- recepcion_detalle
ALTER TABLE ONLY public.recepcion_detalle ADD CONSTRAINT fk_recepcion_detalle_almacen FOREIGN KEY (id_almacen) REFERENCES almacen(id_almacen);
ALTER TABLE ONLY public.recepcion_detalle ADD CONSTRAINT fk_recepcion_detalle_item FOREIGN KEY (id_item) REFERENCES item(id_item);
ALTER TABLE ONLY public.recepcion_detalle ADD CONSTRAINT fk_recepcion_detalle_lote FOREIGN KEY (id_lote_serie) REFERENCES item_lote_serie(id_lote_serie);
ALTER TABLE ONLY public.recepcion_detalle ADD CONSTRAINT fk_recepcion_detalle_recepcion FOREIGN KEY (id_recepcion) REFERENCES recepcion(id_recepcion);
-- retencion
ALTER TABLE ONLY public.retencion ADD CONSTRAINT retencion_id_asiento_contable_fkey FOREIGN KEY (id_asiento_contable) REFERENCES asiento_contable(id_asiento_contable) ON DELETE SET NULL;
ALTER TABLE ONLY public.retencion ADD CONSTRAINT retencion_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.retencion ADD CONSTRAINT retencion_id_tercero_fkey FOREIGN KEY (id_tercero) REFERENCES tercero(id_tercero) ON DELETE RESTRICT;
-- saldo_cuenta
ALTER TABLE ONLY public.saldo_cuenta ADD CONSTRAINT saldo_cuenta_id_cuenta_contable_fkey FOREIGN KEY (id_cuenta_contable) REFERENCES cuenta_contable(id_cuenta_contable) ON DELETE RESTRICT;
ALTER TABLE ONLY public.saldo_cuenta ADD CONSTRAINT saldo_cuenta_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.saldo_cuenta ADD CONSTRAINT saldo_cuenta_id_periodo_contable_fkey FOREIGN KEY (id_periodo_contable) REFERENCES periodo_contable(id_periodo_contable) ON DELETE RESTRICT;
-- socio
ALTER TABLE ONLY public.socio ADD CONSTRAINT fk_socio_rol FOREIGN KEY (id_rol_socio) REFERENCES rol_socio(id_rol_socio);
-- socio_tercero
ALTER TABLE ONLY public.socio_tercero ADD CONSTRAINT fk_socio_tercero_socio FOREIGN KEY (id_socio) REFERENCES socio(id_socio) ON DELETE CASCADE;
ALTER TABLE ONLY public.socio_tercero ADD CONSTRAINT fk_socio_tercero_tercero FOREIGN KEY (id_tercero) REFERENCES tercero(id_tercero);
-- stock_item_almacen
ALTER TABLE ONLY public.stock_item_almacen ADD CONSTRAINT fk_stock_almacen FOREIGN KEY (id_almacen) REFERENCES almacen(id_almacen);
ALTER TABLE ONLY public.stock_item_almacen ADD CONSTRAINT fk_stock_empresa_almacen FOREIGN KEY (id_empresa, id_almacen) REFERENCES almacen(id_empresa, id_almacen);
ALTER TABLE ONLY public.stock_item_almacen ADD CONSTRAINT fk_stock_empresa_item FOREIGN KEY (id_empresa, id_item) REFERENCES item(id_empresa, id_item);
ALTER TABLE ONLY public.stock_item_almacen ADD CONSTRAINT fk_stock_item FOREIGN KEY (id_item) REFERENCES item(id_item);
-- sucursal
ALTER TABLE ONLY public.sucursal ADD CONSTRAINT sucursal_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
-- tercero
ALTER TABLE ONLY public.tercero ADD CONSTRAINT fk_asignado_a FOREIGN KEY (asignado_a) REFERENCES tercero(id_tercero);
ALTER TABLE ONLY public.tercero ADD CONSTRAINT fk_condicion_pago FOREIGN KEY (id_condicion_pago) REFERENCES condicion_pago_catalogo(id_condicion_pago);
ALTER TABLE ONLY public.tercero ADD CONSTRAINT fk_empresa FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa);
ALTER TABLE ONLY public.tercero ADD CONSTRAINT fk_forma_pago FOREIGN KEY (id_forma_pago) REFERENCES forma_pago_catalogo(id_forma_pago);
ALTER TABLE ONLY public.tercero ADD CONSTRAINT fk_pais FOREIGN KEY (id_pais) REFERENCES pais(id_pais);
ALTER TABLE ONLY public.tercero ADD CONSTRAINT fk_sede_central FOREIGN KEY (sede_central) REFERENCES tercero(id_tercero);
ALTER TABLE ONLY public.tercero ADD CONSTRAINT fk_tercero_tamano_empresa FOREIGN KEY (id_tamano_empresa) REFERENCES tamano_empresa(id_tamano_empresa);
ALTER TABLE ONLY public.tercero ADD CONSTRAINT fk_tercero_tipo_entidad FOREIGN KEY (id_tipo_entidad) REFERENCES tipo_entidad_comercial(id_tipo_entidad) ON UPDATE CASCADE ON DELETE SET NULL;
ALTER TABLE ONLY public.tercero ADD CONSTRAINT fk_tipo_tercero FOREIGN KEY (id_tipo_tercero) REFERENCES tipo_tercero_catalogo(id_tipo_tercero);
-- tipo_cambio
ALTER TABLE ONLY public.tipo_cambio ADD CONSTRAINT tipo_cambio_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.tipo_cambio ADD CONSTRAINT tipo_cambio_id_moneda_destino_fkey FOREIGN KEY (id_moneda_destino) REFERENCES moneda(id_moneda) ON DELETE RESTRICT;
ALTER TABLE ONLY public.tipo_cambio ADD CONSTRAINT tipo_cambio_id_moneda_origen_fkey FOREIGN KEY (id_moneda_origen) REFERENCES moneda(id_moneda) ON DELETE RESTRICT;
-- titular_cuenta
ALTER TABLE ONLY public.titular_cuenta ADD CONSTRAINT titular_cuenta_id_pais_fkey FOREIGN KEY (id_pais) REFERENCES pais(id_pais);
-- transferencia_bancaria
ALTER TABLE ONLY public.transferencia_bancaria ADD CONSTRAINT transferencia_bancaria_id_cuenta_destino_fkey FOREIGN KEY (id_cuenta_destino) REFERENCES cuenta_bancaria(id_cuenta_bancaria);
ALTER TABLE ONLY public.transferencia_bancaria ADD CONSTRAINT transferencia_bancaria_id_cuenta_origen_fkey FOREIGN KEY (id_cuenta_origen) REFERENCES cuenta_bancaria(id_cuenta_bancaria);
-- transferencia_stock
ALTER TABLE ONLY public.transferencia_stock ADD CONSTRAINT fk_transferencia_almacen_destino FOREIGN KEY (id_almacen_destino) REFERENCES almacen(id_almacen);
ALTER TABLE ONLY public.transferencia_stock ADD CONSTRAINT fk_transferencia_almacen_origen FOREIGN KEY (id_almacen_origen) REFERENCES almacen(id_almacen);
-- transferencia_stock_detalle
ALTER TABLE ONLY public.transferencia_stock_detalle ADD CONSTRAINT fk_transfer_detalle_item FOREIGN KEY (id_item) REFERENCES item(id_item);
ALTER TABLE ONLY public.transferencia_stock_detalle ADD CONSTRAINT fk_transfer_detalle_lote FOREIGN KEY (id_lote_serie) REFERENCES item_lote_serie(id_lote_serie);
ALTER TABLE ONLY public.transferencia_stock_detalle ADD CONSTRAINT fk_transfer_detalle_transfer FOREIGN KEY (id_transferencia_stock) REFERENCES transferencia_stock(id_transferencia_stock);
-- unidad_medida
ALTER TABLE ONLY public.unidad_medida ADD CONSTRAINT fk_unidad_tipo FOREIGN KEY (id_tipo_unidad) REFERENCES tipo_unidad_medida(id_tipo_unidad);
-- usuario
ALTER TABLE ONLY public.usuario ADD CONSTRAINT usuario_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES empresa(id_empresa) ON DELETE RESTRICT;
ALTER TABLE ONLY public.usuario ADD CONSTRAINT usuario_id_pais_fkey FOREIGN KEY (id_pais) REFERENCES pais(id_pais) ON DELETE SET NULL;
ALTER TABLE ONLY public.usuario ADD CONSTRAINT usuario_id_perfil_fkey FOREIGN KEY (id_perfil) REFERENCES perfil(id_perfil) ON DELETE RESTRICT;
ALTER TABLE ONLY public.usuario ADD CONSTRAINT usuario_id_provincia_fkey FOREIGN KEY (id_provincia) REFERENCES provincia(id_provincia) ON DELETE SET NULL;
ALTER TABLE ONLY public.usuario ADD CONSTRAINT usuario_id_supervisor_fkey FOREIGN KEY (id_supervisor) REFERENCES usuario(id_usuario) ON DELETE SET NULL;
ALTER TABLE ONLY public.usuario ADD CONSTRAINT usuario_id_validador_dias_libres_fkey FOREIGN KEY (id_validador_dias_libres) REFERENCES usuario(id_usuario) ON DELETE SET NULL;
ALTER TABLE ONLY public.usuario ADD CONSTRAINT usuario_id_validador_gastos_fkey FOREIGN KEY (id_validador_gastos) REFERENCES usuario(id_usuario) ON DELETE SET NULL;

-- =============================================================================
-- 7. COMENTARIOS
-- =============================================================================
COMMENT ON COLUMN public.asiento_contable.reversed_entry_id IS 'ID del asiento reverso que invirtió este asiento (solo cuando estado = REVERSED)';
COMMENT ON COLUMN public.asiento_contable.fecha_exportacion IS 'Fecha de exportación a nivel cabecera (opcional)';
COMMENT ON COLUMN public.empresa.decimales_precio IS 'Decimales precio unitario en documentos';
COMMENT ON COLUMN public.empresa.decimales_cantidad IS 'Decimales cantidad';
COMMENT ON COLUMN public.empresa.decimales_total IS 'Decimales totales / IVA / moneda';
COMMENT ON COLUMN public.empresa.pdf_mostrar_ruc IS 'Mostrar RUC en cabecera PDF';
COMMENT ON COLUMN public.empresa.pdf_pie_texto IS 'Texto de pie en PDF (vacío = marca Genie)';
COMMENT ON COLUMN public.empresa.id_formato_papel IS 'Formato papel preferido (catálogo por empresa)';
COMMENT ON TABLE public.empresa_config IS 'Preferencias UI/config por empresa (paneles, alertas, emails)';
COMMENT ON TABLE public.gasto_secuencia IS 'Contador transaccional de numero_gasto por empresa y año calendario (fuente: fecha_gasto).';
COMMENT ON COLUMN public.movimiento_bancario.id_movimiento_reversado IS 'Si NOT NULL: esta fila ES la reversa del movimiento referenciado';
COMMENT ON COLUMN public.movimiento_bancario.id_transferencia_bancaria IS 'FK cabecera; las dos líneas del par comparten el mismo UUID';
COMMENT ON COLUMN public.movimiento_contable.fecha_exportacion IS 'Fecha en que la línea fue exportada al sistema contable externo';
COMMENT ON TABLE public.secuencia_asiento IS 'Secuencia para numeración de asientos por empresa, diario (prefijo) y periodo (año/mes)';
COMMENT ON TABLE public.transferencia_bancaria IS 'Transferencia interna; par atómico en movimiento_bancario. Anulación: estado=false + updated_by/updated_at + reversas.';
