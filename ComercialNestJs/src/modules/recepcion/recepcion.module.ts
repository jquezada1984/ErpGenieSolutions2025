import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Recepcion } from './entities/recepcion.entity';
import { RecepcionService } from './recepcion.service';
import { RecepcionResolver } from './recepcion.resolver';

@Module({
  imports: [TypeOrmModule.forFeature([Recepcion])],
  providers: [RecepcionService, RecepcionResolver],
  exports: [RecepcionService],
})
export class RecepcionModule {}
