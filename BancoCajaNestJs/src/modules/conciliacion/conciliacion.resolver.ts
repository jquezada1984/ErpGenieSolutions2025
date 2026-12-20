import { Resolver, Query, Args, ID } from '@nestjs/graphql';
import { ConciliacionBancaria } from './entities/conciliacion-bancaria.entity';
import { MovimientoBancario } from '../movimiento-bancario/entities/movimiento-bancario.entity';
import { ConciliacionService } from './conciliacion.service';

@Resolver(() => ConciliacionBancaria)
export class ConciliacionResolver {
  constructor(private readonly service: ConciliacionService) {}

  @Query(() => [ConciliacionBancaria], { name: 'conciliacionesBancarias' })
  conciliacionesBancarias(
    @Args('id_empresa', { type: () => ID }) id_empresa: string,
  ) {
    return this.service.listByEmpresa(id_empresa);
  }

  @Query(() => ConciliacionBancaria, {
    name: 'conciliacionBancaria',
    nullable: true,
  })
  conciliacionBancaria(
    @Args('id_empresa', { type: () => ID }) id_empresa: string,
    @Args('id_cuenta_bancaria', { type: () => ID }) id_cuenta_bancaria: string,
    @Args('id_periodo_contable', { type: () => ID }) id_periodo_contable: string,
  ) {
    return this.service.findByCuentaPeriodo(
      id_empresa,
      id_cuenta_bancaria,
      id_periodo_contable,
    );
  }

  @Query(() => [MovimientoBancario], { name: 'movimientosParaConciliacion' })
  movimientosParaConciliacion(
    @Args('id_empresa', { type: () => ID }) id_empresa: string,
    @Args('id_cuenta_bancaria', { type: () => ID }) id_cuenta_bancaria: string,
    @Args('fecha_inicio', { type: () => String }) fecha_inicio: string,
    @Args('fecha_fin', { type: () => String }) fecha_fin: string,
  ) {
    return this.service.movimientosParaPeriodo(
      id_empresa,
      id_cuenta_bancaria,
      fecha_inicio,
      fecha_fin,
    );
  }
}
