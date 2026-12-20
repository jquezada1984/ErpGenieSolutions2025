import {
  Column,
  Entity,
  JoinColumn,
  ManyToOne,
  PrimaryGeneratedColumn,
} from 'typeorm';
import {
  Field,
  Float,
  ID,
  Int,
  ObjectType,
} from '@nestjs/graphql';
import { PedidoProveedor } from './pedido-proveedor.entity';

@ObjectType()
@Entity({ name: 'pedido_proveedor_linea', schema: 'public' })
export class PedidoProveedorLinea {
  @Field(() => ID)
  @PrimaryGeneratedColumn('uuid')
  id_pedido_proveedor_linea: string;

  @Field(() => ID)
  @Column({ type: 'uuid' })
  id_pedido_proveedor: string;

  @Field(() => ID, { nullable: true })
  @Column({ type: 'uuid', nullable: true })
  id_item?: string | null;

  @Field()
  @Column({ type: 'varchar', length: 500 })
  descripcion: string;

  @Field(() => Float)
  @Column({ type: 'numeric', precision: 12, scale: 3, default: 1 })
  cantidad: number;

  @Field(() => Float)
  @Column({ type: 'numeric', precision: 15, scale: 4, default: 0 })
  precio_unitario: number;

  @Field(() => Float)
  @Column({ type: 'numeric', precision: 12, scale: 3, default: 0 })
  cantidad_recibida: number;

  @Field(() => Int)
  @Column({ type: 'int', default: 1 })
  orden: number;

  @Field()
  @Column({ type: 'boolean', default: true })
  estado: boolean;

  @ManyToOne(() => PedidoProveedor, (p) => p.lineas, { onDelete: 'CASCADE' })
  @JoinColumn({ name: 'id_pedido_proveedor' })
  pedido?: PedidoProveedor;
}
