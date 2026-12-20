import { Injectable } from '@nestjs/common';
import { DataSource } from 'typeorm';
import { DonacionFin } from '../dto/modulos-pendientes.dto';
import { PedidoFacturableFin } from '../dto/modulos-pendientes.dto';
import { PrestamoFin } from '../dto/modulos-pendientes.dto';
import { EmpleadoNominaFin, NominaSalarioFin } from '../dto/modulos-pendientes.dto';
import { PagoVarioFin } from '../dto/modulos-pendientes.dto';
import { ImpuestoEspecialFin } from '../dto/modulos-pendientes.dto';
import { EstadisticaFacturaFin, MargenMensualFin, ReporteDocumentoFin } from '../dto/modulos-pendientes.dto';

function fecha(v: unknown): string {
  if (v instanceof Date) return v.toISOString().slice(0, 10);
  if (v == null) return '';
  return String(v).slice(0, 10);
}

function fechaNull(v: unknown): string | null {
  if (v == null) return null;
  return fecha(v);
}

function txt(v: unknown): string | null {
  return v == null ? null : String(v);
}

function money(v: unknown): string {
  return v == null ? '0' : String(v);
}

@Injectable()
export class PendientesLecturaService {
  constructor(private readonly dataSource: DataSource) {}

  async donaciones(idEmpresa: string): Promise<DonacionFin[]> {
    const rows = await this.dataSource.query(
      `SELECT d.*, t.nombre AS tercero_nombre
       FROM donacion d
       INNER JOIN tercero t ON t.id_tercero = d.id_tercero
       WHERE d.id_empresa = $1
       ORDER BY d.fecha DESC, d.created_at DESC`,
      [idEmpresa],
    );
    return rows.map((r: Record<string, unknown>) => ({
      id_donacion: String(r.id_donacion),
      fecha: fecha(r.fecha),
      monto: money(r.monto),
      concepto: txt(r.concepto),
      estado: String(r.estado),
      id_tercero: String(r.id_tercero),
      tercero_nombre: txt(r.tercero_nombre),
    }));
  }

  async pedidos(idEmpresa: string): Promise<PedidoFacturableFin[]> {
    const rows = await this.dataSource.query(
      `SELECT p.*, t.nombre AS tercero_nombre
       FROM pedido_facturable p
       INNER JOIN tercero t ON t.id_tercero = p.id_tercero
       WHERE p.id_empresa = $1
       ORDER BY p.fecha DESC, p.created_at DESC`,
      [idEmpresa],
    );
    return rows.map((r: Record<string, unknown>) => ({
      id_pedido: String(r.id_pedido),
      numero: String(r.numero),
      fecha: fecha(r.fecha),
      descripcion: String(r.descripcion),
      total: money(r.total),
      estado: String(r.estado),
      id_tercero: String(r.id_tercero),
      tercero_nombre: txt(r.tercero_nombre),
      id_factura: txt(r.id_factura),
    }));
  }

  async prestamos(idEmpresa: string): Promise<PrestamoFin[]> {
    const rows = await this.dataSource.query(
      `SELECT p.*, t.nombre AS tercero_nombre
       FROM prestamo p
       INNER JOIN tercero t ON t.id_tercero = p.id_tercero
       WHERE p.id_empresa = $1
       ORDER BY p.fecha_inicio DESC, p.created_at DESC`,
      [idEmpresa],
    );
    return rows.map((r: Record<string, unknown>) => ({
      id_prestamo: String(r.id_prestamo),
      numero: String(r.numero),
      tipo: String(r.tipo),
      capital: money(r.capital),
      tasa_anual: money(r.tasa_anual),
      plazo_meses: Number(r.plazo_meses),
      cuota_mensual: money(r.cuota_mensual),
      saldo: money(r.saldo),
      fecha_inicio: fecha(r.fecha_inicio),
      estado: String(r.estado),
      id_tercero: String(r.id_tercero),
      tercero_nombre: txt(r.tercero_nombre),
    }));
  }

