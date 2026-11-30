import { Entity, PrimaryColumn, Column } from 'typeorm';
import { Field, ID, ObjectType } from '@nestjs/graphql';

/** Catálogo tipo ítem (PRODUCT, SERVICE, …). */
@ObjectType()
@Entity('tipo_item_catalogo')
export class TipoItemCatalogo {
  @Field(() => ID)
  @PrimaryColumn('uuid', { name: 'id_tipo_item' })
  id_tipo_item: string;

  @Field()
  @Column({ type: 'varchar', length: 50 })
  codigo: string;
}
