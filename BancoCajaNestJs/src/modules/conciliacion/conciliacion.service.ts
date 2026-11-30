import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { ConciliacionBancaria } from './entities/conciliacion-bancaria.entity';
import { MovimientoBancario } from '../movimiento-bancario/entities/movimiento-bancario.entity';

@Injectable()
export class ConciliacionService {
  constructor(
    @InjectRepository(ConciliacionBancaria)
    private readonly concRepo: Repository<ConciliacionBancaria>,
    @InjectRepository(MovimientoBancario)
    private readonly movRepo: Repository<MovimientoBancario>,
  ) {}

  findByCuentaPeriodo(
    id_empresa: string,
    id_cuenta_bancaria: string,
    id_periodo_contable: string,
  ): Promise<ConciliacionBancaria | null> {
    return this.concRepo.findOne({
      where: { id_empresa, id_cuenta_bancaria, id_periodo_contable },
    });
  }

  listByEmpresa(id_empresa: string): Promise<ConciliacionBancaria[]> {
    return this.concRepo.find({
      where: { id_empresa },
      order: { updated_at: 'DESC' },
    });
  }

  async movimientosParaPeriodo(
    id_empresa: string,
    id_cuenta_bancaria: string,
    fecha_inicio: string,
    fecha_fin: string,
  ): Promise<MovimientoBancario[]> {
    return this.movRepo
      .createQueryBuilder('m')
      .where('m.id_empresa = :id_empresa', { id_empresa })
      .andWhere('m.id_cuenta_bancaria = :id_cuenta_bancaria', { id_cuenta_bancaria })
      .andWhere('m.fecha_movimiento >= :fecha_inicio', { fecha_inicio })
      .andWhere('m.fecha_movimiento <= :fecha_fin', { fecha_fin })
      .andWhere(
        `NOT EXISTS (
          SELECT 1 FROM movimiento_bancario rev
          WHERE rev.id_movimiento_reversado = m.id_movimiento_bancario
        )`,
      )
      .orderBy('m.fecha_movimiento', 'ASC')
      .addOrderBy('m.created_at', 'ASC')
      .getMany();
  }
}
