# Windows acceptance launcher. Secrets only in this child process; never writes .env.
param([Parameter(Mandatory=$true)][ValidateSet('start','stop','status','inventory','regression','flows','quality','backup')][string]$Mode)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root
if (-not $env:LOCALAPPDATA) { throw 'LOCALAPPDATA no disponible.' }
$cluster = Join-Path $env:LOCALAPPDATA 'DI_Beta1_Aceptacion_PG16'
$data = Join-Path $cluster 'data'
$log = Join-Path $cluster 'postgresql.log'
$profileDir = Join-Path $env:LOCALAPPDATA 'DI_Beta1_Aceptacion_Archivos'
$pgBin = 'C:\Program Files\PostgreSQL\16\bin'
$ctl = Join-Path $pgBin 'pg_ctl.exe'
$ready = Join-Path $pgBin 'pg_isready.exe'
foreach ($path in @($cluster,$data,$profileDir)) {
    $item = Get-Item -LiteralPath $path -Force
    if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Directorio de aceptacion no valido.' }
}
if (-not (Test-Path -LiteralPath $ctl) -or -not (Test-Path -LiteralPath $ready)) { throw 'PostgreSQL 16 no encontrado.' }
if ((Get-Content -LiteralPath (Join-Path $data 'PG_VERSION') -Raw).Trim() -ne '16') { throw 'Cluster de aceptacion no reconocido.' }
function Test-Ready {
    & $ready -q -h 127.0.0.1 -p 5433
    return ($LASTEXITCODE -eq 0)
}
function Assert-ClusterPort {
    $pidFile = Join-Path $data 'postmaster.pid'
    $info = @(Get-Content -LiteralPath $pidFile)
    if ($info.Count -lt 4 -or $info[3].Trim() -ne '5433') { throw 'El cluster no declara el puerto 5433; operacion cancelada.' }
}
function Assert-BackendStopped {
    if (Get-NetTCPConnection -LocalPort 3000 -State Listen -ErrorAction SilentlyContinue) { throw 'Puerto 3000 ocupado. Detenga el backend y otros trabajadores antes de continuar.' }
}
if ($Mode -eq 'stop') {
    Assert-BackendStopped
    & $ctl -D $data status
    $status = $LASTEXITCODE
    if ($status -eq 3) { Write-Host 'Cluster de aceptacion detenido.'; exit 0 }
    if ($status -ne 0) { throw 'No se pudo verificar el cluster.' }
    Assert-ClusterPort
    & $ctl -D $data -m fast -w stop
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo detener PostgreSQL de aceptacion.' }
    Write-Host 'Cluster 5433 detenido. No se modifico 5432.'
    exit 0
}
if ($Mode -ne 'status') { Assert-BackendStopped } else {
    $listener = @(Get-NetTCPConnection -LocalPort 3000 -State Listen -ErrorAction SilentlyContinue)
    if ($listener.Count) { Write-Host ('Puerto 3000 ocupado por PID: ' + (($listener.OwningProcess | Sort-Object -Unique) -join ', ')) } else { Write-Host 'Puerto 3000 libre.' }
}
if ($Mode -in @('start','inventory','regression','flows','quality','backup') -and -not (Test-Ready)) {
    & $ctl -D $data status
    if ($LASTEXITCODE -ne 3) { throw 'Estado del cluster no permite iniciar; revise el registro postgresql.log.' }
    & $ctl -D $data -l $log -o '-p 5433 -h 127.0.0.1' -w start
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo iniciar el cluster de aceptacion.' }
}
if (-not (Test-Ready)) { throw 'PostgreSQL 5433 no responde. Use beta:start para iniciar el entorno.' }
& $ctl -D $data status
if ($LASTEXITCODE -ne 0) { throw 'El cluster de aceptacion no se identifica como activo.' }
Assert-ClusterPort
function New-Url([string]$Role) {
    $secret = Read-Host "Contrasena PostgreSQL de $Role (5433)" -AsSecureString
    try {
        $plain = [System.Net.NetworkCredential]::new('', $secret).Password
        if ([string]::IsNullOrEmpty($plain)) { throw 'Contrasena vacia.' }
        $encoded = [Uri]::EscapeDataString($plain)
        return "postgresql://${Role}:${encoded}@127.0.0.1:5433/direccion_informatica_pruebas"
    } finally { $secret.Dispose(); Remove-Variable plain,encoded,secret -ErrorAction SilentlyContinue }
}
try {
    $env:DATABASE_URL = New-Url 'di_beta_portal'
    $env:SECURITY_DATABASE_URL = New-Url 'di_beta_seguridad'
    $env:USERPROFILE = $profileDir
    $env:DI_BETA_MAIL_CAPTURE = '1'
    $env:DI_BETA_NOTICE_MAIL = '0'
    $env:DI_BETA_SECURITY_MAIL = '0'
    $env:DI_BETA_PUSH = '0'
    $env:BETA_PUBLICAR_REGISTRO_UNIVERSITARIO = '0'
    if ($Mode -in @('start','regression','flows','quality')) {
        & npm.cmd run build -w backend
        if ($LASTEXITCODE -ne 0) { throw 'Compilacion backend fallida.' }
        Assert-BackendStopped
    }
    if ($Mode -eq 'flows') {
        Write-Host 'Se crearan 1 cuenta ficticia, 4 solicitudes y 1 publicacion de prueba; se conservaran historial y auditoria. No se enviara correo ni push real.'
        if ((Read-Host 'Escriba PROBAR-5433 para confirmar') -cne 'PROBAR-5433') { throw 'Prueba de escritura cancelada.' }
        $env:BETA_FLOW_CONFIRM = 'PROBAR-5433'
        $env:BETA_FLOW_DIRECTOR_EMAIL = Read-Host 'Correo del Director vigente de aceptacion'
        $secret = Read-Host 'Contrasena del Director de aceptacion' -AsSecureString
        try { $env:BETA_FLOW_DIRECTOR_PASSWORD = [System.Net.NetworkCredential]::new('', $secret).Password } finally { $secret.Dispose(); Remove-Variable secret -ErrorAction SilentlyContinue }
    }
    if ($Mode -eq 'backup') {
        $destination = Read-Host 'Carpeta existente en volumen independiente y protegido (ruta absoluta)'
        $item = Get-Item -LiteralPath $destination -Force
        if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Destino no valido.' }
        $destination = $item.FullName
        $volume = [IO.Path]::GetPathRoot($destination)
        if ($volume -notmatch '^[A-Za-z]:\\$' -or $volume -eq [IO.Path]::GetPathRoot($profileDir) -or $volume -eq [IO.Path]::GetPathRoot($root)) { throw 'Se requiere otro volumen local; confirme ademas independencia fisica.' }
        $allowed = @([Security.Principal.WindowsIdentity]::GetCurrent().User.Value,'S-1-5-18','S-1-5-32-544','S-1-3-0')
        $acl = Get-Acl -LiteralPath $destination
        foreach ($rule in $acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])) {
            if ($rule.AccessControlType -eq 'Allow' -and $rule.IdentityReference.Value -notin $allowed) { throw 'ACL del destino concede acceso adicional; use una carpeta restringida.' }
        }
        if ((Read-Host 'Confirme volumen fisicamente independiente y protegido, sin escritores externos: RESPALDAR-5433') -cne 'RESPALDAR-5433') { throw 'Respaldo cancelado.' }
        $env:BETA_BACKUP_DEST = $destination
        $env:BETA_BACKUP_CONFIRM = 'RESPALDAR-5433'
        $env:BETA_BACKUP_PGBIN = $pgBin
        $secret = Read-Host 'Contrasena de postgres (5433) para respaldo' -AsSecureString
        try { $env:BETA_BACKUP_PASSWORD = [System.Net.NetworkCredential]::new('', $secret).Password } finally { $secret.Dispose(); Remove-Variable secret -ErrorAction SilentlyContinue }
        Assert-BackendStopped
    }
    & node --experimental-strip-types scripts/entorno-aceptacion-beta.mjs $Mode
    $result = $LASTEXITCODE
    if ($result -ne 0) { exit $result }
} finally {
    Remove-Item Env:DATABASE_URL,Env:SECURITY_DATABASE_URL,Env:BETA_FLOW_DIRECTOR_EMAIL,Env:BETA_FLOW_DIRECTOR_PASSWORD,Env:BETA_FLOW_CONFIRM,Env:BETA_BACKUP_DEST,Env:BETA_BACKUP_CONFIRM,Env:BETA_BACKUP_PGBIN,Env:BETA_BACKUP_PASSWORD -ErrorAction SilentlyContinue
}
