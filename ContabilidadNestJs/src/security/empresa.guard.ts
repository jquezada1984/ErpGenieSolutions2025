import { CanActivate, ExecutionContext, ForbiddenException, Injectable, UnauthorizedException } from '@nestjs/common';
import { GqlExecutionContext } from '@nestjs/graphql';
import { JwtService } from '@nestjs/jwt';
import { DataSource } from 'typeorm';

const PLANTILLA = 'a0000000-0000-4000-8000-000000000001';
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

@Injectable()
export class EmpresaGuard implements CanActivate {
  private readonly jwt = new JwtService();

  constructor(private readonly dataSource: DataSource) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    if (context.getType<string>() !== 'graphql') return true;
    const gql = GqlExecutionContext.create(context);
    const req = gql.getContext().req;
    const args = gql.getArgs();
    const field = gql.getInfo().fieldName;
    const secret = (process.env.JWT_SECRET || process.env.JWT_SECRET_KEY || '').trim();
    const token = String(req?.headers?.authorization || '').match(/^Bearer (\S+)$/i)?.[1];
    if (!token || !secret) throw new UnauthorizedException('Autenticación requerida');
    let claims: { sub?: string; id_empresa?: string; scope_acceso?: string; exp?: number };
    try {
      claims = await this.jwt.verifyAsync(token, { secret, algorithms: ['HS256'] });
    } catch {
      throw new UnauthorizedException('Token inválido');
    }
    if (!claims.sub || !claims.exp || !claims.id_empresa) throw new UnauthorizedException('Token inválido');
    const header = String(req.headers['x-company-id'] || '');
    const empresa = claims.scope_acceso === 'GLOBAL' ? header || args.id_empresa : claims.id_empresa;
    if (!empresa || !UUID.test(empresa) || (header && header !== empresa) ||
        (args.id_empresa && args.id_empresa !== empresa)) {
      throw new ForbiddenException('Empresa no autorizada');
    }
    req.empresaContable = empresa;
    // Los queries por ID no deben confiar en el ID aportado por el cliente.
    const recursos: Record<string, [string, string]> = {
      asientoContable: ['SELECT 1 FROM asiento_contable WHERE id_asiento_contable = $1 AND id_empresa = $2', args.id],
      diarioContable: ['SELECT 1 FROM diario_contable WHERE id_diario_contable = $1 AND id_empresa = $2', args.id],
      periodoContable: ['SELECT 1 FROM periodo_contable WHERE id_periodo_contable = $1 AND id_empresa = $2', args.id],
      cuentaContable: ['SELECT 1 FROM cuenta_contable c JOIN plan_contable p USING(id_plan_contable) WHERE c.id_cuenta_contable = $1 AND p.id_empresa IN ($2, $3)', args.id],
      cuentasContablesPorPlan: ['SELECT 1 FROM plan_contable WHERE id_plan_contable = $1 AND id_empresa IN ($2, $3)', args.id_plan_contable],
    };
    const recurso = recursos[field];
    if (recurso) {
      const [sql, id] = recurso;
      if (!id || !UUID.test(id)) throw new ForbiddenException('Recurso no autorizado');
      const params = sql.includes('$3') ? [id, empresa, PLANTILLA] : [id, empresa];
      if (!(await this.dataSource.query(sql, params)).length) throw new ForbiddenException('Recurso no autorizado');
    }
    return true;
  }
}
