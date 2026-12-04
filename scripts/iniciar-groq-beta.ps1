$ErrorActionPreference = 'Stop'
# This launcher never configures billing or writes a key to disk.
Remove-Item Env:DI_BETA_GROQ_KEY,Env:DI_BETA_GROQ_FREE,Env:DI_BETA_GROQ_SYNTHETIC -ErrorAction SilentlyContinue
$confirm = Read-Host 'Confirme organizacion Groq Free dedicada, sin metodo de pago ni datos reales: FREE-SIN-PAGO-5433'
if ($confirm -cne 'FREE-SIN-PAGO-5433') { throw 'Activacion cancelada' }
$secret = Read-Host 'Clave API Groq de la organizacion Free (entrada oculta)' -AsSecureString
try {
    $env:DI_BETA_GROQ_KEY = [System.Net.NetworkCredential]::new('', $secret).Password
    if ($env:DI_BETA_GROQ_KEY -cnotmatch '^gsk_[A-Za-z0-9_-]{20,200}$') { throw 'Formato de clave no admitido' }
    $env:DI_BETA_GROQ_FREE = '1'
    $env:DI_BETA_GROQ_SYNTHETIC = '1'
    $env:DI_BETA_IA_GENERAL_LOCAL = '0'
    Remove-Item Env:DI_BETA_IA_MODELO_LOCAL -ErrorAction SilentlyContinue
    & (Join-Path $PSScriptRoot 'entorno-aceptacion-beta.ps1') -Mode start
} finally {
    $secret.Dispose()
    Remove-Item Env:DI_BETA_GROQ_KEY,Env:DI_BETA_GROQ_FREE,Env:DI_BETA_GROQ_SYNTHETIC -ErrorAction SilentlyContinue
}
