# API Usuarios — Vilca Market

API REST de usuarios construida con **Node.js**, **Express 5** y **PostgreSQL**. Es la API de la sesión 13, endurecida en la sesión 14 (Anexo 2) y preparada para publicarse en Internet (Anexo 3).

## Stack

- Node.js >= 20 (probado con Node 24)
- Express 5 (ESM: `"type": "module"`)
- PostgreSQL 19
- `pg`, `helmet`, `cors`, `express-rate-limit`

## Características de seguridad

- Credenciales y configuración por variables de entorno (`DATABASE_URL`, `CORS_ORIGINS`, etc.).
- `helmet` para cabeceras de seguridad (sin `X-Powered-By`).
- CORS con lista blanca; las apps móviles y clientes sin `Origin` siguen funcionando.
- Limitación de tasa configurable (`RATE_LIMIT_MAX` por ventana de 15 minutos).
- Límite de 10 KB para el cuerpo JSON.
- Validación por lista blanca de campos y de parámetros de consulta.
- Consultas SQL parametrizadas; los nombres de columna salen de un diccionario fijo.
- Errores controlados (400, 403, 409, 413, 500) sin filtrar detalles internos.
- Cierre ordenado con `SIGTERM` para plataformas como Render o Railway.

## Endpoints

| Método | Ruta | Descripción |
|---|---|---|
| GET | `/api/salud` | Estado del servicio y hora de la base |
| GET | `/api/usuarios` | Lista usuarios (acepta `orden`, `dir`, `q`, `limite`, `pagina`) |
| GET | `/api/usuarios/:id` | Obtiene un usuario |
| POST | `/api/usuarios` | Crea un usuario |
| PUT | `/api/usuarios/:id` | Actualiza un usuario |
| DELETE | `/api/usuarios/:id` | Elimina un usuario |

Parámetros válidos de la lista:

- `orden`: `id`, `nombre`, `correo` o `creado` (por defecto `id`).
- `dir`: `asc` o `desc` (por defecto `asc`).
- `q`: texto de búsqueda por nombre (máximo 50 caracteres).
- `limite`: entero entre 1 y 100 (por defecto 20).
- `pagina`: entero mayor o igual a 1 (por defecto 1).

Ejemplo:

```text
GET /api/usuarios?orden=nombre&dir=desc&q=rosa&limite=10&pagina=1
```

## Requisitos locales

- Node.js 20 o superior.
- PostgreSQL 19 con una base llamada `vilca_app` (o ajusta `DATABASE_URL`).

## Configuración local

1. Copia la plantilla y completa los valores:

```powershell
Copy-Item .env.example .env
```

2. Edita `.env`:

```env
NODE_ENV=development
PORT=3000
DATABASE_URL=postgresql://postgres:TU_CLAVE@localhost:5432/vilca_app
PGSSL=false
CORS_ORIGINS=http://localhost:8080,http://localhost:3000
RATE_LIMIT_MAX=100
```

> `.env` está en `.gitignore`: **nunca** debe subirse al repositorio.
> Si la clave tiene caracteres especiales (`@`, `:`, `/`, `#`), codifícalos en la URL (por ejemplo `@` → `%40`).

3. Instala dependencias y crea la tabla:

```powershell
npm install
& "C:\Program Files\PostgreSQL\19\bin\psql.exe" "postgresql://postgres:TU_CLAVE@localhost:5432/vilca_app" -f db/init.sql
```

4. Arranca en desarrollo:

```powershell
npm run dev
```

> `npm start` es para producción: no lleva `--env-file` porque en la nube las variables las inyecta la plataforma. En local usa siempre `npm run dev`.

## Pruebas

Pruebas de la ficha Anexo 2 (cabeceras, validación, CORS, 413 y conteo en la base):

```powershell
pwsh -File pruebas\verificar-anexo2.ps1
```

Pruebas de abuso (contra tu propia API):

```powershell
node scripts/pruebas-abuso.js flood 30
node scripts/pruebas-abuso.js grande
```

Carga del esquema en la base de la nube (lee `.env.cloud` con `DATABASE_URL_EXTERNA`):

```powershell
pwsh -File pruebas\cargar-base-nube.ps1
```

Verificación del servicio publicado (Anexo 3):

```powershell
pwsh -File pruebas\verificar-produccion.ps1 -ApiUrl "https://TU-SERVICIO.onrender.com"
```

## Despliegue

La guía completa para GitHub, PostgreSQL en Render y el servicio web está en:

- [`GUIA_DESPLIEGUE.md`](GUIA_DESPLIEGUE.md)

Resumen: repositorio sin `.env`, base PostgreSQL en la nube con `db/init.sql`, variables de entorno en el panel de Render, health check en `/api/salud` y auto-deploy en cada `git push`.

## Seguridad

- No subas `.env` ni captures con contraseñas.
- Si `.env` llegó a subirse, quítalo del índice (`git rm --cached .env`), haz commit y **cambia la contraseña**; el secreto queda en el historial.
- En Render usa la **Internal Database URL** y `PGSSL=false`; si usas la URL externa, configura `PGSSL=true`.
- La base gratuita de Render vence a los 30 días: guarda `db/init.sql` para recrearla.
