import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { Remesa } from './entities/remesa.entity';

@Injectable()
export class RemesaService {
  constructor(
    @InjectRepository(Remesa)
    private readonly remesaRepo: Repository<Remesa>,
  ) {}

  listByEmpresa(id_empresa: string): Promise<Remesa[]> {
    return this.remesaRepo.find({
      where: { id_empresa },
      relations: ['pagos'],
      order: { fecha: 'DESC', created_at: 'DESC' },
    });
  }

  async findOne(id_remesa: string, id_empresa?: string): Promise<Remesa> {
    const where: Record<string, string> = { id_remesa };
    if (id_empresa) where.id_empresa = id_empresa;
    const remesa = await this.remesaRepo.findOne({
      where,
      relations: ['pagos'],
    });
    if (!remesa) throw new NotFoundException('Remesa no encontrada');
    return remesa;
  }
}
