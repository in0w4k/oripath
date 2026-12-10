extends Node

signal language_changed(locale_code: String)

const COMPILED_TRANSLATIONS: Array[String] = [
	"res://assets/translations/ui.en.translation",
	"res://assets/translations/ui.ru.translation",
	"res://assets/translations/ui.kk.translation",
]
const CSV_PATHS: Array[String] = [
	"res://assets/translations/ui_data.txt",
	"res://assets/translations/ui.csv",
]
const SUPPORTED_LOCALES: Array[String] = ["kk", "ru", "en"]

# Embedded UTF-8 fallback guarantees translations NEVER show raw keys even on partial/remote deploys.
const FALLBACK_CSV: String = r"""keys,en,ru,kk
BTN_PLAY,PLAY,НАЧАТЬ,БАСТАУ
BTN_CONTINUE,CONTINUE,ПРОДОЛЖИТЬ,ЖАЛҒАСТЫРУ
BTN_RESTART,RESTART,ЗАНОВО,ҚАЙТА БАСТАУ
BTN_QUIT,QUIT,ВЫХОД,ШЫҒУ
TAB_MENU,MENU,МЕНЮ,МӘЗІР
TAB_SETTINGS,SETTINGS,НАСТРОЙКИ,БАПТАУЛАР
TAB_CHAPTERS,CHAPTERS,ГЛАВЫ,ТАРАУЛАР
SET_LANGUAGE,Language,Язык,Тіл
SET_MASTER,Master,Общая,Жалпы
SET_MUSIC,Music,Музыка,Музыка
SET_SFX,SFX,Эффекты,Әсерлер
SET_FULLSCREEN,Fullscreen,Полный экран,Толық экран
SET_MUSIC_ON,Music On,Музыка вкл.,Музыка қосулы
SET_PRIVACY_POLICY,Privacy Policy,Политика конфиденциальности,Құпиялылық саясаты
SET_PRIVACY_OPTIONS,Privacy Options,Настройки конфиденциальности,Құпиялылық баптаулары
SET_RESET,RESET PROGRESS,СБРОСИТЬ ПРОГРЕСС,ПРОГРЕСТІ ӨШІРУ
RESET_TITLE,RESET ALL PROGRESS?,СБРОСИТЬ ВЕСЬ ПРОГРЕСС?,БАРЛЫҚ ПРОГРЕСТІ ӨШІРУ КЕРЕК ПЕ?
RESET_INFO,"Best score (%d) and unlocked levels (%d / %d) will be deleted.\nThis action cannot be undone.","Рекорд (%d) и открытые уровни (%d / %d) будут удалены.\nЭто действие нельзя отменить.","Рекорд (%d) және ашылған деңгейлер (%d / %d) өшіріледі.\nБұл әрекетті қайтару мүмкін емес."
BTN_CANCEL,CANCEL,ОТМЕНА,БАС ТАРТУ
BTN_DELETE,DELETE,УДАЛИТЬ,ӨШІРУ
BEST_SCORE,BEST: %d · %s,РЕКОРД: %d · %s,РЕКОРД: %d · %s
CH_DREAM,I. DREAM · SHARDS OF MEMORY,I. СОН · ОСКОЛКИ ПАМЯТИ,I. ТҮС · ЖАД СЫНЫҚТАРЫ
CH_WARD1,II. WARD 4 · AWAKENING,II. ПАЛАТА №4 · ПРОБУЖДЕНИЕ,II. №4 ПАЛАТА · ОЯНУ
CH_STREET,III. STREET · HALLUCINATION,III. УЛИЦА · ГАЛЛЮЦИНАЦИЯ,III. КӨШЕ · ЕЛЕС
CH_WARD2,IV. ISOLATION WING · WARDS,IV. КРЫЛО ИЗОЛЯЦИИ · ПАЛАТЫ,IV. ОҚШАУЛАУ БӨЛІМІ · ПАЛАТАЛАР
CH_WARD3,V. OPERATING THEATER · NIGHTMARE,V. ОПЕРАЦИОННЫЙ БЛОК · КОШМАР,V. ОТА БӨЛМЕСІ · ҚОРҚЫНЫШТЫ ТҮС
PROMPT_NAME_TITLE,What is your name?,Как вас зовут?,Есіміңіз кім?
PROMPT_NAME_PLACEHOLDER,Enter your name...,Введите имя...,Есіміңізді енгізіңіз...
PROMPT_NAME_HINT,[ Continue ],[ Нажмите Enter ],[ Жалғастыру ]
DEFAULT_PLAYER_NAME,Player,Игрок,Ойыншы
HUD_SCORE,SCORE: %d,ОЧКИ: %d,ҰПАЙ: %d
HUD_KEYS,Keys: %d / 2,Ключи: %d / 2,Кілттер: %d / 2
HUD_ORIGAMI,Origami: %d / %d,Оригами: %d / %d,Оригами: %d / %d
HUD_FX_ON,FX: ON,FX: ВКЛ,ӘСЕР: ҚОС.
HUD_FX_OFF,FX: OFF,FX: ВЫКЛ,ӘСЕР: ӨШІР.
GOAL_SURVIVE,SURVIVE,ВЫЖИТЬ,ТІРІ ҚАЛУ
GOAL_ELIMINATE,KILL %d / %d,УБИТЬ %d / %d,ЖОЮ %d / %d
GOAL_GO_DOOR,GO TO THE DOOR!,ИДИ В ДВЕРЬ!,ЕСІККЕ БАР!
LVL_1_TITLE,WARD 4,ПАЛАТА №4,№4 ПАЛАТА
LVL_2_TITLE,ISOLATION WING,КРЫЛО ИЗОЛЯЦИИ,ОҚШАУЛАУ БӨЛІМІ
LVL_3_TITLE,OPERATING THEATER,ОПЕРАЦИОННЫЙ БЛОК,ОТА БӨЛМЕСІ
DOOR_EXIT_OPEN,EXIT OPEN!,ВЫХОД ОТКРЫТ!,ШЫҒУ ЕСІГІ АШЫЛДЫ!
DOOR_HINT_3D,"EXIT\n↓","ВЫХОД\n↓","ШЫҒУ\n↓"
DOOR_COMPASS_HERE,↑ WHITE DOOR,↑ БЕЛАЯ ДВЕРЬ,↑ АҚ ЕСІК
DOOR_COMPASS_FRONT,↑ WHITE DOOR (%d m),↑ БЕЛАЯ ДВЕРЬ (%d м),↑ АҚ ЕСІК (%d м)
DOOR_COMPASS_BACK,↓ WHITE DOOR BEHIND (%d m),↓ БЕЛАЯ ДВЕРЬ СЗАДИ (%d м),↓ АҚ ЕСІК АРТТА (%d м)
DOOR_COMPASS_RIGHT,→ WHITE DOOR RIGHT (%d m),→ БЕЛАЯ ДВЕРЬ СПРАВА (%d м),→ АҚ ЕСІК ОҢ ЖАҚТА (%d м)
DOOR_COMPASS_LEFT,← WHITE DOOR LEFT (%d m),← БЕЛАЯ ДВЕРЬ СЛЕВА (%d м),← АҚ ЕСІК СОЛ ЖАҚТА (%d м)
DEATH_STATS,Kills: %d  ·  Score: %d,Убийств: %d  ·  Очки: %d,Жойылды: %d  ·  Ұпай: %d
DEATH_TIME_UP,TIME'S UP!,ВРЕМЯ ВЫШЛО!,УАҚЫТ БІТТІ!
BTN_REVIVE_AD,+1 LIFE (AD),+1 ЖИЗНЬ (РЕКЛАМА),+1 ӨМІР (ЖАРНАМА)
BTN_RETRY,RETRY,ЗАНОВО,ҚАЙТАЛАУ
BTN_MENU,MAIN MENU,В МЕНЮ,МӘЗІРГЕ
RES_LEVEL_CLEAR,LEVEL %d CLEAR!,УРОВЕНЬ %d ПРОЙДЕН!,%d-ДЕҢГЕЙ ӨТІЛДІ!
RES_TRIAL_CLEAR,TRIAL COMPLETE!,ИСПЫТАНИЕ ПРОЙДЕНО!,СЫНАҚ АЯҚТАЛДЫ!
RES_BREAKDOWN,Enemies (%d): +%d  ·  Bonus: +%d,Враги (%d): +%d  ·  Бонус: +%d,Жаулар (%d): +%d  ·  Бонус: +%d
RES_TIME_BONUS,  ·  Time: +%d,  ·  Время: +%d,  ·  Уақыт: +%d
RES_TOTAL,TOTAL: %d%s,ИТОГО: %d%s,БАРЛЫҒЫ: %d%s
RES_NEW_RECORD,  ★ NEW RECORD!,  ★ НОВЫЙ РЕКОРД!,  ★ ЖАҢА РЕКОРД!
BTN_NEXT_CHAPTER,NEXT CHAPTER →,СЛЕДУЮЩАЯ ГЛАВА →,КЕЛЕСІ ТАРАУ →
BTN_WAKE_UP,WAKE UP →,ПРОСНУТЬСЯ →,ОЯНУ →
NOTIF_KEY_1,Key fragment found... (1/2),Собрана часть ключа... (1/2),Кілттің бөлігі табылды... (1/2)
NOTIF_KEY_2,Key assembled (2/2)!,Ключ собран (2/2)!,Кілт жиналды (2/2)!
NOTIF_CRANE,Paper crane (%d / %d),Бумажный журавлик (%d / %d),Қағаз тырна (%d / %d)
NOTIF_CRANES_ALL,All cranes collected! The White Door is open.,Все журавлики собраны! Белая Дверь открыта.,Барлық тырналар жиналды! Ақ Есік ашылды.
END_TEXT,THE END...,КОНЕЦ...,СОҢЫ...
LORE_HINT,Tap to continue...,Нажмите чтобы продолжить...,Жалғастыру үшін басыңыз...
TOUCH_FIRE,FIRE,ОГОНЬ,АТУ
TOUCH_JUMP,JUMP,ПРЫЖ,СЕКІР
TOUCH_RLD,RLD,ПЕРЕЗ,ОҚ
LORE_DREAM,"The ceiling vanished first.\nOnly sharp corners, silence, and what fractured in two remained.","Потолок исчез первым.\nОстались только углы, тишина и то, что раскололось надвое.","Алдымен төбе жоғалып кетті.\nТек бұрыштар, үнсіздік және қақ бөлінген жад қалды."
LORE_WARD1,"Blinding white light cuts the eyes. It smells of bleach — and somehow of snow.\nSomeone calls from the corridor, yet the voices sound far too high.","Белый свет режет глаза. Здесь пахнет хлоркой — и почему-то снегом.\nКто-то зовёт из коридора, но голоса слишком высокие.","Ақ жарық көзді қариды. Мұнда хлордың — әрі неге екені белгісіз, қардың иісі шығады.\nДәлізден біреу шақырады, бірақ дауыстары тым үрейлі."
LORE_STREET,"The door did not open outside — it only swapped the stage.\nWet asphalt, headlights that never brake, and folded paper still drifting in the air.","Дверь не открылась наружу — она просто сменила декорации.\nАсфальт мокрый, фары не тормозят, а в воздухе ещё кружит сложенная бумага.","Есік сыртқа ашылмады — ол тек көріністі ауыстырды.\nАсфальт дымқыл, шамдар тоқтамайды, ал ауада бүктелген қағаз әлі қалықтап жүр."
LORE_WARD2,"Tiles again. The same long corridor and dark glass.\nIt feels like you never left.","Снова кафель. Снова длинный коридор и тёмные стёкла.\nКажется, ты никуда не выходил.","Қайтадан кафель. Тағы да ұзын дәліз бен қараңғы әйнектер.\nСен ешқайда шықпаған сияқтысың."
LORE_WARD3,"The lamps flicker out one by one.\nBehind the last door lies silence — only footsteps beyond the wall.","Лампы гаснут одна за другой.\nЗа последней дверью тихо — слышны только шаги по ту сторону стены.","Шамдар бірінен соң бірі сөніп жатыр.\nСоңғы есіктің ар жағы тыныш — тек қабырғаның артынан аяқ дыбысы естіледі."
LORE_EPILOGUE,"Morning arrives without a sound. The ceiling is back in place.\nThe white sheet on the nightstand no longer moves, %s.","Утро приходит без звука. Потолок на месте.\nБелый лист на тумбочке больше не шевелится, %s.","Таң дыбыссыз атады. Төбе өз орнында.\nТумбочкадағы ақ парақ енді қозғалмайды, %s."
DEATH_MSG_0,Again?,Ещё раз?,Аһ... тағы бір рет пе?
DEATH_MSG_1,Seriously?,Серьёзно?,Шынымен бе?
DEATH_MSG_2,Try opening your eyes.,Попробуй открыть глаза.,Көзіңді ашып көр.
DEATH_MSG_3,"Is that all, {name}?","И это всё, {name}?","Барлығы осы ма, {name}?"
DEATH_MSG_4,Pull yourself together.,Соберись.,Өзіңді қолға ал.
DEATH_MSG_5,Almost made it.,Почти получилось.,Аз-ақ қалды.
CONSENT_STATUS_OK,Ad consent active,Согласие на рекламу активно,Жарнама келісімі белсенді
CONSENT_RESET_DONE,Privacy preferences updated,Настройки конфиденциальности обновлены,Құпиялылық баптаулары жаңартылды"""

