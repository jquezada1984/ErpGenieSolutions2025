import { Resolver, Query, Args, ID } from '@nestjs/graphql';
import { Remesa } from './entities/remesa.entity';
import { RemesaService } from './remesa.service';

@Resolver(() => Remesa)
export class RemesaResolver {
  constructor(private readonly service: RemesaService) {}

  @Query(() => [Remesa], { name: 'remesas' })
  remesas(@Args('id_empresa', { type: () => ID }) id_empresa: string) {
    return this.service.listByEmpresa(id_empresa);
  }

  @Query(() => Remesa, { name: 'remesa' })
  remesa(
    @Args('id_remesa', { type: () => ID }) id_remesa: string,
    @Args('id_empresa', { type: () => ID, nullable: true }) id_empresa?: string,
  ) {
    return this.service.findOne(id_remesa, id_empresa);
  }
}
