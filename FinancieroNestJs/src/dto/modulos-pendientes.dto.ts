import { Field, ID, Int, ObjectType } from '@nestjs/graphql';

@ObjectType()
export class DonacionFin {
  @Field(() => ID)
  id_donacion: string;

  @Field()
  fecha: string;

  @Field()
  monto: string;

  @Field(() => String, { nullable: true })
  concepto: string | null;

  @Field()
  estado: string;

  @Field()
  id_tercero: string;

  @Field(() => String, { nullable: true })
  tercero_nombre: string | null;
}

@ObjectType()
export class PedidoFacturableFin {
  @Field(() => ID)
  id_pedido: string;

  @Field()
  numero: string;

  @Field()
  fecha: string;

  @Field()
  descripcion: string;

  @Field()
  total: string;

  @Field()
  estado: string;

  @Field()
  id_tercero: string;

  @Field(() => String, { nullable: true })
  tercero_nombre: string | null;

  @Field(() => ID, { nullable: true })
  id_factura: string | null;
}

@ObjectType()
export class PrestamoFin {
  @Field(() => ID)
  id_prestamo: string;

  @Field()
  numero: string;

  @Field()
  tipo: string;

  @Field()
  capital: string;

  @Field()
  tasa_anual: string;

  @Field(() => Int)
  plazo_meses: number;

  @Field()
  cuota_mensual: string;

  @Field()
  saldo: string;

  @Field()
  fecha_inicio: string;

  @Field()
  estado: string;

  @Field()
  id_tercero: string;

  @Field(() => String, { nullable: true })
  tercero_nombre: string | null;
}

@ObjectType()
export class EmpleadoNominaFin {
  @Field(() => ID)
  id_usuario: string;

  @Field(() => String, { nullable: true })
  nombre_completo: string | null;

  @Field(() => String, { nullable: true })
  salario: string | null;

  @Field(() => String, { nullable: true })
  puesto_trabajo: string | null;
}

@ObjectType()
export class NominaSalarioFin {
  @Field(() => ID)
  id_nomina: string;

  @Field()
  id_usuario: string;

  @Field(() => String, { nullable: true })
  empleado_nombre: string | null;

  @Field()
  periodo: string;

  @Field()
  monto_bruto: string;

  @Field()
  monto_neto: string;

  @Field(() => String, { nullable: true })
  fecha_pago: string | null;

  @Field()
  estado: string;
}

@ObjectType()
export class PagoVarioFin {
  @Field(() => ID)
  id_pago_vario: string;

  @Field()
  numero: string;

  @Field()
  tipo: string;

  @Field()
  fecha: string;

  @Field()
  monto: string;

  @Field(() => String, { nullable: true })
  concepto: string | null;

  @Field()
  estado: string;

  @Field(() => String, { nullable: true })
  tercero_nombre: string | null;
}

@ObjectType()
export class ImpuestoEspecialFin {
  @Field(() => ID)
  id_impuesto_especial: string;

  @Field()
  codigo: string;

  @Field()
  periodo: string;

  @Field()
  base: string;

  @Field()
  tasa: string;

  @Field()
  monto: string;

  @Field()
  estado: string;
}

@ObjectType()
export class EstadisticaFacturaFin {
  @Field()
  periodo: string;

  @Field()
  estado: string;

  @Field(() => Int)
  cantidad: number;

  @Field()
  total: string;

  @Field()
  impuestos: string;
}

@ObjectType()
export class MargenMensualFin {
  @Field()
  periodo: string;

  @Field()
  ventas: string;

  @Field()
  compras: string;

  @Field()
  margen: string;
}

@ObjectType()
export class ReporteDocumentoFin {
  @Field(() => ID)
  id: string;

  @Field(() => String, { nullable: true })
  numero: string | null;

  @Field()
  fecha: string;

  @Field(() => String, { nullable: true })
  tercero_nombre: string | null;

  @Field()
  tipo: string;

  @Field()
  estado: string;

  @Field()
  total: string;

  @Field(() => String, { nullable: true })
  referencia: string | null;
}
