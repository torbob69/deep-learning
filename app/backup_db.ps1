$ErrorActionPreference = "Continue"
Set-Location $PSScriptRoot

$name = "volty_$(Get-Date -Format 'yyyyMMdd_HHmmss').dump"
New-Item -ItemType Directory -Force backups | Out-Null

# Dump ditulis di dalam container lalu disalin: redirect ">" di PowerShell 5.1 merusak file biner.
docker compose exec -T db sh -c "pg_dump -U `$POSTGRES_USER -d `$POSTGRES_DB -Fc -f /tmp/$name && pg_restore --list /tmp/$name > /dev/null"
$ok = $LASTEXITCODE -eq 0
if ($ok) {
    docker compose cp "db:/tmp/$name" "backups/$name"
    $ok = $LASTEXITCODE -eq 0
}
docker compose exec -T db rm -f "/tmp/$name"

if (-not $ok) {
    Write-Error "Backup gagal. Pastikan container db menyala (docker compose ps)."
    exit 1
}
Write-Output "Backup tersimpan: $PSScriptRoot\backups\$name"
