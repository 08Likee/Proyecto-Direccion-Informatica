# Configuracion local exclusiva de la base de pruebas. No ejecuta migraciones.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$psql = 'C:\Program Files\PostgreSQL\16\bin\psql.exe'
if (-not (Test-Path -LiteralPath $psql)) { throw 'No se encontro psql de PostgreSQL 16.' }
# Evitar guardar secretos en un archivo que Git no ignore.
& git -C $root check-ignore -q .env
if ($LASTEXITCODE -ne 0) { throw 'Git no ignora .env. No se guardaran credenciales.' }
$envFile = Join-Path $root '.env'
if (Test-Path -LiteralPath $envFile) { throw 'Ya existe .env. Renombralo o revisalo localmente antes de volver a configurar.' }
$oldPassword = $env:PGPASSWORD
$urls = @{}
try {
    foreach ($role in @('di_beta_portal','di_beta_seguridad')) {
        $secret = Read-Host "Password PostgreSQL de $role" -AsSecureString
        try {
            $plain = [System.Net.NetworkCredential]::new('', $secret).Password
            if ([string]::IsNullOrEmpty($plain)) { throw 'Password vacia.' }
            $env:PGPASSWORD = $plain
            & $psql -X -w -h 127.0.0.1 -p 5432 -U $role -d direccion_informatica_pruebas -v ON_ERROR_STOP=1 -c 'SELECT current_user, current_database();'
            if ($LASTEXITCODE -ne 0) { throw "No se pudo conectar como $role. No se ha escrito .env." }
            $encoded = [uri]::EscapeDataString($plain)
            $urls[$role] = "postgresql://${role}:${encoded}@127.0.0.1:5432/direccion_informatica_pruebas"
        } finally {
            $secret.Dispose()
            Remove-Variable plain,encoded,secret -ErrorAction SilentlyContinue
            Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue
        }
    }
    $content = "DATABASE_URL=$($urls['di_beta_portal'])`nSECURITY_DATABASE_URL=$($urls['di_beta_seguridad'])`n"
    [System.IO.File]::WriteAllText($envFile,$content,[System.Text.UTF8Encoding]::new($false))
    # Eliminar variables antiguas de esta sesion, para usar el nuevo archivo local.
    Remove-Item Env:DATABASE_URL,Env:SECURITY_DATABASE_URL -ErrorAction SilentlyContinue
    Write-Host 'Conexiones verificadas y .env local creado. No lo compartas ni lo subas a Git.' -ForegroundColor Green
} finally {
    if ($null -ne $oldPassword) { $env:PGPASSWORD = $oldPassword } else { Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue }
    $urls.Clear()
    Remove-Variable content,oldPassword -ErrorAction SilentlyContinue
}
