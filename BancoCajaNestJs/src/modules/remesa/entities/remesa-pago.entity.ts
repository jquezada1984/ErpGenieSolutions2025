import {
  Column,
  Entity,
  JoinColumn,
  ManyToOne,
  PrimaryGeneratedColumn,
} from 'typeorm';
import { Field, ID, ObjectType, GraphQLISODateTime } from '@nestjs/graphql';
import { Remesa } from './remesa.entity';

@ObjectType()
@Entity('remesa_pago')
export class RemesaPago {
  @Field(() => ID)
  @PrimaryGeneratedColumn('uuid')
  id_remesa_pago: string;

  @Field(() => ID)
  @Column({ type: 'uuid' })
  id_remesa: string;

  @Field(() => ID)
  @Column({ type: 'uuid' })
  id_pago: string;

  @Field(() => GraphQLISODateTime, { nullable: true })
  @Column({ type: 'timestamp', nullable: true })
  created_at?: Date;

  @Field(() => Remesa, { nullable: true })
  @ManyToOne(() => Remesa, (r) => r.pagos)
  @JoinColumn({ name: 'id_remesa' })
  remesa?: Remesa;
}
