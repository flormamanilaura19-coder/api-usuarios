# Verificación de la ficha Anexo 2 (pruebas 1 a 13)
# Uso: desde api-usuarios -> pwsh -File pruebas\verificar-anexo2.ps1
$ErrorActionPreference = 'Stop'
$raiz = Split-Path -Parent $PSScriptRoot
Set-Location $raiz

$base = 'http://localhost:3000'
$psql = 'C:\Program Files\PostgreSQL\19\bin\psql.exe'

# La contraseña NO se escribe en el script: se toma de DATABASE_URL (.env local o variable de entorno).
$dbUrl = $env:DATABASE_URL
if (-not $dbUrl) {
  $envFile = Join-Path $raiz '.env'
  if (Test-Path $envFile) {
    $dbUrl = (Get-Content $envFile | Where-Object { $_ -match '^DATABASE_URL=' } | Select-Object -First 1) -replace '^DATABASE_URL=', ''
  }
}

function Enviar {
  param(
    [string]$Metodo,
    [string]$Ruta,
    [hashtable]$Headers = @{},
    [string]$Cuerpo = $null
  )
  $p = @{
    Uri = "$base$Ruta"; Method = $Metodo; SkipHttpErrorCheck = $true
    TimeoutSec = 15; Headers = $Headers
  }
  if ($null -ne $Cuerpo) {
    $p['Body'] = $Cuerpo
    $p['ContentType'] = 'application/json'
  }
  Invoke-WebRequest @p
}

function Resultado {
  param([string]$Caso, [int]$Esperado, $Resp, [string]$Extra = '')
  $ok = if ([int]$Resp.StatusCode -eq $Esperado) { 'PASA' } else { 'FALLA' }
  $color = if ($ok -eq 'PASA') { 'Green' } else { 'Red' }
  $codigo = [int]$Resp.StatusCode
  Write-Host ("{0,-4} esperado {1,3}  obtenido {2,3}  {3}  {4}" -f $Caso, $Esperado, $codigo, $ok, $Extra) -ForegroundColor $color
}

function ContarUsuarios {
  if (-not $dbUrl) { return 'no disponible' }
  (& $psql $dbUrl -t -A -c 'SELECT count(*) FROM usuarios;').Trim()
}

$antes = ContarUsuarios
Write-Host "Usuarios antes de las pruebas: $antes" -ForegroundColor Cyan
Write-Host "`n=== PRUEBAS 1 a 13 (RATE_LIMIT_MAX=100) ===" -ForegroundColor Cyan

# 1. Cabeceras de seguridad en /api/salud
$r1 = Enviar 'GET' '/api/salud'
$sinPowered = $null -eq $r1.Headers['X-Powered-By']
$nosniff = "$($r1.Headers['X-Content-Type-Options'])" -match 'nosniff'
Resultado '1' 200 $r1 "X-Powered-By ausente=$sinPowered; X-Content-Type-Options=$($r1.Headers['X-Content-Type-Options'])"

# 2. Orden y límite válidos
$r2 = Enviar 'GET' '/api/usuarios?orden=nombre&dir=desc&limite=2'
$arr2 = @($r2.Content | ConvertFrom-Json)
Resultado '2' 200 $r2 "filas=$($arr2.Count); nombres=$(($arr2 | ForEach-Object { $_.nombre }) -join ' | ')"

# 3. Inyección SQL por el parámetro orden
$r3 = Enviar 'GET' '/api/usuarios?orden=id%3BDROP%20TABLE%20usuarios'
Resultado '3' 400 $r3 $r3.Content

# 4. Clave heredada "constructor"
$r4 = Enviar 'GET' '/api/usuarios?orden=constructor'
Resultado '4' 400 $r4 $r4.Content

# 5. Límite fuera de rango
$r5 = Enviar 'GET' '/api/usuarios?limite=1000'
Resultado '5' 400 $r5 $r5.Content

# 6. Parámetro repetido (array)
$r6 = Enviar 'GET' '/api/usuarios?orden=id&orden=nombre'
Resultado '6' 400 $r6 $r6.Content

# 7. Campo no permitido en el cuerpo
$r7 = Enviar 'POST' '/api/usuarios' @{} '{"nombre":"Ana Torres","correo":"ana@example.com","rol":"admin"}'
Resultado '7' 400 $r7 $r7.Content

# 8. XSS en el nombre
$r8 = Enviar 'POST' '/api/usuarios' @{} '{"nombre":"<script>alert(1)</script>","correo":"ana@example.com"}'
Resultado '8' 400 $r8 $r8.Content

# 9. Inyección SQL en el nombre
$r9 = Enviar 'POST' '/api/usuarios' @{} '{"nombre":"Robert''); DROP TABLE usuarios;--","correo":"ana@example.com"}'
Resultado '9' 400 $r9 $r9.Content

# 10. Celular que no empieza en 9
$r10 = Enviar 'POST' '/api/usuarios' @{} '{"nombre":"Ana Torres","correo":"ana@example.com","telefono":"851234567"}'
Resultado '10' 400 $r10 $r10.Content

# 11. Origen no autorizado
$r11 = Enviar 'GET' '/api/usuarios' @{ Origin = 'https://sitio-malicioso.com' }
Resultado '11' 403 $r11 $r11.Content

# 12. Origen autorizado
$r12 = Enviar 'GET' '/api/usuarios' @{ Origin = 'http://localhost:8080' }
$acao = "$($r12.Headers['Access-Control-Allow-Origin'] -join ',')"
Resultado '12' 200 $r12 "Access-Control-Allow-Origin=$acao"

# 13. Cuerpo de ~20 KB
$out13 = & node scripts/pruebas-abuso.js grande 2>&1
Write-Host "13   $out13" -ForegroundColor Yellow

$despues = ContarUsuarios
Write-Host "`nUsuarios después de las pruebas: $despues (antes: $antes)" -ForegroundColor Cyan
if ($antes -match '^\d+$' -and $despues -match '^\d+$') {
  if ($antes -eq $despues) {
    Write-Host "La tabla NO fue alterada por las pruebas 3 y 9." -ForegroundColor Green
  } else {
    Write-Host "ALERTA: cambió el número de filas." -ForegroundColor Red
  }
} else {
  Write-Host "No se pudo verificar el conteo: define DATABASE_URL o ejecuta desde api-usuarios con .env." -ForegroundColor Yellow
}
