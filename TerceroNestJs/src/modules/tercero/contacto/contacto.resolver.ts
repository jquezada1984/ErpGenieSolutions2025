import { Resolver, Query, Args } from '@nestjs/graphql';
import { Contacto } from './entities/contacto.entity';
import { ContactoService } from './contacto.service';

@Resolver(() => Contacto)
export class ContactoResolver {
  constructor(private readonly contactoService: ContactoService) {}

  @Query(() => [Contacto], { name: 'contactosByTercero' })
  contactosByTercero(@Args('id_tercero') id_tercero: string): Promise<Contacto[]> {
    return this.contactoService.findByTercero(id_tercero);
  }

  @Query(() => Contacto, { name: 'contacto' })
  contacto(@Args('id_contacto') id_contacto: string): Promise<Contacto> {
    return this.contactoService.findOne(id_contacto);
  }
}
