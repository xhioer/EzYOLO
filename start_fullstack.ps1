param(
    [Alias("Host")]
    [string]$BindHost = "127.0.0.1",
    [int]$Port = 8000,
    [switch]$InstallDeps,
    [switch]$SkipFrontendBuild,
    [switch]$NoBrowser
)

$ErrorActionPreference = "Stop"

function Get-CommandPath {
    param([string]$Name)
    try {
        return (Get-Command $Name -ErrorAction Stop).Source
    } catch {
        return $null
    }
}

function Test-PythonExe {
    param([string]$PythonExe)
    if (-not (Test-Path $PythonExe)) {
        return $false
    }
    try {
        & $PythonExe --version *> $null
        return $LASTEXITCODE -eq 0
    } catch {
        return $false
    }
}

$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $ProjectRoot

$CondaPython = Join-Path $ProjectRoot ".conda\python.exe"
$VenvPython = Join-Path $ProjectRoot ".venv\Scripts\python.exe"
$SystemPython = "D:\python3.11\python.exe"
$NpmCmd = Get-CommandPath "npm.cmd"
$FrontendDir = Join-Path $ProjectRoot "toolbox"
$Url = "http://$BindHost`:$Port"

$PythonExe = $null
if (Test-PythonExe $CondaPython) {
    $PythonExe = $CondaPython
} elseif (Test-PythonExe $VenvPython) {
    $PythonExe = $VenvPython
}

if (-not $PythonExe) {
    Write-Host "[EzYOLO] .venv not found, creating virtual environment..."
    if (-not (Test-Path $SystemPython)) {
        $SystemPython = Get-CommandPath "python"
    }
    if (-not $SystemPython) {
        throw "Python not found. Please install Python 3.11+ first."
    }
    & $SystemPython -m venv ".venv"
    $PythonExe = $VenvPython
}

if (-not (Test-PythonExe $PythonExe)) {
    throw "Failed to find a usable Python environment."
}

if (-not $NpmCmd) {
    throw "npm.cmd not found. Please install Node.js first."
}

if (-not (Test-Path $FrontendDir)) {
    throw "Frontend directory not found: $FrontendDir"
}

if ($InstallDeps) {
    Write-Host "[EzYOLO] Installing Python dependencies..."
    & $PythonExe -m pip install -r "requirements.txt"
}

if ($InstallDeps -or -not (Test-Path (Join-Path $FrontendDir "node_modules"))) {
    Push-Location $FrontendDir
    try {
        Write-Host "[EzYOLO] Installing frontend dependencies..."
        & $NpmCmd ci
    } finally {
        Pop-Location
    }
}

if (-not $SkipFrontendBuild) {
    Push-Location $FrontendDir
    try {
        Write-Host "[EzYOLO] Building Vue frontend..."
        & $NpmCmd run build
    } finally {
        Pop-Location
    }
}

Write-Host "[EzYOLO] Starting frontend dev server in a new window..."
Start-Process powershell -ArgumentList @(
    "-NoProfile",
    "-ExecutionPolicy", "Bypass",
    "-Command",
    "Set-Location '$($FrontendDir.Replace("'", "''"))'; npm.cmd run dev"
)

if (-not $NoBrowser) {
    Write-Host "[EzYOLO] Opening browser: $Url"
    Start-Process $Url
}

Write-Host "[EzYOLO] Starting backend at $Url ..."
& $PythonExe "backend\app\main.py" --host $BindHost --port $Port
