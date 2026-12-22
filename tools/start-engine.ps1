# ================================================================
# Pendrive_X - start an inference engine (Windows)
# ================================================================
# Starts Ollama or llama-server with portable paths and prints the
# process id on stdout. Used by start-windows.bat.
#
# Usage:
#   powershell -NoProfile -File tools\start-engine.ps1 -Engine llamacpp `
#       -UsbRoot E:\ -ModelPath E:\models\x.gguf -Port 8081 -Ngl 999
# ================================================================
param(
    [Parameter(Mandatory = $true)][ValidateSet("ollama", "llamacpp")][string]$Engine,
    [string]$UsbRoot = "",
    [string]$ModelPath = "",
    [string]$ModelAlias = "",
    [string]$MmprojPath = "",
    [int]$Port = 11434,
    [string]$BindHost = "127.0.0.1",
    [int]$Ngl = 0,
    [int]$Ctx = 4096,
    [int]$Threads = 4,
    [string]$ExtraArgs = "",
    [string]$KeepAlive = "",
    [int]$NumParallel = 1,
    [string]$LogFile = ""
)

$ErrorActionPreference = "Stop"

# Values supplied via environment variables (safe path for launcher-provided
# strings that may contain spaces/quotes/shell metacharacters).
if (-not $UsbRoot -and $env:PX_START_USBROOT) { $UsbRoot = $env:PX_START_USBROOT }
if (-not $ModelPath -and $env:PX_MODEL_PATH) { $ModelPath = $env:PX_MODEL_PATH }
if (-not $ModelAlias -and $env:PX_MODEL_ALIAS) { $ModelAlias = $env:PX_MODEL_ALIAS }
if (-not $MmprojPath -and $env:PX_MMPROJ_PATH) { $MmprojPath = $env:PX_MMPROJ_PATH }
if (-not $ExtraArgs -and $env:PX_EXTRA_ARGS) { $ExtraArgs = $env:PX_EXTRA_ARGS }
if (-not $KeepAlive -and $env:PX_KEEP_ALIVE) { $KeepAlive = $env:PX_KEEP_ALIVE }
if (-not $LogFile -and $env:PX_LOG_FILE) { $LogFile = $env:PX_LOG_FILE }
if (-not $ModelAlias) { $ModelAlias = "local" }
if (-not $KeepAlive) { $KeepAlive = "30m" }

