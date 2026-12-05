# Builds the sample application on Windows: runs the tests, then builds the JAR.
$ErrorActionPreference = 'Stop'

# Locate sample-app relative to this script, whatever the current directory is.
$RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$AppDir   = Join-Path $RepoRoot 'sample-app'
$Gradlew  = Join-Path $AppDir 'gradlew.bat'
$Jar      = Join-Path $AppDir 'build\libs\terminal-quest-app.jar'

if (-not (Test-Path -LiteralPath $Gradlew)) {
    throw "gradlew.bat not found: $Gradlew"
}

# Check that Java is available. The project toolchain asks for a recent JDK (26 here).
if (-not (Get-Command java -ErrorAction SilentlyContinue)) {
    throw 'Java not found on PATH. Install a JDK first.'
}
$versionText = (cmd /c 'java -version 2>&1') -join ' '
if ($versionText -notmatch 'version "(\d+)') {
    throw "Could not read the Java version from: $versionText"
}
$javaMajor = [int]$Matches[1]
if ($javaMajor -lt 21) {
    throw "Java 21 or newer is required, but found Java $javaMajor."
}
Write-Host "Java $javaMajor found."

# Run the tests and build the JAR; check the native exit code.
Push-Location $AppDir
try {
    & $Gradlew test jar | Out-Host
    $exitCode = $LASTEXITCODE
}
finally {
    Pop-Location
}
if ($exitCode -ne 0) {
    throw "Gradle failed with exit code $exitCode."
}

if (-not (Test-Path -LiteralPath $Jar)) {
    throw "Build finished but the JAR is missing: $Jar"
}
Write-Host "Build OK: $Jar"
