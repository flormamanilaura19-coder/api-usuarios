# Matriz de pruebas - Anexo 3 (Ficha Practica N.º 2)
# Uso: pwsh -File pruebas/matriz.ps1
$ErrorActionPreference = 'Stop'
$base = 'http://localhost:3000'
$script:resultados = @()

function Invoke-Caso {
  param(
    [string]$Numero,
    [string]$Metodo,
    [string]$Ruta,
    [string]$Cuerpo = $null
  )

  $params = @{
    Uri                = "$base$Ruta"
    Method             = $Metodo
    SkipHttpErrorCheck = $true
    TimeoutSec         = 10
  }

  if ($null -ne $Cuerpo) {
    $params['Body']        = $Cuerpo
    $params['ContentType'] = 'application/json'
  }

  $resp = Invoke-WebRequest @params
  $texto = if ([string]::IsNullOrWhiteSpace($resp.Content)) { '(sin cuerpo)' } else { $resp.Content }

  $script:resultados += [pscustomobject]@{
    'N.º'     = $Numero
    Metodo    = $Metodo
    Ruta      = $Ruta
    'HTTP'    = [int]$resp.StatusCode
    Respuesta = $texto
  }

  return $resp
}

Write-Host "`n=== MATRIZ DE PRUEBAS (11 casos) ===" -ForegroundColor Cyan

Invoke-Caso '1'  'GET'    '/api/usuarios' | Out-Null
Invoke-Caso '2'  'GET'    '/api/usuarios/1' | Out-Null
Invoke-Caso '3'  'GET'    '/api/usuarios/999' | Out-Null
Invoke-Caso '4'  'GET'    '/api/usuarios/abc' | Out-Null

$cuerpoMario = '{"nombre":"Mario Ccori Yucra","correo":"Mario.Ccori@example.com","telefono":"953456789"}'
$caso5 = Invoke-Caso '5' 'POST' '/api/usuarios' $cuerpoMario
Invoke-Caso '6'  'POST'   '/api/usuarios' $cuerpoMario | Out-Null
Invoke-Caso '7'  'POST'   '/api/usuarios' '{"nombre":"Al","correo":"sin-arroba"}' | Out-Null
Invoke-Caso '8'  'POST'   '/api/usuarios' '{"nombre": "Ana", "correo":' | Out-Null

$idMario = ($caso5.Content | ConvertFrom-Json).id
Write-Host "Id creado en el caso 5: $idMario" -ForegroundColor Yellow

$cuerpoPut = '{"nombre":"Mario Ccori Yucra","correo":"mario.ccori@example.com","telefono":"953000000"}'
Invoke-Caso '9'  'PUT'    "/api/usuarios/$idMario" $cuerpoPut | Out-Null

Invoke-Caso '10' 'DELETE' "/api/usuarios/$idMario" | Out-Null
Invoke-Caso '11' 'DELETE' "/api/usuarios/$idMario" | Out-Null

$script:resultados |
  Select-Object 'N.º', Metodo, Ruta, 'HTTP',
    @{ n = 'Respuesta'; e = { $_.Respuesta.Substring(0, [Math]::Min(70, $_.Respuesta.Length)) } } |
  Format-Table -AutoSize -Wrap
