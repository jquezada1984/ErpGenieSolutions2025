# MediaServiceNestJs — archivos y metadatos

Microservicio NestJS REST (sin GraphQL) de subida de archivos, consulta y administración de metadatos. Puerto **3010**, declarado en `docker-compose.yml` (no en dev). El gateway ofrece rutas de media, directorio y estado de archivo.

```
frontReact → gateway-api → MediaServiceNestJs → archivos en UPLOAD_DIR
                                             → PostgreSQL (metadatos, si DATABASE_URL)
```

## Organización

- `src/modules/media/`: controlador, servicio de archivos y `services/media-db.service.ts`, persistencia.
- `src/modules/directorio/`: catálogos de directorios.
- `src/modules/estado-archivo/`: consulta de estados.
- `src/modules/health/`: salud; `migrations/`: SQL del módulo.
- `src/app.module.ts` habilita TypeORM/PostgreSQL cuando existe `DATABASE_URL`, con synchronize desactivado; no asumir que todas las operaciones sirven sin BD.

## API interna

| Método | Ruta | Uso |
|---|---|---|
| GET | `/health` | Salud |
| POST | `/media/upload` | multipart, archivo `file` |
| POST | `/media/metadata` | Metadatos de archivo |
| GET | `/media` | Listado |
| GET | `/media/principal/:module/:module_id` | Imagen principal |
| PATCH / DELETE | `/media/:id_media` | Actualización / eliminación |
| GET / POST | `/directorio` | Directorios |
| GET | `/estado-archivo` | Estados |

Los archivos se sirven bajo la ruta estática `/uploads/` según la configuración de arranque. El contrato de subida y nombres de archivo está en el controlador y servicio de media.

## Configuración y ejecución

`PORT`, `UPLOAD_DIR`, `PUBLIC_BASE_URL`, `DATABASE_URL` (si se utiliza metadata persistida).
Asegurar que la ruta de archivos use volumen persistente, permisos adecuados y URL accesible
para consumidores autorizados. Verificar aislamiento por empresa y restricciones de subida; no usar el servicio
para alojar secretos o datos sensibles sin controles.

```bash
npm install --legacy-peer-deps
npm run start:dev
npm run build
```

[Arquitectura global](../README.md).
