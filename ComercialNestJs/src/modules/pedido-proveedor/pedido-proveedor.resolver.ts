import { Args, ID, Query, Resolver } from '@nestjs/graphql';
import { PedidoProveedor } from './entities/pedido-proveedor.entity';
import { PedidoProveedorService } from './pedido-proveedor.service';

@Resolver(() => PedidoProveedor)
export class PedidoProveedorResolver {
  constructor(private readonly pedidoService: PedidoProveedorService) {}

  @Query(() => [PedidoProveedor], { name: 'pedidosProveedor' })
  pedidosProveedor(
    @Args('id_empresa', { type: () => ID }) id_empresa: string,
    @Args('estado_pedido', { type: () => String, nullable: true })
    estado_pedido?: string,
  ): Promise<PedidoProveedor[]> {
    return this.pedidoService.findAll(
      id_empresa,
      estado_pedido || undefined,
    );
  }

  @Query(() => PedidoProveedor, { name: 'pedidoProveedor', nullable: true })
  pedidoProveedor(
    @Args('id_pedido_proveedor', { type: () => ID })
    id_pedido_proveedor: string,
    @Args('id_empresa', { type: () => ID }) id_empresa: string,
  ): Promise<PedidoProveedor | null> {
    return this.pedidoService.findOne(id_pedido_proveedor, id_empresa);
  }
}
