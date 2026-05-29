param(
    [switch]$InstallDeps,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$AppArgs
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

if ($InstallDeps) {
    Write-Host "[EzYOLO] Installing Python dependencies..."
    & $PythonExe -m pip install -r "requirements.txt"
}

Write-Host "[EzYOLO] Launching desktop app..."
& $PythonExe "main.py" @AppArgs
