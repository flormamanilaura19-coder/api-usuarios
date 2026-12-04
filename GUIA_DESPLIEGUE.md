# Anexo 3 — Guía de despliegue en GitHub y Render

**Proyecto:** `api-usuarios` (Vilca Market)
**Objetivo:** publicar la API en Internet con PostgreSQL en la nube, verificar HTTPS/429 y comprobar el despliegue continuo.

> Los nombres de los menús de Render pueden cambiar. Si no encuentras una opción, busca la equivalente o revisa la documentación oficial.

---

## Antes de empezar

Necesitas:

- Cuenta de **GitHub**.
- Cuenta de **Render** (o Railway).
- El proyecto local en `C:\APLI\semana14 - copia\api-usuarios`.

Ya está listo en el proyecto:

- `.env` está en `.gitignore`.
- `.env.example` existe y no tiene secretos.
- `package-lock.json` existe (necesario para `npm ci`).
- `npm start` **no** usa `--env-file`.
- `src/server.js` escucha en `0.0.0.0` y usa `process.env.PORT`.
- `db/init.sql` crea la tabla y los datos iniciales.
- `scripts/pruebas-abuso.js` y `pruebas/verificar-produccion.ps1` permiten comprobar el servicio publicado.

---

## Paso 1. Crear el repositorio en GitHub y subir el proyecto

1. Entra a GitHub y crea un repositorio **vacío** llamado `api-usuarios`.
   - Puede ser **privado**.
   - No marques “Add a README”, “Add .gitignore” ni “Choose a license”: el proyecto ya los tiene.

2. En una terminal, dentro de `api-usuarios`:

```powershell
cd "C:\APLI\semana14 - copia\api-usuarios"

git init
git add .
git status
```

**Verifica que `.env` NO aparezca en la lista de `git status`.** Si aparece, detente y revisa `.gitignore`.

```powershell
git commit -m "API de usuarios con seguridad básica"
git branch -M main
git remote add origin https://github.com/TU_USUARIO/api-usuarios.git
git push -u origin main
```

3. Comprueba que `.env` no quedó versionado:

```powershell
git ls-files | Select-String -Pattern "^\.env$"
```

No debe devolver nada. Si `.env` ya se subió por error:

```powershell
git rm --cached .env
Add-Content .gitignore ".env"
git commit -m "Dejar de versionar .env"
git push
```

> **Importante:** el secreto sigue en el historial de Git. Cambia la contraseña de la base **de inmediato**.

---

## Paso 2. Crear la base PostgreSQL en Render

1. En Render: **New → PostgreSQL**.
2. Completa:
   - **Name:** `vilca-db`
   - **Instance Type:** Free
   - **Region:** la misma que tendrá el servicio web.
3. Espera a que esté disponible y copia:
   - **Internal Database URL:** solo funciona desde dentro de Render; la usará el servicio web.
   - **External Database URL:** para conectarte desde tu PC con pgAdmin o `psql`.
4. Anota la fecha de vencimiento: **la base gratuita caduca a los 30 días**.
   - Fecha de creación: ____ / ____ / 2026
   - Fecha de vencimiento: ____ / ____ / 2026
   - Conserva `db/init.sql` para recrearla.

---

## Paso 3. Crear la tabla en la base de la nube

### Opción A: pgAdmin

1. Abre pgAdmin → **Servers → Register → Server**.
2. En **Connection**, usa los datos de la **External Database URL**:
   - Host, puerto, base, usuario y contraseña.
3. En **SSL**, selecciona **require**.
4. Abre **Query Tool** y ejecuta el contenido de `db/init.sql`:

```sql
CREATE TABLE usuarios (
  id        INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  nombre    VARCHAR(80)  NOT NULL,
  correo    VARCHAR(120) NOT NULL UNIQUE,
  telefono  VARCHAR(9),
  activo    BOOLEAN      NOT NULL DEFAULT TRUE,
  creado_en TIMESTAMPTZ  NOT NULL DEFAULT now()
);

INSERT INTO usuarios (nombre, correo, telefono) VALUES
  ('Rosa Mamani Quispe',  'rosa.mamani@example.com',  '951234567'),
  ('Luis Condori Apaza',  'luis.condori@example.com', '952345678'),
  ('Elena Huanca Flores', 'elena.huanca@example.com', NULL);

SELECT * FROM usuarios ORDER BY id;
```

5. Verifica:

```sql
SELECT count(*) FROM usuarios;  -- debe dar 3
```

### Opción B: psql

```powershell
# Reemplaza USUARIO, CLAVE, HOST, PUERTO y BASE con los datos de la URL externa.
& "C:\Program Files\PostgreSQL\19\bin\psql.exe" "postgresql://USUARIO:CLAVE@HOST:PUERTO/BASE?sslmode=require" -f db/init.sql
```

> No escribas la contraseña en el repositorio ni en capturas de pantalla.

### Opción C: script del proyecto (recomendada)

El repositorio incluye `pruebas/cargar-base-nube.ps1`, que conecta con SSL y ejecuta `db/init.sql` sin repetir datos si la tabla ya existe.

1. Crea `.env.cloud` en la raíz del proyecto (está en `.gitignore`, no se sube):

```env
DATABASE_URL_EXTERNA=postgresql://USUARIO:CLAVE@HOST:PUERTO/BASE
```

2. Ejecuta:

```powershell
pwsh -File pruebas\cargar-base-nube.ps1
```

Debe terminar con `Filas en usuarios: 3 (esperado: 3)`.

---

## Paso 4. Crear el servicio web en Render

