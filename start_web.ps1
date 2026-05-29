param(
    [Alias("Host")]
    [string]$BindHost = "127.0.0.1",
    [int]$Port = 8000,
    [switch]$InstallDeps,
    [switch]$BuildFrontend,
    [switch]$DevFrontend,
    [switch]$SkipFrontendBuild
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

function Test-PortInUse {
    param(
        [string]$HostName,
        [int]$PortNumber
    )
    try {
        $connections = Get-NetTCPConnection -LocalPort $PortNumber -ErrorAction Stop |
            Where-Object {
                $_.State -eq "Listen" -and
                ($_.LocalAddress -eq $HostName -or $_.LocalAddress -eq "0.0.0.0" -or $_.LocalAddress -eq "::")
            }
        return [bool]$connections
    } catch {
        return $false
    }
}

function Find-FreePort {
    param(
        [string]$HostName,
        [int]$StartPort
    )
    for ($candidate = $StartPort; $candidate -lt ($StartPort + 100); $candidate++) {
        if (-not (Test-PortInUse -HostName $HostName -PortNumber $candidate)) {
            return $candidate
        }
    }
    throw "No free port found from $StartPort to $($StartPort + 99)."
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

if (-not (Test-Path $FrontendDir)) {
    throw "Frontend directory not found: $FrontendDir"
}

$ShouldBuildFrontend = -not $SkipFrontendBuild

if ($InstallDeps -or $ShouldBuildFrontend -or $BuildFrontend -or $DevFrontend) {
    if (-not $NpmCmd) {
        throw "npm.cmd not found. Please install Node.js first."
    }

    Push-Location $FrontendDir
    try {
        if ($InstallDeps -or -not (Test-Path (Join-Path $FrontendDir "node_modules"))) {
            Write-Host "[EzYOLO] Installing frontend dependencies..."
            & $NpmCmd ci
        }

        if ($ShouldBuildFrontend -or $BuildFrontend) {
            Write-Host "[EzYOLO] Building frontend..."
            & $NpmCmd run build
        }

        if ($DevFrontend) {
            Write-Host "[EzYOLO] Starting frontend dev server in a new window..."
            Start-Process powershell -ArgumentList @(
                "-NoProfile",
                "-ExecutionPolicy", "Bypass",
                "-Command",
                "Set-Location '$($FrontendDir.Replace("'", "''"))'; npm.cmd run dev"
            )
        }
    } finally {
        Pop-Location
    }
}

Write-Host "[EzYOLO] Starting backend at http://$BindHost`:$Port ..."
if (Test-PortInUse -HostName $BindHost -PortNumber $Port) {
    $RequestedPort = $Port
    $Port = Find-FreePort -HostName $BindHost -StartPort ($Port + 1)
    Write-Host "[EzYOLO] Port $RequestedPort is already in use; using http://$BindHost`:$Port instead."
}
Write-Host "[EzYOLO] Open in browser: http://$BindHost`:$Port"
& $PythonExe "backend\app\main.py" --host $BindHost --port $Port
