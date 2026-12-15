# Crea la llave con la que se firma MAREA para Android (una sola vez).
# La llave y su contrasena quedan FUERA del repositorio, en Documentos\MAREA-llave.
# Con -SoloLlave no guia para guardar los secretos en GitHub.
param([switch]$SoloLlave)
$ErrorActionPreference = 'Stop'
$carpeta = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'MAREA-llave'
$llave = Join-Path $carpeta 'marea.jks'
$archivoClave = Join-Path $carpeta 'contrasena.txt'
$props = Join-Path $PSScriptRoot '..\android\key.properties'
$keytool = 'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe'

if (Test-Path $llave) {
  Write-Host 'La llave ya existe; se usa la misma.'
  $env:MAREA_CLAVE = (Get-Content $archivoClave -Raw).Trim()
} else {
  New-Item -ItemType Directory -Force $carpeta | Out-Null
  $bytes = New-Object byte[] 24
  [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
  $env:MAREA_CLAVE = -join ($bytes | ForEach-Object { $_.ToString('x2') })
  [IO.File]::WriteAllText($archivoClave, $env:MAREA_CLAVE)
  $ErrorActionPreference = 'Continue'
  & $keytool -genkeypair -keystore $llave -storetype PKCS12 -alias marea -keyalg RSA -keysize 2048 -validity 10000 -dname 'CN=MAREA' -storepass:env MAREA_CLAVE
  if ($LASTEXITCODE -ne 0) { throw 'No se pudo crear la llave.' }
}
$ErrorActionPreference = 'Continue'
$ruta = $llave -replace '\\', '/'
[IO.File]::WriteAllText($props, "storeFile=$ruta`nstorePassword=$env:MAREA_CLAVE`nkeyAlias=marea`nkeyPassword=$env:MAREA_CLAVE`n")

$huella = & $keytool -list -v -keystore $llave -alias marea -storepass:env MAREA_CLAVE | Select-String 'SHA1:'
Write-Host "Huella (no es secreta): $huella"

if ($SoloLlave) { Remove-Item Env:MAREA_CLAVE; return }

Set-Clipboard ([Convert]::ToBase64String([IO.File]::ReadAllBytes($llave)))
Write-Host ''
Write-Host '1) En GitHub crea el secreto  ANDROID_KEYSTORE_BASE64  y pega (Ctrl+V).'
Read-Host '   Cuando lo hayas guardado, presiona Enter aqui'
Set-Clipboard $env:MAREA_CLAVE
Write-Host '2) Crea el secreto  ANDROID_KEYSTORE_PASSWORD  y pega (Ctrl+V).'
Read-Host '   Cuando lo hayas guardado, presiona Enter aqui'
Set-Clipboard ' '
Remove-Item Env:MAREA_CLAVE
Write-Host "Listo. Guarda una copia de $carpeta en un lugar seguro: sin ella no podras actualizar la app."
