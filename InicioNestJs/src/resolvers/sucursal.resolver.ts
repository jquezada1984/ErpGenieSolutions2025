import { Resolver, Query, Args, ID } from '@nestjs/graphql';
import { Sucursal } from '../entities/sucursal.entity';
import { SucursalListDto } from '../dto/sucursal-list.dto';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';

@Resolver(() => Sucursal)
export class SucursalResolver {
  constructor(
    @InjectRepository(Sucursal)
    private sucursalRepository: Repository<Sucursal>,
  ) {}

  @Query(() => [SucursalListDto])
  async sucursales(): Promise<SucursalListDto[]> {
    console.log('🔍 Query sucursales ejecutada');
    try {
      const sucursales = await this.sucursalRepository
        .createQueryBuilder('sucursal')
        .leftJoinAndSelect('sucursal.empresa', 'empresa')
        .orderBy('sucursal.nombre', 'ASC')
        .getMany();
      
      console.log(`✅ ${sucursales.length} sucursales encontradas`);
      return sucursales;
    } catch (error) {
      console.error('❌ Error en query sucursales:', error);
      throw error;
    }
  }

  @Query(() => Sucursal, { nullable: true })
  async sucursal(@Args('id_sucursal', { type: () => ID }) id_sucursal: string): Promise<Sucursal | null> {
    console.log('🔍 Query sucursal ejecutada para ID:', id_sucursal);
    try {
      const sucursal = await this.sucursalRepository
        .createQueryBuilder('sucursal')
        .leftJoinAndSelect('sucursal.empresa', 'empresa')
        .where('sucursal.id_sucursal = :id', { id: id_sucursal })
        .getOne();
      
      if (sucursal) {
        console.log('✅ Sucursal encontrada:', {
          id_sucursal: sucursal.id_sucursal,
          nombre: sucursal.nombre,
          direccion: sucursal.direccion,
          telefono: sucursal.telefono,
          estado: sucursal.estado,
          codigo_establecimiento: sucursal.codigo_establecimiento,
          empresa: sucursal.empresa ? {
            id_empresa: sucursal.empresa.id_empresa,
            nombre: sucursal.empresa.nombre
          } : null
        });
      } else {
        console.log('❌ Sucursal no encontrada');
      }
      
      return sucursal;
    } catch (error) {
      console.error('❌ Error en query sucursal:', error);
      throw error;
    }
  }

  @Query(() => [SucursalListDto])
  async sucursalesPorEmpresa(@Args('id_empresa', { type: () => ID }) id_empresa: string): Promise<SucursalListDto[]> {
    console.log('🔍 Query sucursalesPorEmpresa ejecutada para empresa:', id_empresa);
    try {
      const sucursales = await this.sucursalRepository
        .createQueryBuilder('sucursal')
        .leftJoinAndSelect('sucursal.empresa', 'empresa')
        .where('sucursal.id_empresa = :id_empresa', { id_empresa })
        .andWhere('sucursal.estado = :estado', { estado: true })
        .orderBy('sucursal.nombre', 'ASC')
        .getMany();
      
      console.log(`✅ ${sucursales.length} sucursales encontradas para empresa ${id_empresa}`);
      return sucursales;
    } catch (error) {
      console.error('❌ Error en query sucursalesPorEmpresa:', error);
      throw error;
    }
  }
}
