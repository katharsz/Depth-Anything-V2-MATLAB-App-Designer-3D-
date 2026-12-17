param([string]$MatlabExe = '')
$ErrorActionPreference = 'SilentlyContinue'

# Pick the Python major.minor that matches the MATLAB release:
#   R2020b - R2022b  : Python 3.8 (bundled legacy runtime)
#   R2023a - R2024a  : Python 3.10 (bundled runtime)
#   R2024b and newer : Python 3.12 (bundled runtime; previous default)
# Prints: targetVersion|matlabRelease|matlabExe

function Find-MatlabExe {
    if ($MatlabExe -and (Test-Path -LiteralPath $MatlabExe)) { return $MatlabExe }
    if ($env:MATLAB_EXE -and (Test-Path -LiteralPath $env:MATLAB_EXE)) { return $env:MATLAB_EXE }
    $cmd = Get-Command matlab -ErrorAction SilentlyContinue
    if ($cmd) {
        $exe = $cmd.Source
        if ($exe) { return $exe }
    }
    $roots = @(
        'C:\Program Files\MATLAB',
        'D:\Program Files\MATLAB',
        (Join-Path $env:ProgramFiles 'MATLAB'),
        (Join-Path ${env:ProgramFiles(x86)} 'MATLAB'),
        (Join-Path $env:LOCALAPPDATA 'Programs\MATLAB'),
        'C:\MATLAB',
        'D:\MATLAB',
        'E:\MATLAB',
        'E:\Program Files\MATLAB'
    )
    foreach ($root in $roots | Select-Object -Unique) {
        $dirs = Get-ChildItem -Path $root -Directory -Filter 'R20*' -ErrorAction SilentlyContinue |
            Sort-Object Name -Descending
        foreach ($d in $dirs) {
            $candidate = Join-Path $d.FullName 'bin\matlab.exe'
            if (Test-Path -LiteralPath $candidate) { return $candidate }
        }
    }
    return ''
}

$matlab = Find-MatlabExe
$release = ''
if ($matlab) {
    # Usually the installation folder contains the release, e.g. ...\R2020b\bin.
    if ($matlab -match 'R(20\d{2}[ab])') {
        $release = $Matches[1]
    } else {
        try {
            $answer = & $matlab -batch "fprintf('%s', version('-release'))" 2>$null
            if ($LASTEXITCODE -eq 0 -and $answer) {
                $release = ($answer | Select-Object -First 1).ToString().Trim()
            }
        } catch {
        }
    }
}
if ($release -match '^R') { $release = $release.Substring(1) }

$year = 0
if ($release -match '^(20\d{2})') { $year = [int]$Matches[1] }
$use312 = ($release -eq '2024b') -or ($year -ge 2025)
if ($use312) {
    $target = '3.12'
} elseif ($year -ge 2023) {
    $target = '3.10'
} else {
    $target = '3.8'
}

Write-Output ($target + '|' + $release + '|' + $matlab)
