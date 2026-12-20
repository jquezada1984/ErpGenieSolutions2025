import { Test, TestingModule } from '@nestjs/testing';
import { DataSource } from 'typeorm';
import { PendientesLecturaService } from './pendientes-lectura.service';

describe('PendientesLecturaService', () => {
  let service: PendientesLecturaService;
  const query = jest.fn();

  beforeEach(async () => {
    jest.clearAllMocks();
    const module: TestingModule = await Test.createTestingModule({
      providers: [PendientesLecturaService, { provide: DataSource, useValue: { query } }],
    }).compile();
    service = module.get(PendientesLecturaService);
  });

  it('reporte de facturas excluye plantillas y notas en el SQL', async () => {
    query.mockResolvedValue([
      {
        id: 'f1',
        numero: 'FC-2026-000001',
        fecha: '2026-10-01',
        tercero_nombre: 'Cliente',
        tipo: 'estandar',
        estado: 'VALIDADA',
        total: '100.00',
        referencia: null,
      },
    ]);

    const rows = await service.reporteDocumentos('emp-1', 'FACTURA');

    expect(rows).toEqual([
      {
        id: 'f1',
        numero: 'FC-2026-000001',
        fecha: '2026-10-01',
        tercero_nombre: 'Cliente',
        tipo: 'estandar',
        estado: 'VALIDADA',
        total: '100.00',
        referencia: null,
      },
    ]);
    const sql = String(query.mock.calls[0][0]);
    expect(sql).toContain("tipo_factura IN ('estandar', 'anticipo')");
    expect(query.mock.calls[0][1]).toEqual(['emp-1']);
  });

  it('reporte de crédito consulta notas y abonos', async () => {
    query.mockResolvedValue([]);
    await service.reporteDocumentos('emp-2', 'CREDITO');
    const sql = String(query.mock.calls[0][0]);
    expect(sql).toContain("n.tipo_nota = 'CREDITO'");
    expect(sql).toContain("'abono', 'rectificativa'");
  });

  it('reporte de débito filtra tipo DEBITO', async () => {
    query.mockResolvedValue([]);
    await service.reporteDocumentos('emp-3', 'DEBITO');
    const sql = String(query.mock.calls[0][0]);
    expect(sql).toContain("n.tipo_nota = 'DEBITO'");
    expect(sql).not.toContain('rectificativa');
  });

  it('formatea fecha Date y monto nulo en donaciones', async () => {
    query.mockResolvedValue([
      {
        id_donacion: 'd1',
        fecha: new Date('2026-03-15T00:00:00.000Z'),
        monto: null,
        concepto: null,
        estado: 'BORRADOR',
        id_tercero: 't1',
        tercero_nombre: 'Ana',
      },
    ]);
    const rows = await service.donaciones('emp-1');
    expect(rows[0].fecha).toBe('2026-03-15');
    expect(rows[0].monto).toBe('0');
    expect(rows[0].concepto).toBeNull();
  });
});
