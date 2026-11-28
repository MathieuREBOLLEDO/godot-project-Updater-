@tool
extends EditorPlugin
## Ice and Fire: the tools (add-ons in submodules) live on their own; the project expects them on given commits,
## recorded on GitHub. At startup (and when the editor gets the focus back), this plugin asks Project Updater
## (tools/updater/updater.ps1 -Check) where each add-on stands, in the background: Godot opens normally either way.
## When an add-on is behind or missing, a warning button shows in the editor's toolbar; it opens the list and an
## "Update add-ons" button that runs UpdateProject.bat addons (only the add-ons move, the project is not touched).
## At the first check of a session, the list also pops up by itself: "Later" keeps the current versions.
## A missing add-on (a clone without its submodules) cannot be worked without: it is installed right away, with
## nothing to lose. Once the update is done (seen when Godot gets the focus back), the plugins Godot switched off
## while their add-on was missing are taken back from project.godot (the updater turns them back on there), and a
## "Restart Godot" button loads everything.
## An add-on on a branch of its own (a tool being worked on) is never reported.
## Settings in tools/updater/updater.cfg: tools_check (false turns it off), tools_check_recheck_seconds, language.
## Installed and kept up to date by Project Updater (install.ps1, self-update): do not edit the copy in a project.

const UPDATER := "res://tools/updater/updater.ps1"
const CONFIG := "res://tools/updater/updater.cfg"
const DEFAULT_RECHECK_SECONDS := 300

## Interface texts. English is the reference: a missing key falls back to it. Language: updater.cfg "language".
const TEXTS: Dictionary = {
	"en": {
		"button": "Tools out of date (%d)",
		"tooltip": "Some add-ons are not on the version this project expects on GitHub. Click for the list.",
		"title": "Tools out of date",
		"intro": "These add-ons are not on the version the project expects. You can keep working: update them when you want.",
		"behind": "%s: %s → %s",
		"missing": "%s: not installed",
		"update": "Update add-ons",
		"later": "Later",
		"launched": "The update runs in its own window. Come back here once it says Done.",
		"warning": "Tools out of date: %s. Toolbar button \"Tools out of date\" to update the add-ons.",
		"missing_title": "Add-ons missing",
		"missing_intro": "This project needs add-ons that are not installed (a clone without its submodules). They are being installed in their own window; come back here once it says Done.",
		"ready_title": "Add-ons ready",
		"ready": "The add-ons are up to date. Restart Godot to load them (errors shown before the restart came from the missing add-ons).",
		"restart": "Restart Godot",
	},
	"fr": {
		"button": "Outils pas à jour (%d)",
		"tooltip": "Des add-ons ne sont pas sur la version attendue par ce projet sur GitHub. Clique pour la liste.",
		"title": "Outils pas à jour",
		"intro": "Ces add-ons ne sont pas sur la version attendue par le projet. Tu peux continuer à travailler : mets-les à jour quand tu veux.",
		"behind": "%s : %s → %s",
		"missing": "%s : pas installé",
		"update": "Mettre les add-ons à jour",
		"later": "Plus tard",
		"launched": "La mise à jour tourne dans sa propre fenêtre. Reviens ici quand elle affiche Terminé.",
		"warning": "Outils pas à jour : %s. Bouton « Outils pas à jour » de la barre d'outils pour mettre les add-ons à jour.",
		"missing_title": "Add-ons manquants",
		"missing_intro": "Ce projet a besoin d'add-ons qui ne sont pas installés (un clone sans ses sous-modules). Ils s'installent dans leur propre fenêtre ; reviens ici quand elle affiche Terminé.",
		"ready_title": "Add-ons prêts",
		"ready": "Les add-ons sont à jour. Relance Godot pour les charger (les erreurs d'avant la relance venaient des add-ons manquants).",
		"restart": "Relancer Godot",
	},
}

var _settings: Dictionary = {}
var _thread: Thread
var _button: Button
var _dialog: AcceptDialog
var _late: Array[Dictionary] = []
var _last_check_ms: int = -1
var _check_on_focus: bool = false
## First answer of the session: the list pops up by itself (once).
var _first_check: bool = true
## The update window was opened from here: the next clean check offers the restart.
var _update_launched: bool = false
var _restart_offered: bool = false


