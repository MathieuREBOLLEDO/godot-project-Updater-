# The Godot side of Project Updater: addons/tools_check, a small editor plugin
# that says when the project's add-ons are not on the commits it expects, with
# a button that runs UpdateProject.bat addons. Copied into the project (part of
# the project, not a submodule: it works even when an add-on is broken) and
# enabled in project.godot, by install.ps1 and by the self-update.

$script:ToolsCheckEntry = 'res://addons/tools_check/plugin.cfg'

# Adds the plugin to [editor_plugins] enabled=PackedStringArray(...) of a
# project.godot. Returns $true when the file changed.
function Enable-ToolsCheck([string]$ProjectFile) {
    if (-not (Test-Path $ProjectFile)) { return $false }
    $text = [IO.File]::ReadAllText($ProjectFile)
    if ($text.Contains($script:ToolsCheckEntry)) { return $false }
    $nl = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
    $quoted = '"' + $script:ToolsCheckEntry + '"'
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