var current_locale: String = "ru"
var _loaded: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_translations()
	TranslationServer.set_locale(current_locale)

func _load_translations() -> void:
	if _loaded:
		return
	_loaded = true

	# 1. Always register embedded UTF-8 fallback first (guaranteed on Android/Remote Deploy/fresh clone)
	_register_csv_text(FALLBACK_CSV)

	# 2. Load Godot compiled .translation resources if present
	for tr_path in COMPILED_TRANSLATIONS:
		if ResourceLoader.exists(tr_path):
			var res := load(tr_path)
			if res is Translation:
				TranslationServer.add_translation(res as Translation)

	# 3. Override from external CSV/TXT file if present
	for p in CSV_PATHS:
		if FileAccess.file_exists(p):
			var f := FileAccess.open(p, FileAccess.READ)
			if f:
				var content := f.get_as_text()
				f.close()
				if _register_csv_text(content):
					break

func _register_csv_text(text: String) -> bool:
	var lines := text.replace("\r\n", "\n").replace("\r", "\n").split("\n")
	if lines.size() < 2:
		return false

	var header := _parse_csv_line(lines[0])
	if header.size() < 2:
		return false

	var translations: Dictionary = {}
	for col in range(1, header.size()):
		var lang := header[col].strip_edges().to_lower()
		if lang == "":
			continue
		var t := Translation.new()
		t.locale = lang
		translations[col] = t

	var msg_count := 0
	for i in range(1, lines.size()):
		var line := lines[i].strip_edges()
		if line == "":
			continue
		var row := _parse_csv_line(lines[i])
		if row.is_empty():
			continue
		var key := row[0].strip_edges()
		if key == "":
			continue
		for col in translations.keys():
			if col < row.size():
				var val := row[col].replace("\\n", "\n")
				(translations[col] as Translation).add_message(key, val)
				msg_count += 1

	if msg_count == 0:
		return false

	for t in translations.values():
		TranslationServer.add_translation(t as Translation)
	return true

func _parse_csv_line(line: String) -> PackedStringArray:
	var result := PackedStringArray()
	var current := ""
	var in_quotes := false
	var i := 0
	var n := line.length()
	while i < n:
		var ch := line[i]
		if in_quotes:
			if ch == '"':
				if i + 1 < n and line[i + 1] == '"':
					current += '"'
					i += 1
				else:
					in_quotes = false
			else:
				current += ch
		else:
			if ch == '"':
				in_quotes = true
			elif ch == ',':
				result.append(current)
				current = ""
			else:
				current += ch
		i += 1
	result.append(current)
	return result

func set_language(locale_code: String, emit_event: bool = true) -> void:
	if not _loaded:
		_load_translations()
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
