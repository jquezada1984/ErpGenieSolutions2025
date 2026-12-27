import { Resolver, Query, Args, ID } from '@nestjs/graphql';
import { Perfil } from '../entities/perfil.entity';
import { PerfilListDto } from '../dto/perfil-list.dto';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';

@Resolver(() => Perfil)
export class PerfilResolver {
  constructor(
    @InjectRepository(Perfil)
    private perfilRepository: Repository<Perfil>,
  ) {}

  @Query(() => [PerfilListDto])
  async perfiles(): Promise<PerfilListDto[]> {
    try {
      const perfiles = await this.perfilRepository
        .createQueryBuilder('perfil')
        .leftJoinAndSelect('perfil.empresa', 'empresa')
        .orderBy('perfil.nombre', 'ASC')
        .getMany();
      
      return perfiles;
    } catch (error) {
      throw error;
    }
  }

  @Query(() => Perfil, { nullable: true })
  async perfil(@Args('id_perfil', { type: () => ID }) id_perfil: string): Promise<Perfil | null> {
    try {
      const perfil = await this.perfilRepository
        .createQueryBuilder('perfil')
        .leftJoinAndSelect('perfil.empresa', 'empresa')
        .where('perfil.id_perfil = :id', { id: id_perfil })
        .getOne();
      
      return perfil;
    } catch (error) {
      throw error;
    }
  }

  @Query(() => [PerfilListDto])
  async perfilesPorEmpresa(@Args('id_empresa', { type: () => ID }) id_empresa: string): Promise<PerfilListDto[]> {
    try {
      const perfiles = await this.perfilRepository
        .createQueryBuilder('perfil')
        .leftJoinAndSelect('perfil.empresa', 'empresa')
        .where('perfil.id_empresa = :id_empresa', { id_empresa })
        .andWhere('perfil.estado = :estado', { estado: true })
        .orderBy('perfil.nombre', 'ASC')
        .getMany();
      
      return perfiles;
    } catch (error) {
      throw error;
    }
  }
} 