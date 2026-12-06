# BondiUY: un solo comando para todo.
#
#   bondi                 abre la app en modo simulado (prende el emulador si hace falta)
#   bondi demo            abre la demo (viajes grabados, sin servidores) en el emulador
#   bondi web             compila la demo web en build\web (para bondiuy.medanolabs.com o el portfolio)
#   bondi apk             compila dist\BondiUY-demo.apk (la demo), dist\BondiUY.apk (la app real)
#                         y dist\BondiUY-dev.apk (modo simulado, para probar)
#   bondi real            usa GPS y buses reales (necesita config/dev.json para buses en vivo)
#   bondi grabado         sin red: viaje grabado Saldanha da Gama -> Plaza Independencia
#   bondi test            corre todas las pruebas (capturas en build/capturas)
#   bondi emulador        solo prende el emulador
#   bondi deps            actualiza dependencias (tras cambiar pubspec.yaml)
#
# (Sin tildes a proposito: PowerShell 5.1 lee mal los .ps1 UTF-8 sin BOM.)

param(
  [ValidateSet('simulado', 'real', 'grabado', 'demo', 'web', 'apk', 'test', 'emulador', 'deps', 'ayuda')]
  [string]$Comando = 'simulado',
  # Solo para `web`: ruta donde se va a servir (el portfolio usa /apps/bondiuy/).
  [string]$Base = '/'
)

$ErrorActionPreference = 'Stop'
$Raiz = Split-Path -Parent $PSScriptRoot
$Flutter = Join-Path $Raiz '..\bondi-uy-flutter\flutter\bin\flutter.bat'
$Sdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk'
$Adb = Join-Path $Sdk 'platform-tools\adb.exe'
$EmuExe = Join-Path $Sdk 'emulator\emulator.exe'
$Avd = 'bondi_api35'

function Paso($texto) { Write-Host "`n==> $texto" -ForegroundColor Cyan }
function Ok($texto) { Write-Host "    $texto" -ForegroundColor Green }
function Falla($texto) { Write-Host "    $texto" -ForegroundColor Red; exit 1 }

function Emulador-Listo {
  $d = & $Adb devices 2>$null | Select-String 'emulator-\d+\s+device'
  if (-not $d) { return $false }
  $b = (& $Adb -s emulator-5554 shell getprop sys.boot_completed 2>$null)
  return ($b -and $b.Trim() -eq '1')
}

