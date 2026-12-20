import { Module } from '@nestjs/common';
import { join } from 'path';
import { GraphQLModule } from '@nestjs/graphql';
import { ApolloDriver, ApolloDriverConfig } from '@nestjs/apollo';
import { TypeOrmModule } from '@nestjs/typeorm';

import { HealthController } from './health.controller';
import { PedidoProveedorModule } from './modules/pedido-proveedor/pedido-proveedor.module';
import { RecepcionModule } from './modules/recepcion/recepcion.module';
import { PedidoProveedor } from './modules/pedido-proveedor/entities/pedido-proveedor.entity';
import { PedidoProveedorLinea } from './modules/pedido-proveedor/entities/pedido-proveedor-linea.entity';
import { Recepcion } from './modules/recepcion/entities/recepcion.entity';

function resolveSsl(): boolean | { rejectUnauthorized: boolean } {
  const mode = (process.env.DB_SSLMODE || '').toLowerCase();
  if (mode === 'disable' || mode === 'false') return false;
  return { rejectUnauthorized: false };
}

function requirePostgresUrl(): string {
  const url = (process.env.DATABASE_URL || '').trim();
  if (!url) {
    throw new Error('ComercialNestJs requiere DATABASE_URL (PostgreSQL).');
  }
  if (url.toLowerCase().startsWith('sqlite')) {
    throw new Error(
      'ComercialNestJs no soporta SQLite. Configure DATABASE_URL PostgreSQL.',
    );
  }
  return url;
}

@Module({
  imports: [
    GraphQLModule.forRoot<ApolloDriverConfig>({
      driver: ApolloDriver,
      autoSchemaFile: join(process.cwd(), 'src/schema.gql'),
      sortSchema: true,
      playground: true,
      introspection: true,
    }),
    TypeOrmModule.forRoot({
      type: 'postgres',
      url: requirePostgresUrl(),
      entities: [PedidoProveedor, PedidoProveedorLinea, Recepcion],
      synchronize: false,
      logging: ['error', 'warn'],
      ssl: resolveSsl(),
    }),
    PedidoProveedorModule,
    RecepcionModule,
  ],
  controllers: [HealthController],
})
export class AppModule {}