if (-not $UsbRoot) { $UsbRoot = Split-Path -Parent $PSScriptRoot }
$UsbRoot = (Resolve-Path -LiteralPath $UsbRoot).Path.TrimEnd('\')

# Split a command-line fragment into arguments, honouring "quotes".
function Split-Arguments {
    param([string]$Text)
    $result = New-Object System.Collections.Generic.List[string]
    if ([string]::IsNullOrWhiteSpace($Text)) { return $result }
    $current = New-Object System.Text.StringBuilder
    $inQuotes = $false
    foreach ($ch in $Text.ToCharArray()) {
        if ($ch -eq '"') {
            $inQuotes = -not $inQuotes
        } elseif ([char]::IsWhiteSpace($ch) -and -not $inQuotes) {
            if ($current.Length -gt 0) {
                $result.Add($current.ToString())
                [void]$current.Clear()
            }
        } else {
            [void]$current.Append($ch)
        }
    }
    if ($current.Length -gt 0) { $result.Add($current.ToString()) }
    return $result
}

# Start-Process joins -ArgumentList with spaces without quoting, so wrap
# values that contain whitespace/quotes and escape embedded quotes/trailing
# backslashes per the Windows command-line quoting rules.
function Format-Argument {
    param([string]$Value)
    if ($null -eq $Value) { return '""' }
    if ($Value -eq "") { return '""' }
    if ($Value -notmatch '[\s"]') { return $Value }
    $escaped = [regex]::Replace($Value, '(\\*)"', '$1$1\"')
    $escaped = [regex]::Replace($escaped, '(\\+)$', '$1$1')
    return '"' + $escaped + '"'
}

# Keep the model alias to a safe basename (prevents path traversal in Modelfile lookup).
$ModelAlias = ($ModelAlias -replace '[^A-Za-z0-9._-]', '')
while ($ModelAlias -match '\.\.') { $ModelAlias = $ModelAlias -replace '\.\.', '.' }
$ModelAlias = $ModelAlias.TrimStart('.')
if (-not $ModelAlias) { $ModelAlias = "local" }

# Only allow loopback/LAN-any bind addresses and valid TCP ports.
if ($BindHost -notmatch '^(127\.0\.0\.1|0\.0\.0\.0)$') { $BindHost = "127.0.0.1" }
if ($Port -lt 1 -or $Port -gt 65535) { $Port = if ($Engine -eq "llamacpp") { 8081 } else { 11434 } }
if ($Ngl -lt 0) { $Ngl = 0 }
if ($Ctx -lt 256) { $Ctx = 4096 }
if ($Threads -lt 1) { $Threads = 4 }
if ($NumParallel -lt 1) { $NumParallel = 1 }

$arguments = @()
if ($Engine -eq "ollama") {
    $exe = Join-Path $UsbRoot "ollama\ollama.exe"
    if (-not (Test-Path -LiteralPath $exe)) {
        Write-Error "Ollama not found: $exe"
        exit 2
    }
    # Point Ollama at the USB model store and bind to the requested host.
    $env:OLLAMA_MODELS = Join-Path $UsbRoot "ollama\data"
    $env:OLLAMA_HOST = "${BindHost}:${Port}"
    $env:OLLAMA_KEEP_ALIVE = $KeepAlive
    $env:OLLAMA_NUM_PARALLEL = "$NumParallel"
    New-Item -ItemType Directory -Force -Path $env:OLLAMA_MODELS | Out-Null
    $arguments = @("serve")
} else {
    $exe = Join-Path $UsbRoot "llamacpp\llama-server.exe"
    if (-not (Test-Path -LiteralPath $exe)) {
        Write-Error "llama-server not found: $exe"
        exit 2
    }
    if (-not $ModelPath -or -not (Test-Path -LiteralPath $ModelPath)) {
        Write-Error "GGUF model not found: $ModelPath"
        exit 2
    }
    $arguments = @(
        "-m", $ModelPath,
        "--host", $BindHost,
        "--port", "$Port",
        "-ngl", "$Ngl",
        "-c", "$Ctx",
        "-t", "$Threads",
        "--alias", $ModelAlias
    )
    if (-not $MmprojPath -and $ModelPath) {
        $modelDir = Split-Path -Parent $ModelPath
        $mf = Join-Path $modelDir "Modelfile-$ModelAlias"
        if (Test-Path -LiteralPath $mf) {
            $froms = @(Get-Content -LiteralPath $mf | Where-Object { $_ -match '^\s*FROM\s+(.+)$' } | ForEach-Object { $Matches[1].Trim() -replace '^\./','' -replace '^.\\','' })
            if ($froms.Count -gt 1) {
                $mmName = Split-Path -Leaf $froms[1]
                if ($mmName -and $mmName -notmatch '\.\.') {
                    $cand = Join-Path $modelDir $mmName
                    if (Test-Path -LiteralPath $cand) { $MmprojPath = $cand }
                }
            }
        }
    }
    if ($MmprojPath -and (Test-Path -LiteralPath $MmprojPath)) {
        $arguments += @("--mmproj", $MmprojPath)
    }
    if (-not [string]::IsNullOrWhiteSpace($ExtraArgs)) {
        foreach ($extra in (Split-Arguments $ExtraArgs)) { $arguments += $extra }
    }
}

# Quote every argument individually before handing the array to Start-Process.
$quotedArgs = @($arguments | ForEach-Object { Format-Argument $_ })
$startArgs = @{
    FilePath = $exe
    ArgumentList = $quotedArgs
    WorkingDirectory = $UsbRoot
    WindowStyle = "Hidden"
    PassThru = $true
}

if ($LogFile) {
    $logDir = Split-Path -Parent $LogFile
    if ($logDir) { New-Item -ItemType Directory -Force -Path $logDir | Out-Null }
    $startArgs.RedirectStandardOutput = "$LogFile.out.log"
    $startArgs.RedirectStandardError = "$LogFile.err.log"
}

try {
    $proc = Start-Process @startArgs
    Write-Output $proc.Id
    exit 0
} catch {
    Write-Error "Could not start ${Engine}: $_"
    exit 3
}
