param([string]$Config = 'config/app.public.json')
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path $PSScriptRoot -Parent
Push-Location $projectRoot
try {
    $settings = Get-Content -LiteralPath $Config -Raw | ConvertFrom-Json
    if ($settings.PSObject.Properties.Name -contains 'ADMIN_TOKEN') {
        throw 'O APK público não pode incluir ADMIN_TOKEN. Use config/app.public.json.'
    }
    if (!$settings.API_URL -or !($settings.API_URL.StartsWith('https://'))) {
        throw 'Configure uma API_URL HTTPS no arquivo público.'
    }
    if (!(Test-Path -LiteralPath 'android/key.properties')) {
        & (Join-Path $PSScriptRoot 'init-android-signing.ps1')
    }
    & flutter build apk --release "--dart-define-from-file=$Config"
    if ($LASTEXITCODE -ne 0) { throw 'Falha na compilação do APK.' }
    $destination = 'build/distribution'
    New-Item -ItemType Directory -Force -Path $destination | Out-Null
    $apk = Join-Path $destination 'caca-ouro.apk'
    Copy-Item -LiteralPath 'build/app/outputs/flutter-apk/app-release.apk' -Destination $apk -Force
    $hash = (Get-FileHash -LiteralPath $apk -Algorithm SHA256).Hash.ToLowerInvariant()
    "$hash  caca-ouro.apk" | Set-Content -LiteralPath (Join-Path $destination 'SHA256SUMS.txt') -Encoding ASCII
    Write-Host "APK público e SHA256 disponíveis em $destination"
} finally {
    Pop-Location
}
