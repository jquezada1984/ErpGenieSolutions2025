import { Args, ID, Query, Resolver } from '@nestjs/graphql';
import { Recepcion } from './entities/recepcion.entity';
import { RecepcionService } from './recepcion.service';

@Resolver(() => Recepcion)
export class RecepcionResolver {
  constructor(private readonly recepcionService: RecepcionService) {}

  @Query(() => [Recepcion], { name: 'recepciones' })
  recepciones(
    @Args('id_empresa', { type: () => ID }) id_empresa: string,
    @Args('modulo_origen', { type: () => String, nullable: true })
    modulo_origen?: string,
    @Args('id_origen', { type: () => ID, nullable: true })
    id_origen?: string,
  ): Promise<Recepcion[]> {
    return this.recepcionService.findAll(
      id_empresa,
      modulo_origen || undefined,
      id_origen || undefined,
    );
  }

  @Query(() => Recepcion, { name: 'recepcion', nullable: true })
  recepcion(
    @Args('id_recepcion', { type: () => ID }) id_recepcion: string,
    @Args('id_empresa', { type: () => ID }) id_empresa: string,
  ): Promise<Recepcion | null> {
    return this.recepcionService.findOne(id_recepcion, id_empresa);
  }
}
