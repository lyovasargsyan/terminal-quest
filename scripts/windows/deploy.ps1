# Builds the JAR on Windows, copies it with SCP to Ubuntu (WSL2) over local SSH,
# starts it there with scripts/linux/run.sh and checks /health.
#   .\deploy.ps1 -User lyova          deploy and start
#   .\deploy.ps1 -User lyova -Stop    stop the remote app
# No passwords or keys are stored here. SSH uses your own key and host-key checking stays ON.
param(
    [string]$User = $env:DEPLOY_USER,
    [int]$SshPort = $(if ($env:DEPLOY_SSH_PORT) { [int]$env:DEPLOY_SSH_PORT } else { 2222 }),
    [int]$AppPort = 8080,
    [string]$RemoteRepo = '~/terminal-quest',
    [switch]$Stop
)
$ErrorActionPreference = 'Stop'

if (-not $User) {
    throw 'Give the Ubuntu user name: .\deploy.ps1 -User <name> (or set DEPLOY_USER).'
}
$Target  = "${User}@localhost"
$RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Jar     = Join-Path $RepoRoot 'sample-app\build\libs\terminal-quest-app.jar'

# BatchMode makes ssh fail instead of waiting for a password if key login does not work.
function Invoke-Remote([string]$Command) {
    $output = & ssh -p $SshPort -o BatchMode=yes $Target $Command
    if ($LASTEXITCODE -ne 0) {
        throw "Remote command failed (exit $LASTEXITCODE): $Command`n$($output -join "`n")"
    }
    return $output
}

if ($Stop) {
    Write-Host '== Stopping the remote app'
    Write-Host ((Invoke-Remote "$RemoteRepo/scripts/linux/stop.sh") -join "`n")
    exit 0
}

Write-Host '== 1/6 Build and test on Windows'
& (Join-Path $PSScriptRoot 'build.ps1')
if (-not (Test-Path -LiteralPath $Jar)) { throw "JAR not found after build: $Jar" }
$localHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $Jar).Hash.ToLower()

Write-Host '== 2/6 Stop any previous remote run'
Write-Host ((Invoke-Remote "$RemoteRepo/scripts/linux/stop.sh") -join "`n")

Write-Host '== 3/6 Prepare ~/incoming on Ubuntu'
Invoke-Remote 'mkdir -p ~/incoming' | Out-Null

Write-Host '== 4/6 Copy the JAR with SCP'
& scp -P $SshPort -o BatchMode=yes $Jar "${Target}:~/incoming/"
if ($LASTEXITCODE -ne 0) { throw "scp failed with exit code $LASTEXITCODE" }

$remoteLine = (Invoke-Remote 'sha256sum ~/incoming/terminal-quest-app.jar') -join ' '
$remoteHash = ($remoteLine -split '\s+')[0].ToLower()
if ($remoteHash -ne $localHash) {
    throw "Hash mismatch. Windows: $localHash, Ubuntu: $remoteHash"
}
Write-Host "Hash OK: $localHash"

Write-Host '== 5/6 Start the app on Ubuntu'
Write-Host ((Invoke-Remote "$RemoteRepo/scripts/linux/run.sh") -join "`n")

Write-Host '== 6/6 Check /health on Ubuntu'
$health = (Invoke-Remote "curl -fsS http://localhost:$AppPort/health") -join ''
if ($health -notmatch '"status"\s*:\s*"UP"') {
    throw "Health check failed: $health"
}
Write-Host "Health OK: $health"
Write-Host "Deployed. Stop it with: .\scripts\windows\deploy.ps1 -User $User -Stop"