func _enter_tree() -> void:
	if OS.get_name() != "Windows" or not FileAccess.file_exists(UPDATER):
		return
	_settings = _read_settings()
	if _settings.get("tools_check", "true") == "false":
		return
	_button = Button.new()
	_button.flat = true
	_button.visible = false
	_button.tooltip_text = _t("tooltip")
	_button.add_theme_color_override("font_color", _warning_color())
	var theme: Theme = EditorInterface.get_editor_theme()
	if theme and theme.has_icon("StatusWarning", "EditorIcons"):
		_button.icon = theme.get_icon("StatusWarning", "EditorIcons")
	_button.pressed.connect(_show_dialog)
	add_control_to_container(CONTAINER_TOOLBAR, _button)
	_dialog = AcceptDialog.new()
	_dialog.title = _t("title")
	_dialog.ok_button_text = _t("update")
	_dialog.add_cancel_button(_t("later"))
	_dialog.confirmed.connect(_on_dialog_confirmed)
	EditorInterface.get_base_control().add_child(_dialog)
	# Empty add-on folders (a clone without its submodules, a ZIP from GitHub): seen right away, without git.
	var empty: Array[Dictionary] = _empty_addons()
	if not empty.is_empty():
		_late = empty
		_update_button()
		_launch_update()
		_show_list("missing_title", "missing_intro")
		_dialog.get_ok_button().disabled = true
	_start_check()


func _exit_tree() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()
	if _button:
		remove_control_from_container(CONTAINER_TOOLBAR, _button)
		_button.queue_free()
	if _dialog:
		_dialog.queue_free()


func _notification(what: int) -> void:
	if what != NOTIFICATION_APPLICATION_FOCUS_IN or not _button:
		return
	var recheck_ms: int = int(_settings.get("tools_check_recheck_seconds", str(DEFAULT_RECHECK_SECONDS))) * 1000
	if _check_on_focus or Time.get_ticks_msec() - _last_check_ms > recheck_ms:
		_check_on_focus = false
		_start_check()


func _start_check() -> void:
	if _thread and _thread.is_alive():
		return
	if _thread and _thread.is_started():
		_thread.wait_to_finish()
	_last_check_ms = Time.get_ticks_msec()
	_thread = Thread.new()
	_thread.start(_run_check)


## In the background: Project Updater fetches and compares (no window, nothing changed).
func _run_check() -> void:
	var output: Array = []
	var args: PackedStringArray = ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ProjectSettings.globalize_path(UPDATER),
		"-Root", ProjectSettings.globalize_path("res://"), "-Check"]
	var code: int = OS.execute("powershell", args, output, true)
	_on_checked.call_deferred(code, "\n".join(output))


func _on_checked(code: int, text: String) -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()
	if code != 0 or not _button:
		return
	_late.clear()
	for line: String in text.split("\n", false):
		var parts: PackedStringArray = line.strip_edges().split("|")
		if parts.size() == 5 and parts[0] == "tool" and (parts[2] == "behind" or parts[2] == "missing"):
			_late.append({"path": parts[1], "state": parts[2], "actual": parts[3], "expected": parts[4]})
	# Without git (ZIP) the check says nothing: the empty folders still count.
	for tool: Dictionary in _empty_addons():
		if not _late.any(func(known: Dictionary) -> bool: return known.path == tool.path):
			_late.append(tool)
	if _update_button():
		var names: PackedStringArray = []
		for tool: Dictionary in _late:
			names.append(str(tool.path).get_file())
		push_warning(_t("warning") % ", ".join(names))
	var first: bool = _first_check
	_first_check = false
	if _late.is_empty():
		if _update_launched and not _restart_offered:
			_offer_restart()
		return
	var missing: bool = _late.any(func(tool: Dictionary) -> bool: return tool.state == "missing")
	if missing and not _update_launched:
		_launch_update()
		_show_list("missing_title", "missing_intro")
		_dialog.get_ok_button().disabled = true
	elif first and not _update_launched:
		_show_dialog()


