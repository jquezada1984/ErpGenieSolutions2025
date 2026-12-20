-- Comercial MVP: pedido a proveedor + líneas
-- Enlaza con recepcion existente vía modulo_origen = 'PEDIDO_PROVEEDOR'

CREATE TABLE IF NOT EXISTS public.pedido_proveedor (
  id_pedido_proveedor uuid DEFAULT gen_random_uuid() NOT NULL,
  id_empresa uuid NOT NULL,
  numero character varying(50) NOT NULL,
  id_tercero uuid NOT NULL,
  fecha_pedido date NOT NULL DEFAULT CURRENT_DATE,
  fecha_entrega_prevista date,
  estado_pedido character varying(30) NOT NULL DEFAULT 'BORRADOR',
  subtotal numeric(15,2) NOT NULL DEFAULT 0,
  total_impuestos numeric(15,2) NOT NULL DEFAULT 0,
  total numeric(15,2) NOT NULL DEFAULT 0,
  nota_publica text,
  nota_interna text,
  created_by uuid,
  updated_by uuid,
  created_at timestamp without time zone NOT NULL DEFAULT now(),
  updated_at timestamp without time zone NOT NULL DEFAULT now(),
  estado boolean NOT NULL DEFAULT true,
  CONSTRAINT pedido_proveedor_pkey PRIMARY KEY (id_pedido_proveedor),
  CONSTRAINT uq_pedido_proveedor_empresa_numero UNIQUE (id_empresa, numero)
);

CREATE TABLE IF NOT EXISTS public.pedido_proveedor_linea (
  id_pedido_proveedor_linea uuid DEFAULT gen_random_uuid() NOT NULL,
  id_pedido_proveedor uuid NOT NULL,
  id_item uuid,
  descripcion character varying(500) NOT NULL,
  cantidad numeric(12,3) NOT NULL DEFAULT 1,
  precio_unitario numeric(15,4) NOT NULL DEFAULT 0,
  cantidad_recibida numeric(12,3) NOT NULL DEFAULT 0,
  orden integer NOT NULL DEFAULT 1,
  created_by uuid,
  updated_by uuid,
  created_at timestamp without time zone NOT NULL DEFAULT now(),
  updated_at timestamp without time zone NOT NULL DEFAULT now(),
  estado boolean NOT NULL DEFAULT true,
  CONSTRAINT pedido_proveedor_linea_pkey PRIMARY KEY (id_pedido_proveedor_linea),
  CONSTRAINT fk_pedido_proveedor_linea_cab
    FOREIGN KEY (id_pedido_proveedor)
    REFERENCES public.pedido_proveedor(id_pedido_proveedor)
);

CREATE INDEX IF NOT EXISTS ix_pedido_proveedor_empresa
  ON public.pedido_proveedor (id_empresa);

CREATE INDEX IF NOT EXISTS ix_pedido_proveedor_estado
  ON public.pedido_proveedor (id_empresa, estado_pedido);

CREATE INDEX IF NOT EXISTS ix_pedido_proveedor_linea_pedido
  ON public.pedido_proveedor_linea (id_pedido_proveedor);
