#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$ApplicationArgs = @()
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$projectGpr = 'my_hello_world.gpr'
$executableName = 'my_hello_world'
$isWindowsHost = [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT
$pathSeparator = [System.IO.Path]::PathSeparator
$alireBinDir = Join-Path (Join-Path $HOME '.alire') 'bin'

function Add-ToPathIfExists {
    param([string]$Directory)

    if (Test-Path -LiteralPath $Directory -PathType Container) {
        $entries = @($env:PATH -split [regex]::Escape([string]$pathSeparator))
        if ($entries -notcontains $Directory) {
            $env:PATH = "$Directory$pathSeparator$env:PATH"
        }
    }
}

function Invoke-Native {
    param(
        [string]$Command,
        [string[]]$Arguments = @()
    )

    & $Command @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Command failed with exit code $LASTEXITCODE."
    }
}

Add-ToPathIfExists $alireBinDir

$alrCommand = Get-Command alr -CommandType Application -ErrorAction SilentlyContinue
if (-not $alrCommand) {
    throw 'Required command not found: alr. Install Alire from https://github.com/alire-project/alire/releases'
}
$alr = $alrCommand.Source

Push-Location -LiteralPath $projectRoot
try {
    Write-Host "`n[1/6] Installing dependencies"
    Invoke-Native $alr @('-n', 'update')
    Invoke-Native $alr @('-n', 'build', '--development', '--stop-after=pre-build')

    $gnatformatCommand = Get-Command gnatformat -CommandType Application -ErrorAction SilentlyContinue
    if (-not $gnatformatCommand) {
        Write-Host 'Installing gnatformat_bin via Alire...'
        Invoke-Native $alr @('-n', 'install', 'gnatformat_bin')
        Add-ToPathIfExists $alireBinDir
        $gnatformatCommand = Get-Command gnatformat -CommandType Application -ErrorAction SilentlyContinue
    }
    if (-not $gnatformatCommand) {
        throw "GNATformat is required. Install it with: alr install gnatformat_bin, then add '$alireBinDir' to PATH."
    }

    $sourceFiles = @(
        Get-ChildItem -LiteralPath 'src' -Recurse -File |
            Where-Object { $_.Extension -in @('.adb', '.ads') } |
            Sort-Object FullName
    )

    Write-Host "`n[2/6] Formatting Ada sources"
    if ($sourceFiles.Count -gt 0) {
        $formatArgs = @('-n', 'exec', '--', 'gnatformat', '-P', $projectGpr, '--charset=utf-8') +
            @($sourceFiles | ForEach-Object { $_.FullName })
        Invoke-Native $alr $formatArgs
    }

    Write-Host "`n[3/6] Linting Ada sources"
    $lintUnits = @()
    foreach ($file in $sourceFiles) {
        if ($file.Extension -eq '.adb') {
            $lintUnits += $file.Name
        } elseif ($file.Extension -eq '.ads') {
            $bodyPath = [System.IO.Path]::ChangeExtension($file.FullName, '.adb')
            if (-not (Test-Path -LiteralPath $bodyPath -PathType Leaf)) {
                $lintUnits += $file.Name
            }
        }
    }
    if ($lintUnits.Count -gt 0) {
        $lintArgs = @('-n', 'exec', '--', 'gprbuild', '-P', $projectGpr,
            '--subdirs=lint', '-c', '-f', '-u') +
            $lintUnits +
            @('-cargs:Ada', '-gnatc', '-gnatwa', '-gnatwe')
        Invoke-Native $alr $lintArgs
    }

    Write-Host "`n[4/6] Building $executableName"
    Invoke-Native $alr @('-n', 'build', '--development')

    Write-Host "`n[5/6] Testing $executableName"
    Invoke-Native $alr @('-n', 'test')

    Write-Host "`n[6/6] Running $executableName"
    $exeFileName = if ($isWindowsHost) { "$executableName.exe" } else { $executableName }
    $exePath = Join-Path (Join-Path $projectRoot 'bin') $exeFileName
    $runArgs = @('-n', 'exec', '--', $exePath) + @($ApplicationArgs)
    Invoke-Native $alr $runArgs
}
finally {
    Pop-Location
}
