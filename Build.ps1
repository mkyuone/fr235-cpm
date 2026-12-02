#Requires -Version 7.0
param(
    [string]$Output = (Join-Path $PSScriptRoot 'CPM235.PRG'),
    [string]$Java,
    [string]$DeveloperKey,
    [switch]$Release,
    [switch]$Simulate
)
$ErrorActionPreference = 'Stop'
$sdk = (Get-Content -Raw -LiteralPath "$env:APPDATA/Garmin/ConnectIQ/current-sdk.cfg").Trim()
$workspace = Join-Path (Split-Path -Parent $PSScriptRoot) 'FR235.code-workspace'
if (Test-Path -LiteralPath $workspace) {
    $settings = (Get-Content -Raw -LiteralPath $workspace | ConvertFrom-Json).settings
    if (-not $Java -and $settings.'monkeyC.javaPath') {
        $Java = Join-Path $settings.'monkeyC.javaPath' 'bin/java.exe'
    }
    if (-not $DeveloperKey) { $DeveloperKey = $settings.'monkeyC.developerKeyPath' }
}
if (-not $Java) { $Java = 'java' }
if (-not $DeveloperKey) { throw 'Pass -DeveloperKey with the path to your Garmin signing key.' }
$compiler = Join-Path $sdk 'bin/monkeybrains.jar'
$arguments = @('-f', (Join-Path $PSScriptRoot 'monkey.jungle'), '-d', 'fr235', '-y', $DeveloperKey,
               '-o', $Output, '-l', '1', '-w', '--build-stats', '0')
if ($Release) { $arguments += '-r' }
& $Java -jar $compiler @arguments
if ($LASTEXITCODE) { throw 'FR235 build failed.' }
if ($Simulate) {
    $prg = (Resolve-Path -LiteralPath $Output).Path
    if (-not (Get-Process -Name simulator -ErrorAction SilentlyContinue)) {
        $exe = Get-Item -LiteralPath (Join-Path $sdk 'bin/simulator.exe')
        Start-Process -FilePath $exe.FullName -WorkingDirectory $exe.DirectoryName
        Start-Sleep -Seconds 2
    }
    & $Java -classpath $compiler com.garmin.monkeybrains.monkeydodeux.MonkeyDoDeux -f $prg -d fr235 -s (Join-Path $sdk 'bin/shell.exe')
    if ($LASTEXITCODE) { throw 'The FR235 simulator process returned an error.' }
}
