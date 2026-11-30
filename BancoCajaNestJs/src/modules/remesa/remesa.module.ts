import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Remesa } from './entities/remesa.entity';
import { RemesaPago } from './entities/remesa-pago.entity';
import { RemesaService } from './remesa.service';
import { RemesaResolver } from './remesa.resolver';

@Module({
  imports: [TypeOrmModule.forFeature([Remesa, RemesaPago])],
  providers: [RemesaService, RemesaResolver],
})
export class RemesaModule {}
