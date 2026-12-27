import { Resolver, Query, Args, ID, Context } from '@nestjs/graphql';
import { Usuario } from '../entities/usuario.entity';
import { UsuarioListDto } from '../dto/usuario-list.dto';
import { MeResponse } from '../dto/me.response';
import { InjectRepository } from '@nestjs/typeorm';
import { FindOptionsWhere, Repository } from 'typeorm';
import { UseGuards } from '@nestjs/common';
import { GqlAuthGuard } from '../auth/gql-auth.guard';

@Resolver(() => Usuario)
export class UsuarioResolver {
  constructor(
    @InjectRepository(Usuario)
    private readonly usuarioRepository: Repository<Usuario>,
  ) {}

  @Query(() => String)
  async test(): Promise<string> {
    return "Test query working!";
  }

  /** true si el JWT permite ver usuarios de todas las empresas */
  private isScopeGlobal(scope: string | undefined): boolean {
    return String(scope ?? 'EMPRESA').trim().toUpperCase() === 'GLOBAL';
  }

  @Query(() => [UsuarioListDto])
  @UseGuards(GqlAuthGuard)
  async usuarios(@Context() context: { req: { user?: { id_empresa?: string; scope_acceso?: string } } }): Promise<UsuarioListDto[]> {
    const user = context.req?.user;
    const where: FindOptionsWhere<Usuario> = {};
    if (!this.isScopeGlobal(user?.scope_acceso)) {
      if (!user?.id_empresa) {
        return [];
      }
      where.id_empresa = user.id_empresa;
    }

    try {
      return await this.usuarioRepository.find({
        where,
        relations: ['empresa', 'perfil'],
        order: { created_at: 'DESC' },
      });
    } catch (err) {
      console.warn('usuarios: order by created_at failed, retrying without', err?.message);
      return this.usuarioRepository.find({
        where,
        relations: ['empresa', 'perfil'],
        order: { username: 'ASC' },
      });
    }
  }

  @Query(() => Usuario, { nullable: true })
  @UseGuards(GqlAuthGuard)
  async usuario(
    @Args('id_usuario', { type: () => ID }) id_usuario: string,
    @Context() context: { req: { user?: { id_empresa?: string; scope_acceso?: string } } },
  ): Promise<Usuario | null> {
    const row = await this.usuarioRepository.findOne({
      where: { id_usuario },
      relations: ['empresa', 'perfil'],
    });
    if (!row) {
      return null;
    }
    const user = context.req?.user;
    if (!this.isScopeGlobal(user?.scope_acceso) && user?.id_empresa && row.id_empresa !== user.id_empresa) {
      return null;
    }
    return row;
  }

  @Query(() => MeResponse, { nullable: true })
  @UseGuards(GqlAuthGuard)
  async me(@Context() context): Promise<MeResponse | null> {
    try {
      const user = context.req.user;
      if (!user || !user.sub) {
        return null;
      }
      
      const usuario = await this.usuarioRepository.findOne({ 
        where: { id_usuario: user.sub },
        relations: ['perfil', 'perfil.empresa']
      });

      if (!usuario) {
        return null;
      }

      return {
        user: usuario
      };
    } catch (error) {
      console.error('Error en query me:', error);
      return null;
    }
  }
}
