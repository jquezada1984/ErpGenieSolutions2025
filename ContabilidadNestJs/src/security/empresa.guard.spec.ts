import { ForbiddenException, UnauthorizedException } from '@nestjs/common';
import { GqlExecutionContext } from '@nestjs/graphql';
import { JwtService } from '@nestjs/jwt';
import { EmpresaGuard } from './empresa.guard';

const A = '00000000-0000-4000-8000-000000000001';
const B = '00000000-0000-4000-8000-000000000002';
const U = '00000000-0000-4000-8000-000000000003';
const SECRET = 'test-only-secret-not-used-in-production';
const ctx = { getType: () => 'graphql' } as any;
const token = (scope = 'EMPRESA') => new JwtService().sign({ sub: U, id_empresa: A, scope_acceso: scope }, { secret: SECRET, expiresIn: 300 });

describe('EmpresaGuard', () => {
  const ds = { query: jest.fn() };
  const guard = new EmpresaGuard(ds as any);
  const original = process.env.JWT_SECRET;
  const setup = (args: any, headers: any, field = 'asientosContablesPorEmpresa') => {
    const req = { headers };
    jest.spyOn(GqlExecutionContext, 'create').mockReturnValue({
      getContext: () => ({ req }), getArgs: () => args, getInfo: () => ({ fieldName: field }),
    } as any);
  };
  beforeEach(() => { process.env.JWT_SECRET = SECRET; ds.query.mockReset(); });
  afterEach(() => { jest.restoreAllMocks(); if (original) process.env.JWT_SECRET = original; else delete process.env.JWT_SECRET; });
  it('rechaza solicitud sin token', async () => {
    setup({ id_empresa: A }, { 'x-company-id': A });
    await expect(guard.canActivate(ctx)).rejects.toBeInstanceOf(UnauthorizedException);
  });
  it('rechaza argumento de otra empresa incluso con header propio', async () => {
    setup({ id_empresa: B }, { authorization: 'Bearer ' + token(), 'x-company-id': A });
    await expect(guard.canActivate(ctx)).rejects.toBeInstanceOf(ForbiddenException);
  });
  it('permite empresa propia', async () => {
    setup({ id_empresa: A }, { authorization: 'Bearer ' + token(), 'x-company-id': A });
    await expect(guard.canActivate(ctx)).resolves.toBe(true);
  });
  it('permite empresa seleccionada para GLOBAL', async () => {
    setup({ id_empresa: B }, { authorization: 'Bearer ' + token('GLOBAL'), 'x-company-id': B });
    await expect(guard.canActivate(ctx)).resolves.toBe(true);
  });
  it('restringe consulta directa por ID', async () => {
    setup({ id: B }, { authorization: 'Bearer ' + token(), 'x-company-id': A }, 'asientoContable');
    ds.query.mockResolvedValue([]);
    await expect(guard.canActivate(ctx)).rejects.toBeInstanceOf(ForbiddenException);
    expect(ds.query).toHaveBeenCalledWith(expect.stringContaining('id_empresa = $2'), [B, A]);
  });
});
