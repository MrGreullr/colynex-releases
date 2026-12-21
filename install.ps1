[CmdletBinding()]
param(
    [ValidateSet("local", "vps", "docker")]
    [string]$Mode = "local",

    [ValidateSet("postgres", "sqlserver")]
    [string]$Db = "postgres",

    [ValidateSet("stable", "canary")]
    [string]$Channel = "stable",

    [string]$Dir = "$env:ProgramData\Colynex",
    [string]$ConnectionString = "",
    [string]$ManifestUrl = "https://raw.githubusercontent.com/MrGreullr/colynex-releases/main/manifest.json"
)

$ErrorActionPreference = "Stop"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host " Colynex Enterprise Installer (Mode: $Mode | DB: $Db | Channel: $Channel)" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

New-Item -ItemType Directory -Path $Dir -Force | Out-Null
$envFile = Join-Path $Dir ".env"

function New-RandomBase64([int]$bytes) {
    $buf = New-Object byte[] $bytes
    [System.Security.Cryptography.RandomNumberGenerator]::Fill($buf)
    return [Convert]::ToBase64String($buf)
}

function New-RandomHex([int]$bytes) {
    $buf = New-Object byte[] $bytes
    [System.Security.Cryptography.RandomNumberGenerator]::Fill($buf)
    return ([BitConverter]::ToString($buf) -replace '-', '').ToLowerInvariant()
}

if (-not (Test-Path $envFile)) {
    $jwtSecret = New-RandomBase64 48
    $encKey = New-RandomBase64 32
    $dbPass = New-RandomHex 16

    if ($Db -eq "sqlserver") {
        $provider = "SqlServer"
        $conn = if ($ConnectionString) { $ConnectionString } else { "Server=localhost,1433;Database=ColynexDb;User Id=sa;Password=$dbPass;TrustServerCertificate=True;" }
    } else {
        $provider = "PostgreSQL"
        $dbHost = if ($Mode -eq "docker") { "postgres" } else { "localhost" }
        $conn = if ($ConnectionString) { $ConnectionString } else { "Host=$dbHost;Port=5432;Database=colynex;Username=colynex;Password=$dbPass" }
    }

    @"
ASPNETCORE_ENVIRONMENT=Production
DatabaseProvider=$provider
DatabaseSettings__Provider=$provider
ConnectionStrings__DefaultConnection=$conn
ConnectionStrings__ProdDefaultConnection=$conn
ConnectionStrings__ProdPostgresConnection=$conn
Jwt__Secret=$jwtSecret
SecuritySettings__EncryptionKey=$encKey
EncryptionKey=$encKey
ControlPlaneSettings__Enabled=true
ControlPlaneSettings__BaseUrl=https://colynex-control-plane.runasp.net
ControlPlaneSettings__HeartbeatIntervalMinutes=360
POSTGRES_USER=colynex
POSTGRES_PASSWORD=$dbPass
POSTGRES_DB=colynex
SystemUpdates__ManifestUrl=$ManifestUrl
"@ | Set-Content -Path $envFile -Encoding UTF8
    Write-Host "[1/3] Generated secure .env at $envFile"
} else {
    Write-Host "[1/3] Preserving existing $envFile"
}

if ($Mode -eq "docker") {
    $tag = if ($Channel -eq "canary") { "canary" } else { "latest" }
    @"
services:
  postgres:
    image: postgres:17-alpine
    restart: unless-stopped
    environment:
      POSTGRES_USER: `${POSTGRES_USER:-colynex}
      POSTGRES_PASSWORD: `${POSTGRES_PASSWORD}
      POSTGRES_DB: `${POSTGRES_DB:-colynex}
    volumes:
      - colynex_pgdata:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U colynex"]
      interval: 5s
      timeout: 5s
      retries: 10

  colynex:
    image: ghcr.io/mrgreullr/colynex:$tag
    restart: unless-stopped
    env_file: .env
    ports:
      - "8080:8080"
    depends_on:
      postgres:
        condition: service_healthy
    volumes:
      - colynex_media:/app/media
      - colynex_logs:/app/Logs
      - colynex_dpkeys:/root/.aspnet/DataProtection-Keys

volumes:
  colynex_pgdata:
  colynex_media:
  colynex_logs:
  colynex_dpkeys:
"@ | Set-Content -Path (Join-Path $Dir "docker-compose.yml") -Encoding UTF8

    Push-Location $Dir
    try {
        docker compose pull
        docker compose up -d
    } finally {
        Pop-Location
    }
    Write-Host "[3/3] Colynex is running in Docker on http://localhost:8080" -ForegroundColor Green
    return
}

Write-Host "[2/3] Fetching release manifest from $ManifestUrl..."
$manifest = Invoke-RestMethod -Uri $ManifestUrl -Method Get
$asset = $manifest.channels.$Channel.assets.'win-x64'
if (-not $asset) {
    throw "No win-x64 asset found for channel '$Channel'."
}

$tmpZip = Join-Path $env:TEMP "colynex-win-x64.zip"
Invoke-WebRequest -Uri $asset.url -OutFile $tmpZip

$actualHash = (Get-FileHash -Path $tmpZip -Algorithm SHA256).Hash.ToLowerInvariant()
if ($actualHash -ne $asset.sha256.ToLowerInvariant()) {
    Remove-Item $tmpZip -Force
    throw "SHA-256 verification failed! Expected $($asset.sha256), got $actualHash"
}

Expand-Archive -Path $tmpZip -DestinationPath $Dir -Force
Remove-Item $tmpZip -Force

Write-Host "[3/3] Colynex installed to $Dir. Start with: $Dir\Colynex.Server.exe" -ForegroundColor Green
