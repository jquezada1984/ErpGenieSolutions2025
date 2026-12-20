import { Column, Entity, OneToMany, PrimaryGeneratedColumn } from 'typeorm';
import {
  Field,
  ID,
  ObjectType,
  GraphQLISODateTime,
  Float,
} from '@nestjs/graphql';
import { RemesaPago } from './remesa-pago.entity';

@ObjectType()
@Entity('remesa')
export class Remesa {
  @Field(() => ID)
  @PrimaryGeneratedColumn('uuid')
  id_remesa: string;

  @Field(() => ID)
  @Column({ type: 'uuid' })
  id_empresa: string;

  @Field(() => ID)
  @Column({ type: 'uuid' })
  id_cuenta_bancaria: string;

  @Field()
  @Column({ type: 'varchar', length: 50 })
  numero: string;

  @Field()
  @Column({ type: 'date' })
  fecha: string;

  @Field(() => Float)
  @Column({ type: 'numeric', precision: 15, scale: 2, default: 0 })
  total: number;

  @Field()
  @Column({ type: 'varchar', length: 20, default: 'BORRADOR' })
  estado: string;

  @Field(() => ID, { nullable: true })
  @Column({ type: 'uuid', nullable: true })
  created_by?: string;

  @Field(() => GraphQLISODateTime, { nullable: true })
  @Column({ type: 'timestamp', nullable: true })
  created_at?: Date;

  @Field(() => GraphQLISODateTime, { nullable: true })
  @Column({ type: 'timestamp', nullable: true })
  updated_at?: Date;

  @Field(() => [RemesaPago], { nullable: true })
  @OneToMany(() => RemesaPago, (rp) => rp.remesa)
  pagos?: RemesaPago[];
}
