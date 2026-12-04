# Windows DPAPI: only the same Windows user on the same computer can decrypt this file.
# Store outside the repo and acceptance document storage. No plaintext key on disk.
param([Parameter(Mandatory=$true)][ValidateSet('configure','load','remove')][string]$Action)
$ErrorActionPreference = 'Stop'
if (-not $env:LOCALAPPDATA -or [Environment]::OSVersion.Platform -ne 'Win32NT') { throw 'Configuracion Groq requiere Windows y LOCALAPPDATA.' }
$dir = Join-Path $env:LOCALAPPDATA 'DI_Beta_Groq_Free'
$path = Join-Path $dir 'free-key-v1.xml'
function Assert-SafeItem([string]$p,[bool]$directory) {
    $item = Get-Item -LiteralPath $p -Force
    if ($item.PSIsContainer -ne $directory -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Ruta de configuracion Groq no valida.' }
}
if (Test-Path -LiteralPath $dir) { Assert-SafeItem $dir $true }
if (Test-Path -LiteralPath $path) { Assert-SafeItem $path $false }
if ($Action -eq 'remove') {
    if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
    return
}
if ($Action -eq 'configure') {
    if ((Read-Host 'Confirme organizacion Groq Free dedicada, sin metodo de pago ni datos reales: FREE-SIN-PAGO-5433') -cne 'FREE-SIN-PAGO-5433') { throw 'Configuracion cancelada' }
    $secret = Read-Host 'Clave API Groq de la organizacion Free (entrada oculta)' -AsSecureString
    try {
        $plain = [System.Net.NetworkCredential]::new('', $secret).Password
        if ($plain -cnotmatch '^gsk_[A-Za-z0-9_-]{20,200}$') { throw 'Formato de clave no admitido' }
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
        Assert-SafeItem $dir $true
        # Export-Clixml of SecureString is encrypted by Windows DPAPI, not plaintext.
        $tmp = Join-Path $dir ([guid]::NewGuid().ToString('N') + '.tmp')
        try {
            Export-Clixml -InputObject $secret -LiteralPath $tmp -Depth 1
            if (Test-Path -LiteralPath $path) { [IO.File]::Replace($tmp,$path,$null) } else { [IO.File]::Move($tmp,$path) }
        } finally { if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force } }
        Write-Host 'Configuracion Free guardada cifrada para este usuario de Windows.'
    } finally { $secret.Dispose(); Remove-Variable plain,secret -ErrorAction SilentlyContinue }
    return
}
if (-not (Test-Path -LiteralPath $path)) { return }
$secret = Import-Clixml -LiteralPath $path
if ($secret -isnot [Security.SecureString]) { throw 'Configuracion Groq no reconocida. Configure de nuevo.' }
try {
    $plain = [System.Net.NetworkCredential]::new('', $secret).Password
    if ($plain -cnotmatch '^gsk_[A-Za-z0-9_-]{20,200}$') { throw 'Configuracion Groq no valida.' }
    $env:DI_BETA_GROQ_KEY = $plain
    $env:DI_BETA_GROQ_FREE = '1'
    $env:DI_BETA_GROQ_SYNTHETIC = '1'
    $env:DI_BETA_IA_GENERAL_LOCAL = '0'
    Remove-Item Env:DI_BETA_IA_MODELO_LOCAL -ErrorAction SilentlyContinue
    Write-Host 'Groq Free de prueba habilitado mediante configuracion local cifrada.'
} finally { $secret.Dispose(); Remove-Variable plain,secret -ErrorAction SilentlyContinue }
