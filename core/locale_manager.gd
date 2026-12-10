extends Node

signal language_changed(locale_code: String)

const CSV_PATHS: Array[String] = [
	"res://assets/translations/ui_data.txt",
	"res://assets/translations/ui.csv",
]
const SUPPORTED_LOCALES: Array[String] = ["kk", "ru", "en"]

var current_locale: String = "ru"
var _loaded: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_csv_translations()

func _load_csv_translations() -> void:
	if _loaded:
		return
	_loaded = true
	var chosen_path := ""
	for p in CSV_PATHS:
		if FileAccess.file_exists(p):
			chosen_path = p
			break
	if chosen_path == "":
		push_warning("LocaleManager: missing translation file")
		return

	var file := FileAccess.open(chosen_path, FileAccess.READ)
	if not file:
		push_warning("LocaleManager: could not open %s" % chosen_path)
		return

	var header := file.get_csv_line()
	if header.size() < 2:
		file.close()
		return

	var translations: Dictionary = {}
	for col in range(1, header.size()):
		var lang := header[col].strip_edges().to_lower()
		if lang == "":
			continue
		var t := Translation.new()
		t.locale = lang
		translations[col] = t

	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.is_empty():
			continue
		var key := row[0].strip_edges()
		if key == "":
			continue
		for col in translations.keys():
			if col < row.size():
				var val := row[col].replace("\\n", "\n")
				(translations[col] as Translation).add_message(key, val)
	file.close()

	for t in translations.values():
		TranslationServer.add_translation(t as Translation)

func set_language(locale_code: String, emit_event: bool = true) -> void:
	if not _loaded:
		_load_csv_translations()
	var clean := locale_code.strip_edges().to_lower()
	if clean.length() > 2:
		clean = clean.substr(0, 2)
	if not SUPPORTED_LOCALES.has(clean):
		clean = "en"
	current_locale = clean
	TranslationServer.set_locale(current_locale)
	if emit_event:
		language_changed.emit(current_locale)

func get_language() -> String:
	return current_locale

func detect_system_locale() -> String:
	var sys := OS.get_locale_language().to_lower()
	if SUPPORTED_LOCALES.has(sys):
		return sys
	return "ru"
