import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { PedidoProveedor } from './entities/pedido-proveedor.entity';

@Injectable()
export class PedidoProveedorService {
  constructor(
    @InjectRepository(PedidoProveedor)
    private readonly pedidoRepo: Repository<PedidoProveedor>,
  ) {}

  /**
   * Listado por empresa (obligatorio). Sin líneas (evita N+1).
   * Filtro opcional estado_pedido NUNCA elimina el WHERE id_empresa.
   */
  findAll(
    id_empresa: string,
    estado_pedido?: string,
  ): Promise<PedidoProveedor[]> {
    const qb = this.pedidoRepo
      .createQueryBuilder('p')
      .where('p.id_empresa = :id_empresa', { id_empresa })
      .andWhere('p.estado = true')
      .orderBy('p.fecha_pedido', 'DESC')
      .addOrderBy('p.created_at', 'DESC');

    if (estado_pedido) {
      qb.andWhere('p.estado_pedido = :estado_pedido', { estado_pedido });
    }

    return qb.getMany();
  }

  /**
   * Detalle seguro: id + id_empresa. Cross-company → null.
   * Incluye líneas ordenadas por orden ASC.
   */
  async findOne(
    id_pedido_proveedor: string,
    id_empresa: string,
  ): Promise<PedidoProveedor | null> {
    const pedido = await this.pedidoRepo
      .createQueryBuilder('p')
      .leftJoinAndSelect('p.lineas', 'l')
      .where('p.id_pedido_proveedor = :id_pedido_proveedor', {
        id_pedido_proveedor,
      })
      .andWhere('p.id_empresa = :id_empresa', { id_empresa })
      .orderBy('l.orden', 'ASC')
      .getOne();

    return pedido ?? null;
  }
}