  async empleados(idEmpresa: string): Promise<EmpleadoNominaFin[]> {
    const rows = await this.dataSource.query(
      `SELECT id_usuario, nombre_completo, salario, puesto_trabajo
       FROM usuario
       WHERE id_empresa = $1 AND es_empleado = true AND estado = true
       ORDER BY nombre_completo ASC`,
      [idEmpresa],
    );
    return rows.map((r: Record<string, unknown>) => ({
      id_usuario: String(r.id_usuario),
      nombre_completo: txt(r.nombre_completo),
      salario: txt(r.salario),
      puesto_trabajo: txt(r.puesto_trabajo),
    }));
  }

  async nominas(idEmpresa: string): Promise<NominaSalarioFin[]> {
    const rows = await this.dataSource.query(
      `SELECT n.*, COALESCE(u.nombre_completo, u.username) AS empleado_nombre
       FROM nomina_salario n
       INNER JOIN usuario u ON u.id_usuario = n.id_usuario
       WHERE n.id_empresa = $1
       ORDER BY n.periodo DESC, empleado_nombre ASC`,
      [idEmpresa],
    );
    return rows.map((r: Record<string, unknown>) => ({
      id_nomina: String(r.id_nomina),
      id_usuario: String(r.id_usuario),
      empleado_nombre: txt(r.empleado_nombre),
      periodo: String(r.periodo),
      monto_bruto: money(r.monto_bruto),
      monto_neto: money(r.monto_neto),
      fecha_pago: fechaNull(r.fecha_pago),
      estado: String(r.estado),
    }));
  }

  async pagosVarios(idEmpresa: string): Promise<PagoVarioFin[]> {
    const rows = await this.dataSource.query(
      `SELECT p.*, t.nombre AS tercero_nombre
       FROM pago_vario p
       LEFT JOIN tercero t ON t.id_tercero = p.id_tercero
       WHERE p.id_empresa = $1
       ORDER BY p.fecha DESC, p.created_at DESC`,
      [idEmpresa],
    );
    return rows.map((r: Record<string, unknown>) => ({
      id_pago_vario: String(r.id_pago_vario),
      numero: String(r.numero),
      tipo: String(r.tipo),
      fecha: fecha(r.fecha),
      monto: money(r.monto),
      concepto: txt(r.concepto),
      estado: String(r.estado),
      tercero_nombre: txt(r.tercero_nombre),
    }));
  }

  async impuestos(idEmpresa: string, codigo: string): Promise<ImpuestoEspecialFin[]> {
    const rows = await this.dataSource.query(
      `SELECT * FROM impuesto_especial
       WHERE id_empresa = $1 AND codigo = $2
       ORDER BY periodo DESC`,
      [idEmpresa, codigo],
    );
    return rows.map((r: Record<string, unknown>) => ({
      id_impuesto_especial: String(r.id_impuesto_especial),
      codigo: String(r.codigo),
      periodo: String(r.periodo),
      base: money(r.base),
      tasa: money(r.tasa),
      monto: money(r.monto),
      estado: String(r.estado),
    }));
  }

  async estadisticas(idEmpresa: string, esCliente: boolean): Promise<EstadisticaFacturaFin[]> {
    const rol = esCliente ? 't.cliente = true' : 't.proveedor = true';
    const rows = await this.dataSource.query(
      `SELECT to_char(f.fecha_factura, 'YYYY-MM') AS periodo,
              f.estado,
              COUNT(*)::int AS cantidad,
              COALESCE(SUM(f.total_factura), 0) AS total,
              COALESCE(SUM(f.total_impuestos), 0) AS impuestos
       FROM factura f
       INNER JOIN tercero t ON t.id_tercero = f.id_tercero
       WHERE f.id_empresa = $1
         AND ${rol}
         AND f.tipo_factura <> 'plantilla'
       GROUP BY 1, 2
       ORDER BY 1 DESC, 2`,
      [idEmpresa],
    );
    return rows.map((r: Record<string, unknown>) => ({
      periodo: String(r.periodo),
      estado: String(r.estado),
      cantidad: Number(r.cantidad),
      total: money(r.total),
      impuestos: money(r.impuestos),
    }));
  }

