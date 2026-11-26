@tool
extends EditorPlugin
## Ice and Fire: the tools (add-ons in submodules) live on their own; the project expects them on given commits,
## recorded on GitHub. At startup (and when the editor gets the focus back), this plugin asks Project Updater
## (tools/updater/updater.ps1 -Check) where each add-on stands, in the background: Godot opens normally either way.
## When an add-on is behind or missing, a warning button shows in the editor's toolbar; it opens the list and an
## "Update add-ons" button that runs UpdateProject.bat addons (only the add-ons move, the project is not touched).
## An add-on on a branch of its own (a tool being worked on) is never reported.
## Settings in tools/updater/updater.cfg: tools_check (false turns it off), tools_check_recheck_seconds, language.
## Installed and kept up to date by Project Updater (install.ps1, self-update): do not edit the copy in a project.

const UPDATER := "res://tools/updater/updater.ps1"
const CONFIG := "res://tools/updater/updater.cfg"
const BATCH := "res://UpdateProject.bat"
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
		"launched": "The update runs in its own window. Restart Godot once it says Done.",
		"warning": "Tools out of date: %s. Toolbar button \"Tools out of date\" to update the add-ons.",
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
		"launched": "La mise à jour tourne dans sa propre fenêtre. Relance Godot quand elle affiche Terminé.",
		"warning": "Outils pas à jour : %s. Bouton « Outils pas à jour » de la barre d'outils pour mettre les add-ons à jour.",
	},
}

var _settings: Dictionary = {}
var _thread: Thread
var _button: Button
var _dialog: AcceptDialog
var _late: Array[Dictionary] = []
var _last_check_ms: int = -1
var _check_on_focus: bool = false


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
	_dialog.confirmed.connect(_launch_update)
	EditorInterface.get_base_control().add_child(_dialog)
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
	var was_visible: bool = _button.visible
	_button.visible = not _late.is_empty()
	_button.text = _t("button") % _late.size()
	if _button.visible and not was_visible:
		var names: PackedStringArray = []
		for tool: Dictionary in _late:
			names.append(str(tool.path).get_file())
		push_warning(_t("warning") % ", ".join(names))


func _show_dialog() -> void:
	var lines: PackedStringArray = [_t("intro"), ""]
	for tool: Dictionary in _late:
		if tool.state == "missing":
			lines.append(_t("missing") % tool.path)
		else:
			lines.append(_t("behind") % [tool.path, str(tool.actual).left(7), str(tool.expected).left(7)])
	_dialog.dialog_text = "\n".join(lines)
	_dialog.get_ok_button().disabled = false
	_dialog.popup_centered()


## UpdateProject.bat addons, in a console window of its own: the log stays visible, Godot keeps running.
func _launch_update() -> void:
	var batch: String = ProjectSettings.globalize_path(BATCH)
	if not FileAccess.file_exists(BATCH):
		return
	OS.create_process("cmd.exe", ["/c", batch, "addons"], true)
	_check_on_focus = true
	_dialog.dialog_text = _t("launched")
	_dialog.get_ok_button().disabled = true
	_dialog.popup_centered.call_deferred()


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
