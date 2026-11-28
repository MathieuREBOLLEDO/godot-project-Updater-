# The Godot side of Project Updater: addons/tools_check, a small editor plugin
# that says when the project's add-ons are not on the commits it expects, with
# a button that runs UpdateProject.bat addons. Copied into the project (part of
# the project, not a submodule: it works even when an add-on is broken) and
# enabled in project.godot, by install.ps1 and by the self-update.

$script:ToolsCheckEntry = 'res://addons/tools_check/plugin.cfg'

function Enable-ToolsCheck([string]$ProjectFile) { Add-EnabledPlugin $ProjectFile $script:ToolsCheckEntry }

# The entries of [editor_plugins] enabled=PackedStringArray(...) in the text
# of a project.godot.
function Get-EnabledPlugins([string]$text) {
    $section = [regex]::Match($text, '(?m)^\[editor_plugins\]\s*$')
    if (-not $section.Success) { return @() }
    $line = [regex]::Match($text.Substring($section.Index), '(?m)^enabled=PackedStringArray\((.*)\)[ \t]*\r?$')
    if (-not $line.Success) { return @() }
    return @([regex]::Matches($line.Groups[1].Value, '"([^"]*)"') | ForEach-Object { $_.Groups[1].Value })
}

# When Godot opens a project whose add-on is missing (a clone without its
# submodules), it removes that add-on's plugin from project.godot. Once the
# add-ons in $Paths are installed, their plugins the project enables in git
# (HEAD) and that are now on disk go back in. Returns the entries put back.
function Restore-AddonPlugins([string[]]$Paths) {
    $file = Join-Path $script:Root 'project.godot'
    if (-not $Paths -or -not (Test-Path $file)) { return @() }
    $committed = (Invoke-Git @('show', 'HEAD:project.godot') -Quiet)
    if ($committed.Code -ne 0) { return @() }
    $now = Get-EnabledPlugins ([IO.File]::ReadAllText($file))
    $restored = @()
    foreach ($entry in Get-EnabledPlugins $committed.Out) {
        if ($now -contains $entry) { continue }
        $local = Join-Path $script:Root ($entry -replace '^res://', '' -replace '/', '\')
        $inPaths = $Paths | Where-Object { $entry.StartsWith("res://$($_ -replace '\\', '/')/") }
        if (-not $inPaths -or -not (Test-Path $local)) { continue }
        if (Add-EnabledPlugin $file $entry) { $restored += $entry }
    }
    if ($restored) {
        # In the order of git, so project.godot does not show as changed for nothing.
        $committedList = Get-EnabledPlugins $committed.Out
        $text = [IO.File]::ReadAllText($file)
        $now = Get-EnabledPlugins $text
        $ordered = @($committedList | Where-Object { $now -contains $_ }) + @($now | Where-Object { $committedList -notcontains $_ })
        $list = ($ordered | ForEach-Object { '"' + $_ + '"' }) -join ', '
        $section = [regex]::Match($text, '(?m)^\[editor_plugins\]\s*$')
        $line = [regex]::Match($text.Substring($section.Index), '(?m)^enabled=PackedStringArray\((.*)\)[ \t]*\r?$')
        $at = $section.Index + $line.Groups[1].Index
        $text = $text.Substring(0, $at) + $list + $text.Substring($at + $line.Groups[1].Length)
        [IO.File]::WriteAllText($file, $text, (New-Object Text.UTF8Encoding $false))
    }
    return $restored
}

# Adds a plugin to [editor_plugins] enabled=PackedStringArray(...) of a
# project.godot. Returns $true when the file changed.
function Add-EnabledPlugin([string]$ProjectFile, [string]$Entry) {
    if (-not (Test-Path $ProjectFile)) { return $false }
    $text = [IO.File]::ReadAllText($ProjectFile)
    if ((Get-EnabledPlugins $text) -contains $Entry) { return $false }
    $nl = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
    $quoted = '"' + $Entry + '"'
    $section = [regex]::Match($text, '(?m)^\[editor_plugins\]\s*$')
    $line = if ($section.Success) { [regex]::Match($text.Substring($section.Index), '(?m)^enabled=PackedStringArray\((.*)\)[ \t]*\r?$') } else { $null }
    if ($line -and $line.Success) {
        $inner = $line.Groups[1].Value.Trim()
        $list = if ($inner) { "$inner, $quoted" } else { $quoted }
        $at = $section.Index + $line.Groups[1].Index
        $text = $text.Substring(0, $at) + $list + $text.Substring($at + $line.Groups[1].Length)
    } elseif ($section.Success) {
        $at = $section.Index + $section.Length
        $text = $text.Substring(0, $at) + "$nl${nl}enabled=PackedStringArray($quoted)" + $text.Substring($at)
    } else {
        $text = $text.TrimEnd() + "$nl$nl[editor_plugins]$nl${nl}enabled=PackedStringArray($quoted)$nl"
    }
    [IO.File]::WriteAllText($ProjectFile, $text, (New-Object Text.UTF8Encoding $false))
    return $true
}

# Copies godot/addons/tools_check of a Project Updater source (the master
# folder, or the clone of the self-update) into a Godot project, and enables
# it. A folder that is not a Godot project (no project.godot) is left alone.
function Install-ToolsCheck([string]$Source, [string]$Project) {
    $from = Join-Path $Source 'godot\addons\tools_check'
    if (-not (Test-Path $from) -or -not (Test-Path (Join-Path $Project 'project.godot'))) { return $false }
    $to = Join-Path $Project 'addons\tools_check'
    New-Item -ItemType Directory $to -Force | Out-Null
    Copy-Item (Join-Path $from '*') $to -Force
    Enable-ToolsCheck (Join-Path $Project 'project.godot') | Out-Null
    return $true
}
