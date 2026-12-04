# Verificación del servicio publicado (Anexo 3)
# Uso:
#   pwsh -File pruebas\verificar-produccion.ps1 -ApiUrl "https://tu-servicio.onrender.com"
#   pwsh -File pruebas\verificar-produccion.ps1 -ApiUrl "https://tu-servicio.onrender.com" -Flood 130
param(
  [Parameter(Mandatory = $true)][string]$ApiUrl,
  [int]$Flood = 130
)

$ErrorActionPreference = 'Stop'
$ApiUrl = $ApiUrl.TrimEnd('/')
$raiz = Split-Path -Parent $PSScriptRoot
Set-Location $raiz

$https = $ApiUrl -match '^https://'
$saludOk = $false
$usuariosOk = $false
$filas = 0
$tiene429 = $false
$sinPoweredBy = $false
$nosniff = $false

Write-Host "`n=== VERIFICACIÓN DE PRODUCCIÓN ===" -ForegroundColor Cyan
Write-Host "API: $ApiUrl"
if (-not $https) {
  Write-Host "ADVERTENCIA: la URL no empieza con https:// (en producción debe ser HTTPS)." -ForegroundColor Yellow
}

# 1. Salud (con tiempo de respuesta; el plan gratuito puede tardar ~1 minuto si está dormido)
Write-Host "`n1) GET /api/salud" -ForegroundColor Cyan
$reloj = [System.Diagnostics.Stopwatch]::StartNew()
try {
  $r = Invoke-WebRequest "$ApiUrl/api/salud" -SkipHttpErrorCheck -TimeoutSec 120
  $reloj.Stop()
  $json = $r.Content | ConvertFrom-Json
  $saludOk = [int]$r.StatusCode -eq 200
  $sinPoweredBy = $null -eq $r.Headers['X-Powered-By']
  $nosniff = "$($r.Headers['X-Content-Type-Options'])" -match 'nosniff'
  Write-Host ("   HTTP {0} en {1:N1} s" -f [int]$r.StatusCode, $reloj.Elapsed.TotalSeconds)
  Write-Host "   estado=$($json.estado); entorno=$($json.entorno); version=$($json.version)"
  Write-Host "   X-Powered-By ausente=$sinPoweredBy; X-Content-Type-Options=$($r.Headers['X-Content-Type-Options'])"
} catch {
  Write-Host "   ERROR: $($_.Exception.Message)" -ForegroundColor Red
}

# 2. Usuarios
Write-Host "`n2) GET /api/usuarios" -ForegroundColor Cyan
try {
  $r = Invoke-WebRequest "$ApiUrl/api/usuarios" -SkipHttpErrorCheck -TimeoutSec 120
  $arr = @($r.Content | ConvertFrom-Json)
  $filas = $arr.Count
  $usuariosOk = [int]$r.StatusCode -eq 200 -and $filas -gt 0
  Write-Host "   HTTP $([int]$r.StatusCode); filas=$filas"
  if ($filas -gt 0) {
    $arr | Select-Object id, nombre, correo | Format-Table -AutoSize
  }
} catch {
  Write-Host "   ERROR: $($_.Exception.Message)" -ForegroundColor Red
}

# 3. Flood contra tu propio servicio
Write-Host "`n3) Flood de $Flood peticiones (debe aparecer 429)" -ForegroundColor Cyan
try {
  $env:API_URL = $ApiUrl
  $salida = (& node scripts/pruebas-abuso.js flood $Flood 2>&1 | Out-String).Trim()
  Write-Host "   $salida"
  $tiene429 = $salida -match "'429'\s*:\s*[1-9]"
} catch {
  Write-Host "   ERROR al ejecutar el flood: $($_.Exception.Message)" -ForegroundColor Red
}

# 4. Resumen
Write-Host "`n=== RESUMEN ===" -ForegroundColor Cyan
$resumen = @(
  [pscustomobject]@{ Criterio = 'URL con HTTPS'; Cumple = if ($https) { 'Sí' } else { 'No' } },
  [pscustomobject]@{ Criterio = '/api/salud responde 200'; Cumple = if ($saludOk) { 'Sí' } else { 'No' } },
  [pscustomobject]@{ Criterio = 'Sin X-Powered-By y con nosniff'; Cumple = if ($sinPoweredBy -and $nosniff) { 'Sí' } else { 'No' } },
  [pscustomobject]@{ Criterio = '/api/usuarios responde 200 con datos'; Cumple = if ($usuariosOk) { 'Sí' } else { 'No' } },
  [pscustomobject]@{ Criterio = 'El flood devuelve 429'; Cumple = if ($tiene429) { 'Sí' } else { 'No' } }
)
$resumen | Format-Table -AutoSize

if (-not $tiene429) {
  Write-Host "Pista: si no hay 429, revisa que RATE_LIMIT_MAX=100 en Render y que el servicio se haya reiniciado." -ForegroundColor Yellow
}
Write-Host "`nTiempo de la primera respuesta: $([math]::Round($reloj.Elapsed.TotalSeconds, 1)) s" -ForegroundColor Cyan
