import {
  Column,
  Entity,
  OneToMany,
  PrimaryGeneratedColumn,
} from 'typeorm';
import {
  Field,
  Float,
  ID,
  ObjectType,
  GraphQLISODateTime,
} from '@nestjs/graphql';
import { PedidoProveedorLinea } from './pedido-proveedor-linea.entity';

@ObjectType()
@Entity({ name: 'pedido_proveedor', schema: 'public' })
export class PedidoProveedor {
  @Field(() => ID)
  @PrimaryGeneratedColumn('uuid')
  id_pedido_proveedor: string;

  @Field(() => ID)
  @Column({ type: 'uuid' })
  id_empresa: string;

  @Field()
  @Column({ type: 'varchar', length: 50 })
  numero: string;

  @Field(() => ID)
  @Column({ type: 'uuid' })
  id_tercero: string;

  @Field(() => String)
  @Column({ type: 'date' })
  fecha_pedido: string;

  @Field(() => String, { nullable: true })
  @Column({ type: 'date', nullable: true })
  fecha_entrega_prevista?: string | null;

  @Field()
  @Column({ type: 'varchar', length: 30, default: 'BORRADOR' })
  estado_pedido: string;

  @Field(() => Float)
  @Column({ type: 'numeric', precision: 15, scale: 2, default: 0 })
  subtotal: number;

  @Field(() => Float)
  @Column({ type: 'numeric', precision: 15, scale: 2, default: 0 })
  total_impuestos: number;

  @Field(() => Float)
  @Column({ type: 'numeric', precision: 15, scale: 2, default: 0 })
  total: number;

  @Field(() => String, { nullable: true })
  @Column({ type: 'text', nullable: true })
  nota_publica?: string | null;

  @Field(() => String, { nullable: true })
  @Column({ type: 'text', nullable: true })
  nota_interna?: string | null;

  @Field(() => GraphQLISODateTime)
  @Column({ type: 'timestamp', default: () => 'CURRENT_TIMESTAMP' })
  created_at: Date;

  @Field(() => GraphQLISODateTime)
  @Column({ type: 'timestamp', default: () => 'CURRENT_TIMESTAMP' })
  updated_at: Date;

  @Field()
  @Column({ type: 'boolean', default: true })
  estado: boolean;

  /** Solo se carga en query `pedidoProveedor` (detalle), no en listado. */
  @Field(() => [PedidoProveedorLinea], { nullable: true })
  @OneToMany(() => PedidoProveedorLinea, (l) => l.pedido)
  lineas?: PedidoProveedorLinea[];
}