function Prender-Emulador {
  Paso 'Emulador Android'
  if (Emulador-Listo) { Ok 'ya estaba prendido'; return }
  $d = & $Adb devices 2>$null | Select-String 'emulator-\d+'
  if (-not $d) {
    Ok "prendiendo $Avd..."
    Start-Process $EmuExe -ArgumentList '-avd', $Avd, '-no-snapshot-save', '-no-boot-anim', '-gpu', 'swiftshader_indirect' `
      -WindowStyle Normal | Out-Null
  }
  for ($i = 0; $i -lt 90; $i++) {
    if (Emulador-Listo) { Ok 'listo'; return }
    Start-Sleep -Seconds 3
  }
  Falla 'el emulador no termino de arrancar'
}

function Dependencias {
  Paso 'Dependencias'
  # Flutter en Windows pide "Modo desarrollador" para los plugins de
  # escritorio; se ocultan esas carpetas un momento para no necesitarlo.
  $escritorio = @('windows', 'linux', 'macos') | Where-Object { Test-Path (Join-Path $Raiz $_) }
  try {
    foreach ($d in $escritorio) { Rename-Item (Join-Path $Raiz $d) "_${d}_tmp" }
    Push-Location $Raiz
    & $Flutter pub get
  } finally {
    Pop-Location
    foreach ($d in $escritorio) { Rename-Item (Join-Path $Raiz "_${d}_tmp") $d }
  }
  Ok 'listas'
}

function Abrir-App($modo) {
  Paso "Abriendo BondiUY (modo $modo)"
  $argumentos = @('run', '-d', 'emulator-5554', '--no-pub', "--dart-define=BONDI_MODO=$modo")
  $config = Join-Path $Raiz 'config\dev.json'
  if (Test-Path $config) {
    $argumentos += "--dart-define-from-file=$config"
    Ok 'usando credenciales de config\dev.json'
  } elseif ($modo -eq 'real') {
    Ok 'sin config\dev.json: no habra buses en vivo (ver config\dev.example.json)'
  }
  Ok 'la primera vez tarda un par de minutos en compilar'
  Ok 'en esta ventana: r = recargar cambios, R = reiniciar, q = salir'
  Push-Location $Raiz
  try { & $Flutter @argumentos } finally { Pop-Location }
}

# Enlaces de la presentación web (se ven en pantallas anchas; un enlace vacío oculta su botón). El boton
# descarga directo el APK de la demo del ultimo release de GitHub (scripts/bondi.ps1 apk lo compila).
$UrlCodigo = 'https://github.com/Felichz/bondi-uy'
$UrlApk = 'https://github.com/Felichz/bondi-uy/releases/latest/download/BondiUY-demo.apk'
$UrlBackend = 'https://api.bondiuy.medanolabs.com'

function Compilar-Web {
  Paso "Compilando la demo web (base $Base)"
  Push-Location $Raiz
  try {
    & $Flutter build web --release --no-pub --pwa-strategy=none --base-href $Base `
      --dart-define=BONDI_MODO=demo "--dart-define=SOURCE_URL=$UrlCodigo" "--dart-define=APK_URL=$UrlApk"
    # Sin esto, si la compilacion fallaba quedaba el build\web anterior y
    # `npm run deploy` lo publicaba igual.
    if ($LASTEXITCODE -ne 0) { Falla 'no compilo (si cambio pubspec.yaml: bondi deps)' }
  } finally { Pop-Location }
  Ok "listo en $(Join-Path $Raiz 'build\web')"
  Ok 'publicar: npm run deploy (o npm run deploy:staging)'
}

function Compilar-Apk {
  # La demo (viajes grabados), la app real (GPS, planifica en el telefono,
  # buses en vivo y busqueda de lugares por nuestro backend) y la de prueba
  # (modo simulado: mantener apretado el mapa te ubica ahi y el viaje corre
  # solo, mas rapido).
  New-Item -ItemType Directory -Force (Join-Path $Raiz 'dist') | Out-Null
  foreach ($a in @(@('demo', 'BondiUY-demo.apk'), @('real', 'BondiUY.apk'), @('simulado', 'BondiUY-dev.apk'))) {
    Paso "Compilando $($a[1]) (modo $($a[0]))"
    Push-Location $Raiz
    try {
      & $Flutter build apk --release --no-pub "--dart-define=BONDI_MODO=$($a[0])" "--dart-define=BACKEND_URL=$UrlBackend"
      if ($LASTEXITCODE -ne 0) { Falla 'no compilo (si cambio pubspec.yaml: bondi deps)' }
      Copy-Item (Join-Path $Raiz 'build\app\outputs\flutter-apk\app-release.apk') (Join-Path $Raiz "dist\$($a[1])") -Force
    } finally { Pop-Location }
    Ok "listo: $(Join-Path $Raiz "dist\$($a[1])")"
  }
}

if (-not (Test-Path $Flutter)) { Falla "no encuentro Flutter en $Flutter" }

switch ($Comando) {
  'simulado' { Prender-Emulador; Abrir-App 'simulado' }
  'real' { Prender-Emulador; Abrir-App 'real' }
  'grabado' { Prender-Emulador; Abrir-App 'grabado' }
  'demo' { Prender-Emulador; Abrir-App 'demo' }
  'web' { Compilar-Web }
  'apk' { Compilar-Apk }
  'test' {
    Paso 'Pruebas'
    Push-Location $Raiz
    try { & $Flutter test --no-pub } finally { Pop-Location }
    Ok "capturas en $(Join-Path $Raiz 'build\capturas')"
  }
  'emulador' { Prender-Emulador }
  'deps' { Dependencias }
  'ayuda' { Get-Content $PSCommandPath -TotalCount 13 | Select-Object -Skip 1 }
}
