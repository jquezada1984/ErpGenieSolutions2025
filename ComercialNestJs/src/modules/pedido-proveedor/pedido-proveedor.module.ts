import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { PedidoProveedor } from './entities/pedido-proveedor.entity';
import { PedidoProveedorLinea } from './entities/pedido-proveedor-linea.entity';
import { PedidoProveedorService } from './pedido-proveedor.service';
import { PedidoProveedorResolver } from './pedido-proveedor.resolver';

@Module({
  imports: [TypeOrmModule.forFeature([PedidoProveedor, PedidoProveedorLinea])],
  providers: [PedidoProveedorService, PedidoProveedorResolver],
  exports: [PedidoProveedorService],
})
export class PedidoProveedorModule {}