## Shows the toolbar button when something is late. True when it just appeared.
func _update_button() -> bool:
	var was_visible: bool = _button.visible
	_button.visible = not _late.is_empty()
	_button.text = _t("button") % _late.size()
	return _button.visible and not was_visible


## The submodules of .gitmodules whose folder is empty or absent.
func _empty_addons() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if not FileAccess.file_exists("res://.gitmodules"):
		return found
	for line: String in FileAccess.get_file_as_string("res://.gitmodules").split("\n", false):
		var at: int = line.find("=")
		if at < 0 or line.left(at).strip_edges() != "path":
			continue
		var path: String = line.substr(at + 1).strip_edges()
		var dir: DirAccess = DirAccess.open("res://" + path)
		if dir == null or (dir.get_files().is_empty() and dir.get_directories().is_empty()):
			found.append({"path": path, "state": "missing", "actual": "", "expected": ""})
	return found


func _show_dialog() -> void:
	_restart_offered = false
	_show_list("title", "intro")
	_dialog.get_ok_button().text = _t("update")
	_dialog.get_ok_button().disabled = false


func _show_list(title_key: String, intro_key: String) -> void:
	var lines: PackedStringArray = [_t(intro_key), ""]
	for tool: Dictionary in _late:
		if tool.state == "missing":
			lines.append(_t("missing") % tool.path)
		else:
			lines.append(_t("behind") % [tool.path, str(tool.actual).left(7), str(tool.expected).left(7)])
	_dialog.title = _t(title_key)
	_dialog.dialog_text = "\n".join(lines)
	_dialog.popup_centered()


func _on_dialog_confirmed() -> void:
	if _restart_offered:
		EditorInterface.restart_editor(false)
		return
	_launch_update()
	_dialog.dialog_text = _t("launched")
	_dialog.get_ok_button().disabled = true
	_dialog.popup_centered.call_deferred()


## Project Updater in a console window of its own (the log stays visible, Godot keeps running): the add-ons only, or,
## in a folder without git (ZIP from GitHub), the whole update that links it to GitHub and installs the add-ons.
## PowerShell directly, not cmd /c UpdateProject.bat: cmd breaks a path with spaces and parentheses.
func _launch_update() -> void:
	var mode: String = "-AddonsOnly" if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://.git")) else "-NoWindow"
	OS.create_process("powershell", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ProjectSettings.globalize_path(UPDATER),
		"-Root", ProjectSettings.globalize_path("res://"), mode, "-Pause"], true)
	_update_launched = true
	_check_on_focus = true


## Godot removed from its settings the plugins whose add-on was missing; the updater put them back in
## project.godot. Taking that list back in memory keeps a later save of the settings from switching them off again.
func _offer_restart() -> void:
	_restart_offered = true
	var on_disk: PackedStringArray = _enabled_plugins_on_disk()
	if not on_disk.is_empty():
		ProjectSettings.set_setting("editor_plugins/enabled", on_disk)
	_dialog.title = _t("ready_title")
	_dialog.dialog_text = _t("ready")
	_dialog.get_ok_button().text = _t("restart")
	_dialog.get_ok_button().disabled = false
	_dialog.popup_centered()


func _enabled_plugins_on_disk() -> PackedStringArray:
	var config := ConfigFile.new()
	if config.load("res://project.godot") != OK:
		return PackedStringArray()
	return PackedStringArray(config.get_value("editor_plugins", "enabled", PackedStringArray()))


func _read_settings() -> Dictionary:
	var found: Dictionary = {}
	if not FileAccess.file_exists(CONFIG):
		return found
	for line: String in FileAccess.get_file_as_string(CONFIG).split("\n", false):
		var at: int = line.find("=")
		if at > 0 and not line.begins_with(";"):
			found[line.left(at).strip_edges()] = line.substr(at + 1).strip_edges()
	return found


func _t(key: String) -> String:
	var table: Dictionary = TEXTS.get(_settings.get("language", "en"), TEXTS.en)
	return str(table.get(key, TEXTS.en[key]))


func _warning_color() -> Color:
	var theme: Theme = EditorInterface.get_editor_theme()
	if theme and theme.has_color("warning_color", "Editor"):
		return theme.get_color("warning_color", "Editor")
	return Color.ORANGE
