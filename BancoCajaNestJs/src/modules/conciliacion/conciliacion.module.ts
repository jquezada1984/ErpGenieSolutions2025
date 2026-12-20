import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { ConciliacionBancaria } from './entities/conciliacion-bancaria.entity';
import { MovimientoBancario } from '../movimiento-bancario/entities/movimiento-bancario.entity';
import { ConciliacionService } from './conciliacion.service';
import { ConciliacionResolver } from './conciliacion.resolver';

@Module({
  imports: [TypeOrmModule.forFeature([ConciliacionBancaria, MovimientoBancario])],
  providers: [ConciliacionService, ConciliacionResolver],
})
export class ConciliacionModule {}
