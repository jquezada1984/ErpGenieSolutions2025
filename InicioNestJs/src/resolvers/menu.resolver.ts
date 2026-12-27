import { Resolver, Query, Args, ID } from '@nestjs/graphql';
import { MenuSeccion, MenuItem } from '../entities/menu.entity';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';

@Resolver(() => MenuSeccion)
export class MenuSeccionResolver {
  constructor(
    @InjectRepository(MenuSeccion)
    private menuSeccionRepository: Repository<MenuSeccion>,
  ) {}

  @Query(() => [MenuSeccion])
  async secciones(): Promise<MenuSeccion[]> {
    return this.menuSeccionRepository.find({
      order: { orden: 'ASC' }
    });
  }

  @Query(() => MenuSeccion, { nullable: true })
  async seccion(@Args('id_seccion', { type: () => ID }) id_seccion: string): Promise<MenuSeccion | null> {
    return this.menuSeccionRepository.findOne({ 
      where: { id_seccion },
      relations: ['items']
    });
  }
}

@Resolver(() => MenuItem)
export class MenuItemResolver {
  constructor(
    @InjectRepository(MenuItem)
    private menuItemRepository: Repository<MenuItem>,
  ) {}

  @Query(() => [MenuItem])
  async items(): Promise<MenuItem[]> {
    return this.menuItemRepository.find({
      relations: ['seccion'],
      order: { orden: 'ASC' }
    });
  }

  @Query(() => MenuItem, { nullable: true })
  async item(@Args('id_item', { type: () => ID }) id_item: string): Promise<MenuItem | null> {
    return this.menuItemRepository.findOne({ 
      where: { id_item },
      relations: ['seccion', 'parent', 'subitems']
    });
  }

  @Query(() => [MenuItem])
  async itemsPorSeccion(@Args('id_seccion', { type: () => ID }) id_seccion: string): Promise<MenuItem[]> {
    return this.menuItemRepository
      .createQueryBuilder('item')
      .leftJoinAndSelect('item.subitems', 'subitems')
      .where('item.id_seccion = :id_seccion', { id_seccion })
      .orderBy('item.parent_id', 'ASC', 'NULLS FIRST')
      .addOrderBy('item.orden', 'ASC')
      .getMany();
  }
}
