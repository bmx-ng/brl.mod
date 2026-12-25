# Run on Windows with the path to bmk.exe. Build in an ASCII path, then test a Unicode executable path.
param([Parameter(Mandatory=$true)][string]$Bmk, [string]$Arch = 'x64')
$ErrorActionPreference = 'Stop'
$Bmk = (Resolve-Path $Bmk).Path
$root = Join-Path ([IO.Path]::GetTempPath()) ('appargs-' + [guid]::NewGuid())
$folder = Join-Path $root 'тест 目录'
$exe = Join-Path $folder 'новый 1.exe'
$result = Join-Path $folder 'appargs.bin'

function Check-Arguments([string]$line, [string[]]$expected) {
    if (Test-Path -LiteralPath $result) { Remove-Item -LiteralPath $result }
    $start = New-Object Diagnostics.ProcessStartInfo
    $start.UseShellExecute = $false
    $start.FileName = $exe
    $start.Arguments = $line
    $start.WorkingDirectory = $root
    $process = [Diagnostics.Process]::Start($start)
    try {
        if (-not $process.WaitForExit(15000)) {
            $process.Kill()
            $process.WaitForExit()
            throw 'Probe timed out'
        }
        if ($process.ExitCode -ne 0) { throw "Probe failed with exit code $($process.ExitCode)" }
    } finally { $process.Dispose() }
    $reader = New-Object IO.BinaryReader([IO.File]::OpenRead($result))
    try {
        $all = @($exe) + $expected
        $count = $reader.ReadInt32()
        if ($count -ne $all.Count) { throw "Expected $($all.Count) arguments, got $count" }
        for ($i = 0; $i -lt $count; ++$i) {
            $size = $reader.ReadInt32()
            if ($size -ne $all[$i].Length) { throw "Wrong length for AppArgs[$i] ($size)" }
            for ($j = 0; $j -lt $size; ++$j) {
                $unit = $reader.ReadUInt16()
                $want = [int]$all[$i][$j]
                if ($unit -ne $want) { throw "AppArgs[$i] offset $j expected $want, got $unit" }
            }
        }
    } finally { $reader.Dispose() }
}

try {
    New-Item -ItemType Directory -Path $folder | Out-Null
    $source = Join-Path $root 'windows_appargs.bmx'
    Copy-Item (Join-Path $PSScriptRoot 'windows_appargs.bmx') $source
    foreach ($mode in '-r', '-d') {
        foreach ($kind in 'console', 'gui') {
            $binary = Join-Path $root "args-$kind$mode.exe"
            & $Bmk makeapp $mode -g $Arch -t $kind -o $binary $source
            if ($LASTEXITCODE) { throw "Build failed for $mode $kind" }
            Copy-Item $binary $exe -Force
            Check-Arguments '' @()
            Check-Arguments 'plain "two words" "" "  spaced  " "a\"b" "C:\two words\\"' @(
                'plain', 'two words', '', '  spaced  ', 'a"b', 'C:\two words\')
            Check-Arguments '"Русский файл.txt" 東京 café "🍎 🚀" "C:\папка 1\\" ""' @(
                'Русский файл.txt', '東京', 'café', '🍎 🚀', 'C:\папка 1\', '')
            Write-Host "Windows AppArgs passed ($Arch $mode $kind)"
        }
    }
} finally {
    # Windows can keep the executable locked briefly after process exit.
    for ($attempt = 1; (Test-Path -LiteralPath $root); ++$attempt) {
        try {
            Remove-Item -LiteralPath $root -Recurse -Force
        } catch {
            if ($attempt -ge 10) { throw }
            Start-Sleep -Milliseconds 100
        }
    }
}
