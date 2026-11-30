import { PedidoProveedorService } from './pedido-proveedor.service';

describe('PedidoProveedorService (multiempresa / lectura)', () => {
  const empA = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
  const empB = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
  const pedidoId = '11111111-1111-1111-1111-111111111111';

  let service: PedidoProveedorService;
  let qb: {
    where: jest.Mock;
    andWhere: jest.Mock;
    leftJoinAndSelect: jest.Mock;
    orderBy: jest.Mock;
    addOrderBy: jest.Mock;
    getMany: jest.Mock;
    getOne: jest.Mock;
  };
  let repo: { createQueryBuilder: jest.Mock };

  beforeEach(() => {
    qb = {
      where: jest.fn().mockReturnThis(),
      andWhere: jest.fn().mockReturnThis(),
      leftJoinAndSelect: jest.fn().mockReturnThis(),
      orderBy: jest.fn().mockReturnThis(),
      addOrderBy: jest.fn().mockReturnThis(),
      getMany: jest.fn().mockResolvedValue([]),
      getOne: jest.fn().mockResolvedValue(null),
    };
    repo = {
      createQueryBuilder: jest.fn().mockReturnValue(qb),
    };
    service = new PedidoProveedorService(repo as any);
  });

  it('findAll siempre filtra por id_empresa', async () => {
    await service.findAll(empA);
    expect(qb.where).toHaveBeenCalledWith('p.id_empresa = :id_empresa', {
      id_empresa: empA,
    });
    expect(qb.getMany).toHaveBeenCalled();
  });

  it('filtro estado_pedido no elimina WHERE id_empresa', async () => {
    await service.findAll(empA, 'BORRADOR');
    expect(qb.where).toHaveBeenCalledWith('p.id_empresa = :id_empresa', {
      id_empresa: empA,
    });
    expect(qb.andWhere).toHaveBeenCalledWith(
      'p.estado_pedido = :estado_pedido',
      { estado_pedido: 'BORRADOR' },
    );
  });

  it('findOne cross-company → null', async () => {
    qb.getOne.mockResolvedValue(null);
    const result = await service.findOne(pedidoId, empB);
    expect(result).toBeNull();
    expect(qb.where).toHaveBeenCalledWith(
      'p.id_pedido_proveedor = :id_pedido_proveedor',
      { id_pedido_proveedor: pedidoId },
    );
    expect(qb.andWhere).toHaveBeenCalledWith('p.id_empresa = :id_empresa', {
      id_empresa: empB,
    });
  });

  it('findOne carga líneas con join + filtro empresa', async () => {
    const fake = {
      id_pedido_proveedor: pedidoId,
      id_empresa: empA,
      lineas: [{ orden: 1 }],
    };
    qb.getOne.mockResolvedValue(fake);
    const result = await service.findOne(pedidoId, empA);
    expect(result).toBe(fake);
    expect(qb.leftJoinAndSelect).toHaveBeenCalledWith('p.lineas', 'l');
    expect(qb.orderBy).toHaveBeenCalledWith('l.orden', 'ASC');
  });
});
