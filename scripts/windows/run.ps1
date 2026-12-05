# Runs the built JAR in the background from PowerShell.
#   .\run.ps1          start the app and wait for /health
#   .\run.ps1 -Stop    stop the app that was started from this repo's JAR
param([switch]$Stop)
$ErrorActionPreference = 'Stop'

# Locate the JAR relative to this script.
$RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$AppDir   = Join-Path $RepoRoot 'sample-app'
$Jar      = Join-Path $AppDir 'build\libs\terminal-quest-app.jar'
$RunDir   = Join-Path $AppDir 'build\run'
$OutLog   = Join-Path $RunDir 'app.out.log'
$ErrLog   = Join-Path $RunDir 'app.err.log'

# Finds java processes started with THIS JAR path, so no other process is ever touched.
function Get-AppProcesses {
    @(Get-CimInstance Win32_Process -Filter "Name = 'java.exe'" |
        Where-Object { $_.CommandLine -and $_.CommandLine.Contains($Jar) })
}

if ($Stop) {
    $procs = Get-AppProcesses
    if ($procs.Count -eq 0) {
        Write-Host 'No running app found for this JAR.'
        exit 0
    }
    foreach ($p in $procs) {
        Stop-Process -Id $p.ProcessId -ErrorAction SilentlyContinue
        Write-Host "Stopped PID $($p.ProcessId)"
    }
    exit 0
}

if (-not (Test-Path -LiteralPath $Jar)) {
    throw "JAR not found: $Jar. Run scripts\windows\build.ps1 first."
}
if ((Get-AppProcesses).Count -gt 0) {
    throw 'The app is already running. Stop it with: .\run.ps1 -Stop'
}

# The app inherits the current environment. Show the settings we read.
$port = if ($env:SERVER_PORT) { $env:SERVER_PORT } else { '8080' }
foreach ($name in 'APP_NAME', 'SERVER_PORT', 'LOG_LEVEL') {
    $value = [Environment]::GetEnvironmentVariable($name)
    if ($value) { Write-Host "$name=$value" } else { Write-Host "$name not set (app default)" }
}

New-Item -ItemType Directory -Force -Path $RunDir | Out-Null
Start-Process -FilePath 'java' -ArgumentList @('-jar', "`"$Jar`"") `
    -RedirectStandardOutput $OutLog -RedirectStandardError $ErrLog `
    -WindowStyle Hidden | Out-Null

# Wait up to 20 seconds for the app to answer /health.
$url = "http://127.0.0.1:$port/health"
$ok = $false
for ($i = 0; $i -lt 20; $i++) {
    if ((Get-AppProcesses).Count -gt 0) {
        & curl.exe -f -s --max-time 2 $url | Out-Null
        if ($LASTEXITCODE -eq 0) { $ok = $true; break }
    }
    Start-Sleep -Seconds 1
}

if (-not $ok) {
    Write-Host "Startup failed. Last log lines from $RunDir :" -ForegroundColor Red
    foreach ($log in $ErrLog, $OutLog) {
        if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Tail 10 }
    }
    foreach ($p in (Get-AppProcesses)) { Stop-Process -Id $p.ProcessId -ErrorAction SilentlyContinue }
    exit 1
}

$pids = (Get-AppProcesses | ForEach-Object { $_.ProcessId }) -join ', '
Write-Host "Started PID $pids. Health URL: http://localhost:$port/health"
Write-Host "Logs: $OutLog and $ErrLog"
Write-Host 'Stop it with: .\run.ps1 -Stop'
