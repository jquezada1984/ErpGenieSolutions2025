import { Column, Entity, PrimaryGeneratedColumn } from 'typeorm';
import {
  Field,
  ID,
  ObjectType,
} from '@nestjs/graphql';

/**
 * Lectura de recepción (tabla public.recepcion).
 * Campos mínimos para consultas Comercial; el resto de columnas
 * de BaseDatos.sql no se exponen en este MVP.
 */
@ObjectType()
@Entity({ name: 'recepcion', schema: 'public' })
export class Recepcion {
  @Field(() => ID)
  @PrimaryGeneratedColumn('uuid')
  id_recepcion: string;

  @Field(() => ID)
  @Column({ type: 'uuid' })
  id_empresa: string;

  @Field()
  @Column({ type: 'varchar', length: 100 })
  recepcion_ref: string;

  @Field(() => ID)
  @Column({ type: 'uuid' })
  id_tercero: string;

  @Field(() => String, { nullable: true })
  @Column({ type: 'date', nullable: true })
  fecha_recepcion?: string | null;

  @Field()
  @Column({ type: 'varchar', length: 30, default: 'BORRADOR' })
  estado_recepcion: string;

  @Field(() => String, { nullable: true })
  @Column({ type: 'varchar', length: 50, nullable: true })
  modulo_origen?: string | null;

  @Field(() => ID, { nullable: true })
  @Column({ type: 'uuid', nullable: true })
  id_origen?: string | null;

  @Field()
  @Column({ type: 'boolean', default: true })
  estado: boolean;
}
