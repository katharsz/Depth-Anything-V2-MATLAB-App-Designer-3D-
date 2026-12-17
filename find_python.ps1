param([string]$Version = '3.8')
$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.SecurityProtocolType]::Tls11
$appDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$versionMap = @{
    '3.8'  = '3.8.10'
    '3.9'  = '3.9.13'
    '3.10' = '3.10.11'
    '3.11' = '3.11.9'
    '3.12' = '3.12.7'
}
if (-not $versionMap.ContainsKey($Version)) {
    Write-Host "[ERROR] Unsupported Python version: $Version (use 3.8, 3.9, 3.10, 3.11 or 3.12)."
    exit 1
}
$requiredPython = $versionMap[$Version]
$digits = $Version -replace '\.', ''
$underscored = $Version -replace '\.', '_'
$runtimeName = if ($Version -eq '3.8') { 'runtime' } else { "runtime$digits" }
$depsName = if ($Version -eq '3.8') { 'deps' } else { "deps$digits" }
$pathFileName = if ($Version -eq '3.8') { 'python_path.txt' } else { "python_path_$digits.txt" }

function Test-Python3([string]$exe) {
    if (-not $exe -or -not (Test-Path -LiteralPath $exe)) { return $false }
    $out = & $exe -c "import sys, struct; print('.'.join(map(str, sys.version_info[:3])), struct.calcsize('P') * 8)" 2>$null
    if ($LASTEXITCODE -ne 0) { return $false }
    $line = ($out | Select-Object -First 1)
    if (-not $line) { return $false }
    $parts = ($line.ToString().Trim()) -split '\s+'
    if ($parts.Count -lt 2) { return $false }
    $verText = $parts[0]
    $bits = [int]$parts[1]
    $vparts = $verText -split '\.'
    if ($vparts.Count -lt 2) { return $false }
    $majorMinor = $vparts[0] + '.' + $vparts[1]
    return ($majorMinor -eq $Version -and $bits -eq 64)
}

$candidates = New-Object System.Collections.ArrayList
function Add-Candidate([string]$path, [string]$source) {
    if ($path) { [void]$candidates.Add([pscustomobject]@{ Path = $path; Source = $source }) }
}
function Add-PythonValue([string]$value, [string]$source) {
    if (-not $value) { return }
    if (Test-Path -LiteralPath $value -PathType Container) {
        Add-Candidate (Join-Path $value 'python.exe') $source
    } else {
        Add-Candidate $value $source
    }
}

$envNames = @('DEPTH_PYTHON', "DEPTH_PYTHON_$digits", "DEPTH_PYTHON_$underscored")
foreach ($name in $envNames) {
    Add-PythonValue ([Environment]::GetEnvironmentVariable($name)) $name
}

$pathFiles = @()
if ($Version -eq '3.8') { $pathFiles += 'python_path.txt' }
$pathFiles += $pathFileName
foreach ($pf in $pathFiles | Select-Object -Unique) {
    $pathFile = Join-Path $appDir $pf
    if (Test-Path -LiteralPath $pathFile) {
        $saved = (Get-Content -LiteralPath $pathFile -TotalCount 1).Trim()
        Add-PythonValue $saved $pf
    }
}

Add-Candidate (Join-Path $appDir (Join-Path $runtimeName 'python.exe')) 'app runtime'
if ($Version -eq '3.8') {
    Add-Candidate (Join-Path $appDir 'runtime38\python.exe') 'app runtime'
    Add-Candidate (Join-Path $appDir 'runtime_38\python.exe') 'app runtime'
} else {
    Add-Candidate (Join-Path $appDir "runtime_$digits\python.exe") 'app runtime'
    Add-Candidate (Join-Path $appDir "runtime\$Version\python.exe") 'app runtime'
    Add-Candidate (Join-Path $appDir "python\Python$digits\python.exe") 'app runtime'
}
Add-Candidate (Join-Path $appDir 'python\python.exe') 'app python'

$pyLauncher = Get-Command py -ErrorAction SilentlyContinue
if ($pyLauncher) {
    $exe = (& py -$Version -c "import sys; print(sys.executable)" 2>$null | Select-Object -First 1)
    if ($exe) { Add-Candidate ([string]$exe).Trim() ("py -" + $Version) }
}
Get-Command python -All | Where-Object { $_.Source -notmatch 'WindowsApps' } | ForEach-Object {
    Add-Candidate $_.Source 'PATH'
}
@(
    (Join-Path $env:LOCALAPPDATA 'Programs\Python'),
    (Join-Path $env:ProgramFiles 'Python*'),
    (Join-Path ${env:ProgramFiles(x86)} 'Python*'),
    'C:\Python*'
) | ForEach-Object {
    Get-ChildItem -Path $_ -Filter "Python$digits*" -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        Add-Candidate (Join-Path $_.FullName 'python.exe') 'common install'
    }
}

foreach ($c in $candidates) {
    if (Test-Python3 $c.Path) {
        Write-Output ($c.Path + '|' + $c.Source)
        exit 0
    }
}

# No matching interpreter: download the official embeddable distribution.
Write-Host ("No Python {0} ({1} x64) found. Downloading portable Python {1} ..." -f $Version, $requiredPython)
$runtime = Join-Path $appDir $runtimeName
$zip = Join-Path $env:TEMP ("depthapp_python_embed_" + $digits + ".zip")
$url = "https://www.python.org/ftp/python/$requiredPython/python-$requiredPython-embed-amd64.zip"
try {
    Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $zip
    if (Test-Path -LiteralPath $runtime) { Remove-Item -LiteralPath $runtime -Recurse -Force }
    Expand-Archive -LiteralPath $zip -DestinationPath $runtime -Force
} catch {
    Write-Host ('[ERROR] portable Python download failed: ' + $_.Exception.Message)
    exit 1
}
$pth = Get-ChildItem -Path (Join-Path $runtime 'python*._pth') -ErrorAction SilentlyContinue | Select-Object -First 1
if ($pth) {
    (Get-Content -LiteralPath $pth.FullName) -replace '^#import site', 'import site' |
        Set-Content -LiteralPath $pth.FullName
    $depsLine = '..\' + $depsName
    $lines = Get-Content -LiteralPath $pth.FullName
    if (-not ($lines -contains $depsLine)) {
        Add-Content -LiteralPath $pth.FullName -Value $depsLine
    }
}
$exe = Join-Path $runtime 'python.exe'
if (Test-Python3 $exe) {
    Write-Output ($exe + '|downloaded_portable')
    exit 0
}
Write-Host '[ERROR] downloaded Python is not runnable.'
exit 1
