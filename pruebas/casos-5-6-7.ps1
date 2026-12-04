# Comprobacion de los casos 5, 6 y 7 del Anexo 3
# Uso: pwsh -File pruebas/casos-5-6-7.ps1
$ErrorActionPreference = 'Stop'
$base = 'http://localhost:3000'
$correo = 'mario.ccori@example.com'

function Enviar {
  param([string]$Metodo, [string]$Ruta, [string]$Cuerpo = $null)
  $p = @{ Uri = "$base$Ruta"; Method = $Metodo; SkipHttpErrorCheck = $true; TimeoutSec = 10 }
  if ($null -ne $Cuerpo) { $p['Body'] = $Cuerpo; $p['ContentType'] = 'application/json' }
  Invoke-WebRequest @p
}

function Mostrar {
  param([string]$Caso, [int]$Esperado, $Resp)
  $ok = if ([int]$Resp.StatusCode -eq $Esperado) { 'PASA' } else { 'FALLA' }
  Write-Host "Caso $Caso -> HTTP $([int]$Resp.StatusCode) (esperado $Esperado) : $ok" -ForegroundColor $(if ($ok -eq 'PASA') { 'Green' } else { 'Red' })
  Write-Host "  Respuesta: $($Resp.Content)"
}

# Si ya existe de una corrida anterior, se elimina para repetir el caso 5 limpiamente
$lista = (Enviar 'GET' '/api/usuarios').Content | ConvertFrom-Json
$previo = $lista | Where-Object { $_.correo -eq $correo }
if ($previo) {
  Write-Host "Limpiando usuario previo con id $($previo.id)..." -ForegroundColor Yellow
  Enviar 'DELETE' "/api/usuarios/$($previo.id)" | Out-Null
  $lista = (Enviar 'GET' '/api/usuarios').Content | ConvertFrom-Json
}

Write-Host "`n=== CASOS 5, 6 Y 7 ===" -ForegroundColor Cyan

# Caso 5: correo NUEVO -> debe crear (201)
$c5 = Enviar 'POST' '/api/usuarios' '{"nombre":"Mario Ccori Yucra","correo":"Mario.Ccori@example.com","telefono":"953456789"}'
Mostrar '5 (POST valido)' 201 $c5
$id = ($c5.Content | ConvertFrom-Json).id

# Caso 6: MISMO cuerpo -> el correo ya existe (409)
$c6 = Enviar 'POST' '/api/usuarios' '{"nombre":"Mario Ccori Yucra","correo":"Mario.Ccori@example.com","telefono":"953456789"}'
Mostrar '6 (correo duplicado)' 409 $c6

# Caso 7: datos invalidos -> 400
$c7 = Enviar 'POST' '/api/usuarios' '{"nombre":"Al","correo":"sin-arroba"}'
Mostrar '7 (datos invalidos)' 400 $c7

Write-Host "`n=== COMPROBACION EN LA BASE ===" -ForegroundColor Cyan
$tras = (Enviar 'GET' '/api/usuarios').Content | ConvertFrom-Json
$coincidencias = @($tras | Where-Object { $_.correo -eq $correo })
Write-Host "Usuarios totales: $($tras.Count)"
Write-Host "Filas con correo $correo : $($coincidencias.Count) (debe ser 1, la del caso 5)"

# Limpieza: se elimina el usuario creado para dejar la base como estaba
if ($id) {
  $borrado = Enviar 'DELETE' "/api/usuarios/$id"
  Write-Host "Limpieza del usuario $id -> HTTP $([int]$borrado.StatusCode) (204 esperado)" -ForegroundColor Yellow
}

$final = (Enviar 'GET' '/api/usuarios').Content | ConvertFrom-Json
Write-Host "Usuarios al final: $($final.Count) (deben quedar los 3 originales)"
