import { Column, Entity, PrimaryGeneratedColumn } from 'typeorm';
import {
  Field,
  ID,
  ObjectType,
  GraphQLISODateTime,
  Float,
} from '@nestjs/graphql';

@ObjectType()
@Entity('conciliacion_bancaria')
export class ConciliacionBancaria {
  @Field(() => ID)
  @PrimaryGeneratedColumn('uuid')
  id_conciliacion_bancaria: string;

  @Field(() => ID)
  @Column({ type: 'uuid' })
  id_empresa: string;

  @Field(() => ID)
  @Column({ type: 'uuid' })
  id_cuenta_bancaria: string;

  @Field(() => ID)
  @Column({ type: 'uuid' })
  id_periodo_contable: string;

  @Field(() => Float)
  @Column({ type: 'numeric', precision: 15, scale: 2 })
  saldo_libro: number;

  @Field(() => Float)
  @Column({ type: 'numeric', precision: 15, scale: 2 })
  saldo_banco: number;

  @Field(() => Float, { nullable: true })
  @Column({ type: 'numeric', precision: 15, scale: 2, nullable: true })
  diferencia?: number;

  @Field()
  @Column({ type: 'varchar', length: 20, default: 'PENDIENTE' })
  estado: string;

  @Field({ nullable: true })
  @Column({ type: 'date', nullable: true })
  fecha_conciliacion?: string;

  @Field(() => ID, { nullable: true })
  @Column({ type: 'uuid', nullable: true })
  id_usuario_conciliacion?: string;

  @Field(() => GraphQLISODateTime, { nullable: true })
  @Column({ type: 'timestamp', nullable: true })
  created_at?: Date;

  @Field(() => GraphQLISODateTime, { nullable: true })
  @Column({ type: 'timestamp', nullable: true })
  updated_at?: Date;
}
