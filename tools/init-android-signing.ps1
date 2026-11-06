$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path $PSScriptRoot -Parent
$androidRoot = Join-Path $projectRoot 'android'
$propertiesPath = Join-Path $androidRoot 'key.properties'
$keyPath = Join-Path $androidRoot 'treasure-release.jks'
if ((Test-Path -LiteralPath $propertiesPath) -or (Test-Path -LiteralPath $keyPath)) {
    throw 'A assinatura já existe. Preserve a chave e android/key.properties para as próximas versões.'
}
$keytool = Get-Command keytool -ErrorAction SilentlyContinue
$keytoolPath = if ($keytool) { $keytool.Source } else { 'C:/Program Files/Android/Android Studio/jbr/bin/keytool.exe' }
if (!(Test-Path -LiteralPath $keytoolPath)) { throw 'keytool não encontrado. Instale o JDK ou Android Studio e inclua keytool no PATH.' }
$passwordBytes = New-Object byte[] 32
$random = [System.Security.Cryptography.RandomNumberGenerator]::Create()
$random.GetBytes($passwordBytes)
$random.Dispose()
$env:TREASURE_SIGNING_PASSWORD = [Convert]::ToBase64String($passwordBytes)
try {
    & $keytoolPath -genkeypair -v -keystore $keyPath -storetype JKS -alias treasure -keyalg RSA -keysize 2048 -validity 10000 -dname 'CN=Busca ao Tesouro' -storepass:env TREASURE_SIGNING_PASSWORD -keypass:env TREASURE_SIGNING_PASSWORD
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao criar chave de assinatura.' }
    @(
        'storeFile=treasure-release.jks'
        "storePassword=$env:TREASURE_SIGNING_PASSWORD"
        "keyPassword=$env:TREASURE_SIGNING_PASSWORD"
        'keyAlias=treasure'
    ) | Set-Content -LiteralPath $propertiesPath -Encoding ASCII
} finally {
    Remove-Item Env:TREASURE_SIGNING_PASSWORD -ErrorAction SilentlyContinue
}
Write-Host 'Assinatura criada. Guarde uma cópia segura de android/treasure-release.jks e android/key.properties. Nunca publique esses arquivos.'