  async margenes(idEmpresa: string): Promise<MargenMensualFin[]> {
    const rows = await this.dataSource.query(
      `SELECT periodo,
              SUM(ventas) AS ventas,
              SUM(compras) AS compras,
              SUM(ventas) - SUM(compras) AS margen
       FROM (
         SELECT to_char(f.fecha_factura, 'YYYY-MM') AS periodo,
                COALESCE(f.total_factura, 0) AS ventas,
                0::numeric AS compras
         FROM factura f
         INNER JOIN tercero t ON t.id_tercero = f.id_tercero
         WHERE f.id_empresa = $1
           AND t.cliente = true
           AND f.estado = 'VALIDADA'
           AND f.tipo_factura <> 'plantilla'
         UNION ALL
         SELECT to_char(f.fecha_factura, 'YYYY-MM'),
                0::numeric,
                COALESCE(f.total_factura, 0)
         FROM factura f
         INNER JOIN tercero t ON t.id_tercero = f.id_tercero
         WHERE f.id_empresa = $1
           AND t.proveedor = true
           AND f.estado = 'VALIDADA'
           AND f.tipo_factura <> 'plantilla'
       ) s
       GROUP BY periodo
       ORDER BY periodo DESC`,
      [idEmpresa],
    );
    return rows.map((r: Record<string, unknown>) => ({
      periodo: String(r.periodo),
      ventas: money(r.ventas),
      compras: money(r.compras),
      margen: money(r.margen),
    }));
  }

  async reporteDocumentos(idEmpresa: string, clase: string): Promise<ReporteDocumentoFin[]> {
    const normal = (r: Record<string, unknown>): ReporteDocumentoFin => ({
      id: String(r.id),
      numero: txt(r.numero),
      fecha: fecha(r.fecha),
      tercero_nombre: txt(r.tercero_nombre),
      tipo: String(r.tipo),
      estado: String(r.estado),
      total: money(r.total),
      referencia: txt(r.referencia),
    });

    if (clase === 'CREDITO') {
      const rows = await this.dataSource.query(
        `SELECT id, numero, fecha, tercero_nombre, tipo, estado, total, referencia FROM (
           SELECT n.id_nota_credito AS id, n.numero_nota AS numero, n.fecha_nota AS fecha,
                  t.nombre AS tercero_nombre, 'CREDITO' AS tipo, n.estado, n.total_nota AS total,
                  f.numero_factura AS referencia, n.created_at
           FROM nota_credito n
           INNER JOIN tercero t ON t.id_tercero = n.id_tercero
           INNER JOIN factura f ON f.id_factura = n.id_factura
           WHERE n.id_empresa = $1 AND n.tipo_nota = 'CREDITO'
           UNION ALL
           SELECT f.id_factura, f.numero_factura, f.fecha_factura, t.nombre, f.tipo_factura,
                  f.estado, COALESCE(f.total_factura, 0), NULL::varchar, f.created_at
           FROM factura f
           INNER JOIN tercero t ON t.id_tercero = f.id_tercero
           WHERE f.id_empresa = $1 AND f.tipo_factura IN ('abono', 'rectificativa')
         ) s
         ORDER BY fecha DESC, created_at DESC`,
        [idEmpresa],
      );
      return rows.map(normal);
    }

    if (clase === 'DEBITO') {
      const rows = await this.dataSource.query(
        `SELECT n.id_nota_credito AS id, n.numero_nota AS numero, n.fecha_nota AS fecha,
                t.nombre AS tercero_nombre, 'DEBITO' AS tipo, n.estado,
                n.total_nota AS total, f.numero_factura AS referencia
         FROM nota_credito n
         INNER JOIN tercero t ON t.id_tercero = n.id_tercero
         INNER JOIN factura f ON f.id_factura = n.id_factura
         WHERE n.id_empresa = $1 AND n.tipo_nota = 'DEBITO'
         ORDER BY n.fecha_nota DESC, n.created_at DESC`,
        [idEmpresa],
      );
      return rows.map(normal);
    }

    const rows = await this.dataSource.query(
      `SELECT f.id_factura AS id, f.numero_factura AS numero, f.fecha_factura AS fecha,
              t.nombre AS tercero_nombre, f.tipo_factura AS tipo, f.estado,
              COALESCE(f.total_factura, 0) AS total, NULL::varchar AS referencia
       FROM factura f
       INNER JOIN tercero t ON t.id_tercero = f.id_tercero
       WHERE f.id_empresa = $1
         AND f.tipo_factura IN ('estandar', 'anticipo')
       ORDER BY f.fecha_factura DESC, f.created_at DESC`,
      [idEmpresa],
    );
    return rows.map(normal);
  }
}
