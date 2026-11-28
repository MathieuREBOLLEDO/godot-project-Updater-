# Project Updater: brings a Godot project folder up to date with its git
# remote (init if needed, all branches, add-on submodules).
# Launched by UpdateProject.bat at the project root.
param(
    [string]$Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path,
    [switch]$NoWindow,
    # Set by the relaunch after a self-update: skips the check, shown in the log.
    [string]$UpdatedTo = '',
    # Read by the Godot plugin (addons/tools_check): one line per add-on,
    # "tool|path|state|actual|expected", after a quiet fetch. Changes nothing.
    [switch]$Check,
    # UpdateProject.bat addons: only the add-ons go on the commits the project
    # expects on GitHub, the project itself is not touched.
    [switch]$AddonsOnly
)

$ErrorActionPreference = 'Stop'
$script:Root = (Resolve-Path $Root).Path.TrimEnd('\')
$script:Here = $PSScriptRoot

. (Join-Path $Here 'strings.ps1')
. (Join-Path $Here 'config.ps1')
. (Join-Path $Here 'git_run.ps1')
. (Join-Path $Here 'git_steps.ps1')
. (Join-Path $Here 'self_update.ps1')
. (Join-Path $Here 'godot_plugin.ps1')

$script:Config = Read-UpdaterConfig
$script:Lang = $script:Config.language
$script:Git = Find-Git
$script:UpdatedTo = $UpdatedTo

if ($Check) {
    if (-not $script:Git -or -not (Test-Repo)) { exit 0 }
    $script:Log = { param($kind, $text) }
    Invoke-Git @('fetch', 'origin', '--quiet') -Quiet | Out-Null
    foreach ($tool in Get-ToolsStatus) { Write-Output "tool|$($tool.Path)|$($tool.State)|$($tool.Actual)|$($tool.Expected)" }
    exit 0
}

# A newer tool replaces these scripts, then runs in a fresh process.
if ($script:Git -and -not $UpdatedTo -and $script:Config.auto_update -ne 'false') {
    $new = Update-Tool
    if ($new) {
        $relaunch = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath,
            '-Root', $script:Root, '-UpdatedTo', $new)
        if ($AddonsOnly) { $relaunch += '-AddonsOnly' }
        if ($NoWindow -or $AddonsOnly) {
            & powershell @relaunch -NoWindow
            exit $LASTEXITCODE
        }
        # PowerShell's own -WindowStyle hides only its console; Start-Process's
        # would hide the form too.
        Start-Process powershell -ArgumentList (@('-WindowStyle', 'Hidden') + $relaunch | ForEach-Object { Format-Arg $_ })
        exit 0
    }
}

if ($NoWindow -or $AddonsOnly) {
    $script:Log = {
        param($kind, $text)
        $colors = @{ step = 'Cyan'; good = 'Green'; bad = 'Red'; info = 'Gray'; raw = 'DarkGray' }
        Write-Host $text -ForegroundColor $colors[$kind]
    }
    if (-not $script:Git) { & $script:Log 'bad' (T 'err_no_git'); exit 1 }
    if ($UpdatedTo) { & $script:Log 'good' (T 'msg_tool_updated' $UpdatedTo) }
    if ($AddonsOnly) {
        if (-not (Test-Repo)) { & $script:Log 'bad' (T 'err_no_remote'); exit 1 }
        if (Update-Addons) { exit 0 } else { exit 1 }
    }
    $ok = Update-Project (Get-RemoteUrl)
    if ($ok) { exit 0 } else { exit 1 }
}

. (Join-Path $Here 'theme.ps1')
. (Join-Path $Here 'window.ps1')
Show-UpdaterWindow
