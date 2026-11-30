import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { Recepcion } from './entities/recepcion.entity';

@Injectable()
export class RecepcionService {
  constructor(
    @InjectRepository(Recepcion)
    private readonly recepcionRepo: Repository<Recepcion>,
  ) {}

  /**
   * Listado por empresa. Filtros opcionales modulo_origen / id_origen.
   */
  findAll(
    id_empresa: string,
    modulo_origen?: string,
    id_origen?: string,
  ): Promise<Recepcion[]> {
    const qb = this.recepcionRepo
      .createQueryBuilder('r')
      .where('r.id_empresa = :id_empresa', { id_empresa })
      .andWhere('r.estado = true')
      .orderBy('r.fecha_recepcion', 'DESC');

    if (modulo_origen) {
      qb.andWhere('r.modulo_origen = :modulo_origen', { modulo_origen });
    }
    if (id_origen) {
      qb.andWhere('r.id_origen = :id_origen', { id_origen });
    }

    return qb.getMany();
  }

  findOne(
    id_recepcion: string,
    id_empresa: string,
  ): Promise<Recepcion | null> {
    return this.recepcionRepo.findOne({
      where: { id_recepcion, id_empresa },
    });
  }
}