1. En Render: **New → Web Service**.
2. Conecta tu cuenta de GitHub y elige el repositorio `api-usuarios`.
3. Completa:

| Campo | Valor |
|---|---|
| **Name** | `api-usuarios-<tus-iniciales>` |
| **Language** | Node |
| **Branch** | `main` |
| **Build Command** | `npm ci` |
| **Start Command** | `npm start` |
| **Instance Type** | Free |
| **Health Check Path** | `/api/salud` (en **Advanced**) |
| **Auto-Deploy** | On Commit |

4. En **Environment Variables** registra:

| Variable | Valor |
|---|---|
| `NODE_ENV` | `production` |
| `DATABASE_URL` | **Internal Database URL** de `vilca-db` |
| `PGSSL` | `false` (con la URL interna; si usas la externa, `true`) |
| `CORS_ORIGINS` | La URL de tu frontend, por ejemplo `https://tu-frontend.onrender.com` |
| `RATE_LIMIT_MAX` | `100` |

> Para la app móvil no hace falta `CORS_ORIGINS`, porque las apps nativas no envían `Origin`. Para Flutter Web, agrega el origen exacto desde donde se abre la app (por ejemplo `http://localhost:8080` en desarrollo).

5. Pulsa **Create Web Service**.
6. Revisa los **Logs**. Al final debe aparecer:

```text
API (production) escuchando en el puerto ...
```

Si ves `Faltan variables de entorno: ...`, revisa el nombre exacto de la variable en el panel.

---

## Paso 5. Verificar el servicio publicado

1. Abre en el navegador:

```text
https://TU-SERVICIO.onrender.com/api/salud
```

Debe responder `200` con un JSON parecido a:

```json
{ "estado": "ok", "entorno": "production", "version": "1.0.1", "hora": "..." }
```

> Si el servicio estaba dormido, la primera respuesta puede tardar cerca de **1 minuto**. No es un error: es el reposo del plan gratuito.

2. Consulta los usuarios:

```text
https://TU-SERVICIO.onrender.com/api/usuarios
```

Deben aparecer los 3 usuarios de la tabla.

3. Prueba el límite de tasa. En PowerShell, desde `api-usuarios`:

```powershell
$env:API_URL = "https://TU-SERVICIO.onrender.com"
node scripts/pruebas-abuso.js flood 130
```

Con `RATE_LIMIT_MAX=100` debes ver respuestas `429` además de los `200`.

4. Verificación automática (salud, usuarios y flood):

```powershell
pwsh -File pruebas\verificar-produccion.ps1 -ApiUrl "https://TU-SERVICIO.onrender.com"
```

Anota el tiempo de la primera respuesta: ______ s.

---

## Paso 6. Comprobar el despliegue continuo

1. En `src/app.js`, cambia la versión de `/api/salud`:

```js
version: '1.0.1',   // cámbialo a '1.0.2'
```

2. Guarda, haz commit y push:

```powershell
git add src/app.js
git commit -m "Probar despliegue automatico: version 1.0.2"
git push
```

3. En Render, abre el servicio → **Events** o **Logs**. Debe iniciarse solo un nuevo despliegue.
4. Cuando termine, vuelve a abrir `/api/salud` y confirma que ahora muestra `"version": "1.0.2"`.

Eso demuestra el **auto-deploy on commit**.

---

## Lista de verificación

| Criterio | ¿Cumple? | Evidencia |
|---|---|---|
| El repositorio en GitHub no contiene `.env` y sí tiene `.env.example` | Sí / No | |
| La base en la nube tiene la tabla `usuarios` con datos | Sí / No | `SELECT count(*) = 3` |
| Las variables están definidas en el panel y no en el código | Sí / No | |
| `/api/salud` responde 200 por HTTPS desde la URL pública | Sí / No | |
| El límite de tasa responde 429 en el servicio publicado | Sí / No | |
| Un `git push` provocó un despliegue automático | Sí / No | versión 1.0.1 → 1.0.2 |

---

## Errores frecuentes y primeras pistas

| Síntoma | Revisa |
|---|---|
| `Faltan variables de entorno: ...` | Falta registrar esa variable en el panel (nombre exacto, sin espacios). |
| El despliegue no termina o no detecta el puerto | El servidor debe usar `process.env.PORT` y escuchar en `0.0.0.0` (ya está en `server.js`). |
| Build falla: `npm ci` o `Cannot find module` | Falta `package-lock.json` en el repositorio o un paquete está en la sección equivocada de `package.json`. |
| `node: .env: not found` al iniciar | El script `start` conserva `--env-file=.env`; solo `dev` debe tenerlo. |
| `SSL/TLS required` o `no pg_hba.conf entry` | Estás usando la URL externa: define `PGSSL=true`, o usa la URL interna desde el servicio. |
| `ECONNREFUSED` o tiempo de espera hacia la base | Usa la URL interna, con servicio y base en la misma región y espacio de trabajo. |
| `relation "usuarios" does not exist` | No ejecutaste `db/init.sql` en la base de la nube (Paso 3). |
| La primera petición tarda cerca de 1 minuto | Es el reposo del plan gratuito: no es un error. |
| 429 en tus propias pruebas | El limitador funciona; espera la ventana o reinicia el servicio. |

---

## Notas de seguridad

- Nunca subas `.env` ni el contenido de las URLs con contraseña.
- Si una credencial se filtró, cámbiala y actualiza la variable en Render.
- La base gratuita de Render vence a los 30 días; programa la recreación con `db/init.sql`.
- En producción, `CORS_ORIGINS` debe contener solo los orígenes reales del frontend, no `*`.
