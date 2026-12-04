#requires -Version 7
<#
.SYNOPSIS
  Carga db/init.sql en la base PostgreSQL en la nube (Render o Railway).

.DESCRIPTION
  Lee la URL externa desde un archivo local .env.cloud que NO se sube a Git,
  comprueba la conexión con SSL y ejecuta db/init.sql.

  Uso:
    1. Crea .env.cloud en la raíz del proyecto con una sola línea:
         DATABASE_URL_EXTERNA=postgresql://usuario:clave@host:puerto/base
    2. Ejecuta:
         pwsh -File pruebas\cargar-base-nube.ps1

  Si la tabla usuarios ya existe, el script se detiene sin tocar datos.

.PARAMETER ArchivoEnv
  Ruta del archivo con la URL externa. Por defecto .env.cloud.

.PARAMETER Sql
  Ruta del script SQL a ejecutar. Por defecto db/init.sql.
#>
[CmdletBinding()]
param(
    [string]$ArchivoEnv = ".env.cloud",
    [string]$Sql = "db/init.sql"
)

$ErrorActionPreference = "Stop"

function Write-Paso($texto) { Write-Host "`n== $texto ==" -ForegroundColor Cyan }
function Write-Ok($texto)   { Write-Host "[OK] $texto" -ForegroundColor Green }
function Write-Aviso($texto){ Write-Host "[!] $texto" -ForegroundColor Yellow }

# Raíz del proyecto = carpeta padre de pruebas/
$raiz = Split-Path -Parent $PSScriptRoot
Set-Location $raiz

if (-not (Test-Path $ArchivoEnv)) {
    throw "No existe $ArchivoEnv. Créalo con la línea DATABASE_URL_EXTERNA=postgresql://..."
}

$linea = Get-Content $ArchivoEnv |
    Where-Object { $_ -match '^\s*DATABASE_URL_EXTERNA\s*=' } |
    Select-Object -First 1

if (-not $linea) {
    throw "$ArchivoEnv no contiene DATABASE_URL_EXTERNA=..."
}

$url = ($linea -split '=', 2)[1].Trim().Trim('"').Trim("'")
if ($url -notmatch '^postgres(ql)?://') {
    throw "La URL no empieza por postgresql://"
}

# Mostrar la URL sin la contraseña
$urlVisible = $url -replace '(://[^:]+:)[^@]+@', '$1****@'
Write-Host "Base de destino: $urlVisible"

# Modo SSL: Render y Railway lo exigen desde fuera. Se puede ajustar con SSL_MODE en .env.cloud.
$sslMode = (Get-Content $ArchivoEnv |
    Where-Object { $_ -match '^\s*SSL_MODE\s*=' } |
    Select-Object -First 1) -replace '^\s*SSL_MODE\s*=\s*', ''
$sslMode = if ($sslMode) { $sslMode.Trim() } else { "require" }
Write-Host "SSL: $sslMode"

$urlSsl = if ($url -match '\?') { "$url&sslmode=$sslMode" } else { "$url`?sslmode=$sslMode" }

# Localizar psql
$psql = (Get-Command psql -ErrorAction SilentlyContinue)?.Source
if (-not $psql) {
    $psql = Get-ChildItem "C:\Program Files\PostgreSQL\*\bin\psql.exe" -ErrorAction SilentlyContinue |
        Sort-Object FullName -Descending |
        Select-Object -First 1 -ExpandProperty FullName
}
if (-not $psql) {
    throw "No se encontró psql.exe. Instala el cliente de PostgreSQL o agrégalo al PATH."
}
Write-Host "psql: $psql"

Write-Paso "1. Comprobando conexión"
& $psql $urlSsl -tAc "SELECT 'conexion-ok', current_database();" -v ON_ERROR_STOP=1
if ($LASTEXITCODE -ne 0) {
    throw "No se pudo conectar. Revisa host, puerto, usuario, contraseña y que la base esté disponible."
}
Write-Ok "Conexión establecida."

Write-Paso "2. Comprobando si la tabla usuarios ya existe"
$existe = & $psql $urlSsl -tAc "SELECT to_regclass('public.usuarios');" -v ON_ERROR_STOP=1
if ($existe -and $existe.Trim() -ne "") {
    Write-Aviso "La tabla usuarios ya existe en esa base. No se ejecuta $Sql para no duplicar datos."
    & $psql $urlSsl -c "SELECT count(*) AS usuarios FROM usuarios;" -v ON_ERROR_STOP=1
    return
}
Write-Ok "La tabla no existe; se puede cargar."

Write-Paso "3. Ejecutando $Sql"
& $psql $urlSsl -f $Sql -v ON_ERROR_STOP=1
if ($LASTEXITCODE -ne 0) {
    throw "Falló la carga de $Sql. Revisa el mensaje anterior."
}
Write-Ok "Script ejecutado."

Write-Paso "4. Verificando datos"
$total = & $psql $urlSsl -tAc "SELECT count(*) FROM usuarios;" -v ON_ERROR_STOP=1
Write-Host "Filas en usuarios: $($total.Trim()) (esperado: 3)"

Write-Host "`nListo. Siguiente paso: crear el Web Service en Render y definir DATABASE_URL." -ForegroundColor Green
