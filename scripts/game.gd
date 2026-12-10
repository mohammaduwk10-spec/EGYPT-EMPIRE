
extends Control

const SAVE_PATH := "user://egypt_empire_save.cfg"

class BoardCanvas extends Control:
    var painter: Callable
    func _draw() -> void:
        if painter.is_valid():
            painter.call()

const PLAYER_COLORS: Array[Color] = [
    Color("#e85d4a"), Color("#42a5f5"), Color("#f5c542"), Color("#55c98b")
]

const TILE_NAMES: Array[String] = [
    "البداية", "الإسكندرية", "ضريبة", "طنطا", "المنصورة", "فرصة",
    "بورسعيد", "الإسماعيلية", "استراحة", "السويس", "الأقصر", "ضريبة",
    "أسوان", "الفيوم", "فرصة", "شرم الشيخ", "الغردقة", "السجن",
    "الجيزة", "القاهرة", "ضريبة", "دمياط", "المنيا", "فرصة",
    "العلمين", "سوهاج", "استراحة", "مصر الجديدة"
]

const TILE_PRICES: Array[int] = [
    0, 120, 0, 140, 160, 0, 180, 190, 0, 210, 230, 0, 250, 260,
    0, 280, 300, 0, 320, 350, 0, 370, 390, 0, 410, 430, 0, 460
]

const TILE_RENTS: Array[int] = [
    0, 18, 0, 22, 25, 0, 28, 30, 0, 34, 38, 0, 42, 45,
    0, 50, 55, 0, 60, 68, 0, 72, 76, 0, 82, 86, 0, 95
]

const PROPERTY_GROUPS: Array[int] = [
    -1, 0, -1, 0, 0, -1, 1, 1, -1, 1, 2, -1, 2, 2,
    -1, 3, 3, -1, 4, 4, -1, 5, 5, -1, 6, 6, -1, 6
]

const BOARD_ORDER: Array[int] = [
    0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15,
    16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27
]

var players: Array = []
var owners: Array[int] = []
var buildings: Array[int] = []
var mortgaged: Array[bool] = []

var current_player := 0
var turn_count := 1
var last_roll := 0
var last_doubles := false
var extra_turn := false
var awaiting_purchase := false
var game_over := false
var log_lines: Array = []
var rng := RandomNumberGenerator.new()

var board_panel: Control
var info_label: Label
var status_label: Label
var money_label: Label
var log_label: RichTextLabel
var roll_button: Button
var buy_button: Button
var build_button: Button
var end_button: Button
var save_button: Button
var load_button: Button
var help_button: Button
var mortgage_button: Button
var dice_label: Label
var tile_detail: Label


func _ready() -> void:
    rng.randomize()
    _new_game()
    _build_ui()
    _refresh()


func _new_game() -> void:
    players = [
        {"name": "أنت", "money": 1500, "pos": 0, "human": true, "jailed": false},
        {"name": "منافس 1", "money": 1500, "pos": 0, "human": false, "jailed": false},
        {"name": "منافس 2", "money": 1500, "pos": 0, "human": false, "jailed": false},
        {"name": "منافس 3", "money": 1500, "pos": 0, "human": false, "jailed": false}
    ]

    owners.resize(TILE_NAMES.size())
    buildings.resize(TILE_NAMES.size())
    mortgaged.resize(TILE_NAMES.size())

    for i in range(owners.size()):
        owners[i] = -1
        buildings[i] = 0
        mortgaged[i] = false

    current_player = 0
    turn_count = 1
    last_roll = 0
    last_doubles = false
    extra_turn = false
    awaiting_purchase = false
    game_over = false
    log_lines.clear()

    _log("بدأت اللعبة! أنت وثلاثة منافسين في إمبراطورية مصر.")


func _build_ui() -> void:
    for child in get_children():
        child.queue_free()

    var bg := ColorRect.new()
    bg.color = Color("#101c2a")
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

    var root := HBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 14)
    root.add_theme_constant_override("margin_left", 18)
    root.add_theme_constant_override("margin_top", 16)
    root.add_theme_constant_override("margin_right", 18)
    root.add_theme_constant_override("margin_bottom", 16)
    add_child(root)

    var left := VBoxContainer.new()
    left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    left.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(left)

    var title := Label.new()
    title.text = "🇪🇬  EGYPT EMPIRE  |  إمبراطورية مصر"
    title.add_theme_font_size_override("font_size", 27)
    title.add_theme_color_override("font_color", Color("#f4d27a"))
    left.add_child(title)

    board_panel = BoardCanvas.new()
    board_panel.painter = Callable(self, "_draw_board")
    board_panel.custom_minimum_size = Vector2(720, 535)
    board_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    board_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    left.add_child(board_panel)

    var right := PanelContainer.new()
    right.custom_minimum_size = Vector2(400, 0)
    right.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(right)

    var side := VBoxContainer.new()
    side.add_theme_constant_override("separation", 9)
    right.add_child(side)

    status_label = Label.new()
    status_label.add_theme_font_size_override("font_size", 22)
    status_label.add_theme_color_override("font_color", Color("#f4d27a"))
    side.add_child(status_label)

    money_label = Label.new()
    money_label.add_theme_font_size_override("font_size", 18)
    side.add_child(money_label)

    dice_label = Label.new()
    dice_label.text = "🎲  —"
    dice_label.add_theme_font_size_override("font_size", 25)
    side.add_child(dice_label)

    tile_detail = Label.new()
    tile_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    tile_detail.custom_minimum_size.y = 54
    side.add_child(tile_detail)

    roll_button = _make_button("🎲  ارْمِ النرد وحرّك")
    roll_button.pressed.connect(_on_roll)
    side.add_child(roll_button)

    buy_button = _make_button("شراء العقار")
    buy_button.pressed.connect(_buy_property)
    side.add_child(buy_button)

    build_button = _make_button("تطوير العقار")
    build_button.pressed.connect(_build_property)
    side.add_child(build_button)

    mortgage_button = _make_button("رهن / فك الرهن")
    mortgage_button.pressed.connect(_toggle_mortgage)
    side.add_child(mortgage_button)

    end_button = _make_button("إنهاء الدور / تخطي الشراء")
    end_button.pressed.connect(_end_turn)
    side.add_child(end_button)

    var sep := HSeparator.new()
    side.add_child(sep)

    var players_title := Label.new()
    players_title.text = "الأرصدة والممتلكات"
    players_title.add_theme_font_size_override("font_size", 18)
    side.add_child(players_title)

    info_label = Label.new()
    info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    info_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
    side.add_child(info_label)

    var log_title := Label.new()
    log_title.text = "سجل الأحداث"
    side.add_child(log_title)

    log_label = RichTextLabel.new()
    log_label.custom_minimum_size.y = 115
    log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
    log_label.fit_content = true
    side.add_child(log_label)

    var footer := HBoxContainer.new()
    side.add_child(footer)

    save_button = _make_button("حفظ")
    save_button.pressed.connect(_save_game)
    footer.add_child(save_button)

    load_button = _make_button("تحميل")
    load_button.pressed.connect(_load_game)
    footer.add_child(load_button)

    help_button = _make_button("القواعد")
    help_button.pressed.connect(_show_help)
    footer.add_child(help_button)

    var reset_button := _make_button("لعبة جديدة")
    reset_button.pressed.connect(_confirm_new_game)
    footer.add_child(reset_button)


func _make_button(caption: String) -> Button:
    var b := Button.new()
    b.text = caption
    b.custom_minimum_size = Vector2(0, 43)
    b.add_theme_font_size_override("font_size", 17)
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return b


func _draw_board() -> void:
    if board_panel == null:
        return

    var s := board_panel.size
    var rect := Rect2(Vector2(8, 8), s - Vector2(16, 16))

    board_panel.draw_rect(rect, Color("#d9c49a"), true)
    board_panel.draw_rect(rect, Color("#806744"), false, 5)

    var center := Rect2(
        Vector2(s.x * 0.28, s.y * 0.28),
        Vector2(s.x * 0.44, s.y * 0.44)
    )

    board_panel.draw_rect(center, Color("#173d4a"), true)

    board_panel.draw_string(
        ThemeDB.fallback_font,
        center.position + Vector2(40, 78),
        "EGYPT",
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        36,
        Color("#f4d27a")
    )

    board_panel.draw_string(
        ThemeDB.fallback_font,
        center.position + Vector2(32, 116),
        "EMPIRE",
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        31,
        Color.WHITE
    )

    board_panel.draw_string(
        ThemeDB.fallback_font,
        center.position + Vector2(37, 155),
        "النيل • الأهرامات • المدن",
        HORIZONTAL_ALIGNMENT_LEFT,
        -1,
        17,
        Color("#c6e5e7")
    )

    var points: Array[Vector2] = []
    var margin := 18.0
    var w := s.x - margin * 2.0
    var h := s.y - margin * 2.0

    for i in range(28):
        var p := Vector2.ZERO

        if i <= 7:
            p = Vector2(margin + w * float(i) / 7.0, margin)
        elif i <= 14:
            p = Vector2(margin + w, margin + h * float(i - 7) / 7.0)
        elif i <= 21:
            p = Vector2(margin + w * (1.0 - float(i - 14) / 7.0), margin + h)
        else:
            p = Vector2(margin, margin + h * (1.0 - float(i - 21) / 7.0))

        points.append(p)

    for i in range(points.size()):
        var p := points[i]
        var tile_rect := Rect2(p - Vector2(38, 25), Vector2(76, 50))
        var fill := Color("#f3e7c8")

        if i % 7 == 2 or i % 7 == 5:
            fill = Color("#d7e7df")

        board_panel.draw_rect(tile_rect, fill, true)
        board_panel.draw_rect(tile_rect, Color("#705b3e"), false, 1.5)

        if TILE_PRICES[i] > 0:
            board_panel.draw_rect(
                Rect2(tile_rect.position, Vector2(76, 7)),
                _owner_color(owners[i]),
                true
            )

        var short_name := TILE_NAMES[i]
        if short_name.length() > 9:
            short_name = short_name.substr(0, 8) + "…"

        board_panel.draw_string(
            ThemeDB.fallback_font,
            p + Vector2(-34, 1),
            short_name,
            HORIZONTAL_ALIGNMENT_LEFT,
            68,
            11,
            Color("#17232b")
        )

        if buildings[i] > 0:
            board_panel.draw_string(
                ThemeDB.fallback_font,
                p + Vector2(-25, 18),
                "⌂".repeat(min(buildings[i], 4)),
                HORIZONTAL_ALIGNMENT_LEFT,
                60,
                13,
                Color("#9a3d28")
            )

        if mortgaged[i]:
            board_panel.draw_string(
                ThemeDB.fallback_font,
                p + Vector2(-32, 18),
                "مرهون",
                HORIZONTAL_ALIGNMENT_LEFT,
                65,
                11,
                Color("#a32626")
            )

        for pi in range(players.size()):
            if int(players[pi].pos) == i:
                var offset := Vector2(
                    -18 + (pi % 2) * 23,
                    -8 + int(pi / 2) * 20
                )
                board_panel.draw_circle(p + offset, 7, PLAYER_COLORS[pi])
                board_panel.draw_arc(
                    p + offset, 7, 0, TAU, 20, Color.BLACK, 1.2
                )


func _owner_color(owner: int) -> Color:
    if owner < 0:
        return Color("#9b9b9b")
    return PLAYER_COLORS[owner]

func _refresh() -> void:
    if not is_instance_valid(board_panel):
        return

    var p: Dictionary = players[current_player]

    status_label.text = "الدور: " + str(p.name) + (
        "  (أنت)" if p.human else "  (الكمبيوتر)"
    )

    money_label.text = "الرصيد: " + _money(int(p.money)) + " جنيه"
    dice_label.text = "🎲  " + (str(last_roll) if last_roll > 0 else "—")

    var pos := int(p.pos)
    var detail := TILE_NAMES[pos]

    if TILE_PRICES[pos] > 0:
        detail += " | السعر: " + str(TILE_PRICES[pos])
        detail += " | الإيجار: " + str(_rent_for(pos))
        detail += " | المالك: " + (
            "البنك" if owners[pos] < 0 else str(players[owners[pos]].name)
        )
        detail += " | التطوير: " + str(buildings[pos])
        detail += " | الحالة: " + ("مرهون" if mortgaged[pos] else "نشط")

        if _owns_complete_group(owners[pos], PROPERTY_GROUPS[pos]):
            detail += " | مجموعة مكتملة: إيجار مضاعف"

    tile_detail.text = "موقع اللاعب: " + detail

    var lines: Array[String] = []

    for i in range(players.size()):
        var owned := 0

        for owner in owners:
            if owner == i:
                owned += 1

        lines.append(
            str(players[i].name) + ": "
            + _money(int(players[i].money))
            + " ج | عقارات: " + str(owned)
            + (" | خارج اللعبة" if int(players[i].money) < 0 else "")
        )

    info_label.text = "\n".join(lines)

    log_label.clear()

    for line in log_lines:
        log_label.append_text(line + "\n")

    var human_turn := bool(p.human) and not game_over

    roll_button.disabled = not human_turn or awaiting_purchase

    buy_button.disabled = (
        not human_turn
        or not awaiting_purchase
        or owners[pos] >= 0
        or int(p.money) < TILE_PRICES[pos]
    )

    build_button.disabled = (
        not human_turn
        or awaiting_purchase
        or not _can_build(current_player, pos)
    )

    mortgage_button.disabled = (
        not human_turn
        or awaiting_purchase
        or owners[pos] != current_player
    )

    mortgage_button.text = "فك الرهن" if mortgaged[pos] else "رهن العقار"
    end_button.disabled = not human_turn
    save_button.disabled = game_over

    board_panel.queue_redraw()


func _money(value: int) -> String:
    return str(value)


func _on_roll() -> void:
    if game_over or awaiting_purchase or not players[current_player].human:
        return

    _take_turn_action()


func _take_turn_action() -> void:
    var die_a := rng.randi_range(1, 6)
    var die_b := rng.randi_range(1, 6)
    var roll := die_a + die_b

    last_doubles = die_a == die_b
    extra_turn = last_doubles
    last_roll = roll

    var old_pos := int(players[current_player].pos)
    var new_pos := (old_pos + roll) % TILE_NAMES.size()

    if new_pos < old_pos:
        players[current_player].money = int(players[current_player].money) + 200
        _log(str(players[current_player].name) + " مرّ على البداية وحصل على 200 جنيه.")

    players[current_player].pos = new_pos

    _log(
        str(players[current_player].name)
        + " رمى " + str(die_a) + " + " + str(die_b)
        + " ووصل إلى " + TILE_NAMES[new_pos] + "."
    )

    if last_doubles:
        _log("🎉 دبل! " + str(players[current_player].name) + " حصل على دور إضافي.")

    _resolve_tile(current_player)
    _refresh()


func _resolve_tile(player_id: int) -> void:
    var pos := int(players[player_id].pos)

    if TILE_PRICES[pos] > 0:
        if owners[pos] == -1:
            if bool(players[player_id].human):
                awaiting_purchase = true
                _log("العقار متاح للشراء. يمكنك شراؤه أو إنهاء الدور.")
            elif int(players[player_id].money) >= TILE_PRICES[pos] + 100:
                owners[pos] = player_id
                players[player_id].money = int(players[player_id].money) - TILE_PRICES[pos]
                _log(str(players[player_id].name) + " اشترى " + TILE_NAMES[pos] + ".")

        elif owners[pos] != player_id and not mortgaged[pos]:
            var rent := _rent_for(pos)

            players[player_id].money = int(players[player_id].money) - rent
            players[owners[pos]].money = int(players[owners[pos]].money) + rent

            _log(
                str(players[player_id].name)
                + " دفع إيجار " + str(rent)
                + " جنيه إلى " + str(players[owners[pos]].name) + "."
            )

            _settle_debt(player_id)

    elif pos == 2 or pos == 11 or pos == 20:
        players[player_id].money = int(players[player_id].money) - 100
        _log(str(players[player_id].name) + " دفع ضريبة 100 جنيه.")
        _settle_debt(player_id)

    elif pos == 5 or pos == 14 or pos == 23:
        var card := rng.randi_range(0, 3)

        var messages := [
            "مكافأة من السياحة! +150 جنيه",
            "صيانة مفاجئة! -100 جنيه",
            "هدية من البنك! +200 جنيه",
            "رسوم خدمات! -75 جنيه"
        ]

        var changes := [150, -100, 200, -75]

        players[player_id].money = int(players[player_id].money) + changes[card]
        _log(str(players[player_id].name) + ": " + messages[card])
        _settle_debt(player_id)

    elif pos == 17:
        players[player_id].jailed = true
        _log(str(players[player_id].name) + " دخل السجن؛ يفوّت دوره القادم.")

    elif pos == 8 or pos == 26:
        players[player_id].money = int(players[player_id].money) + 50
        _log(str(players[player_id].name) + " استراح وحصل على 50 جنيه.")


func _buy_property() -> void:
    if not awaiting_purchase:
        return

    var pos := int(players[current_player].pos)

    if owners[pos] == -1 and int(players[current_player].money) >= TILE_PRICES[pos]:
        owners[pos] = current_player
        players[current_player].money = int(players[current_player].money) - TILE_PRICES[pos]
        _log("اشتريت " + TILE_NAMES[pos] + " مقابل " + str(TILE_PRICES[pos]) + " جنيه.")

    awaiting_purchase = false
    _refresh()


func _can_build(player_id: int, pos: int) -> bool:
    return (
        TILE_PRICES[pos] > 0
        and owners[pos] == player_id
        and not mortgaged[pos]
        and buildings[pos] < 4
        and int(players[player_id].money) >= 100
    )


func _toggle_mortgage() -> void:
    var pos := int(players[current_player].pos)

    if owners[pos] != current_player or TILE_PRICES[pos] <= 0:
        return

    if not mortgaged[pos]:
        if buildings[pos] > 0:
            _log("لا يمكن رهن عقار عليه تطويرات. بِع التطويرات أولًا.")
            _refresh()
            return

        mortgaged[pos] = true
        var value := int(TILE_PRICES[pos] / 2)
        players[current_player].money = int(players[current_player].money) + value

        _log("رهنت " + TILE_NAMES[pos] + " وحصلت على " + str(value) + " جنيه.")

    else:
        var cost := int(TILE_PRICES[pos] * 0.6)

        if int(players[current_player].money) < cost:
            _log("رصيدك لا يكفي لفك الرهن؛ تحتاج " + str(cost) + " جنيه.")
        else:
            players[current_player].money = int(players[current_player].money) - cost
            mortgaged[pos] = false

            _log("فككت رهن " + TILE_NAMES[pos] + " مقابل " + str(cost) + " جنيه.")

    _refresh()


func _build_property() -> void:
    var pos := int(players[current_player].pos)

    if not _can_build(current_player, pos):
        return

    players[current_player].money = int(players[current_player].money) - 100
    buildings[pos] += 1

    _log("طورت " + TILE_NAMES[pos] + " إلى المستوى " + str(buildings[pos]) + ".")
    _refresh()


func _rent_for(pos: int) -> int:
    var rent := TILE_RENTS[pos] * (1 + buildings[pos] * 2)
    var group_id := PROPERTY_GROUPS[pos]

    if group_id >= 0 and _owns_complete_group(owners[pos], group_id):
        rent *= 2

    return rent


func _owns_complete_group(player_id: int, group_id: int) -> bool:
    if player_id < 0:
        return false

    var found := false

    for i in range(PROPERTY_GROUPS.size()):
        if PROPERTY_GROUPS[i] == group_id:
            found = true

            if owners[i] != player_id:
                return false

    return found


func _settle_debt(player_id: int) -> void:
    if int(players[player_id].money) >= 0:
        return

    for pos in range(owners.size()):
        if owners[pos] == player_id and buildings[pos] > 0:
            var refund := buildings[pos] * 50
            buildings[pos] = 0

            players[player_id].money = int(players[player_id].money) + refund
            _log("تم بيع تطويرات " + TILE_NAMES[pos] + " لتسوية الدين.")

            if int(players[player_id].money) >= 0:
                return

    for pos in range(owners.size()):
        if owners[pos] == player_id:
            players[player_id].money = int(players[player_id].money) + int(TILE_PRICES[pos] / 2)

            owners[pos] = -1
            mortgaged[pos] = false

            _log("عاد العقار " + TILE_NAMES[pos] + " إلى البنك.")

            if int(players[player_id].money) >= 0:
                return

    if int(players[player_id].money) < 0:
        players[player_id].money = 0
        players[player_id].jailed = true

        _log(str(players[player_id].name) + " تعثر ماليًا وفقد دوره القادم.")


func _end_turn() -> void:
    if game_over or not bool(players[current_player].human):
        return

    if awaiting_purchase:
        awaiting_purchase = false
        _log("تخطيت شراء العقار.")

    if extra_turn:
        extra_turn = false
        _log("تلعب مرة أخرى بسبب الدبل!")
        _take_turn_action()
        return

    _advance_turn()


func _advance_turn() -> void:
    current_player = (current_player + 1) % players.size()

    if current_player == 0:
        turn_count += 1

    last_roll = 0
    last_doubles = false
    extra_turn = false

    if bool(players[current_player].jailed):
        players[current_player].jailed = false
        _log(str(players[current_player].name) + " فوّت دورًا بسبب السجن.")
        current_player = (current_player + 1) % players.size()

    _refresh()

    if not bool(players[current_player].human) and not game_over:
        _run_ai_turn()


func _run_ai_turn() -> void:
    await get_tree().create_timer(0.7).timeout

    if game_over or bool(players[current_player].human):
        return

    _take_turn_action()

    if awaiting_purchase:
        awaiting_purchase = false

    var pos := int(players[current_player].pos)

    if _can_build(current_player, pos) and rng.randf() < 0.35:
        _build_ai_property(current_player, pos)

    _refresh()

    await get_tree().create_timer(0.45).timeout

    if extra_turn:
        extra_turn = false
        _run_ai_turn()
    else:
        _advance_turn()


func _build_ai_property(player_id: int, pos: int) -> void:
    players[player_id].money = int(players[player_id].money) - 100
    buildings[pos] += 1

    _log(str(players[player_id].name) + " طوّر " + TILE_NAMES[pos] + ".")


func _save_game() -> void:
    var cfg := ConfigFile.new()

    cfg.set_value("game", "players", players)
    cfg.set_value("game", "owners", owners)
    cfg.set_value("game", "buildings", buildings)
    cfg.set_value("game", "mortgaged", mortgaged)
    cfg.set_value("game", "current_player", current_player)
    cfg.set_value("game", "turn_count", turn_count)
    cfg.set_value("game", "log_lines", log_lines)

    var err := cfg.save(SAVE_PATH)

    _log("تم حفظ اللعبة." if err == OK else "تعذر حفظ اللعبة.")
    _refresh()


func _load_game() -> void:
    var cfg := ConfigFile.new()

    if cfg.load(SAVE_PATH) != OK:
        _log("لا يوجد حفظ سابق.")
        _refresh()
        return

    players = cfg.get_value("game", "players", players)
    owners = cfg.get_value("game", "owners", owners)
    buildings = cfg.get_value("game", "buildings", buildings)
    mortgaged = cfg.get_value("game", "mortgaged", mortgaged)

    if mortgaged.size() != TILE_NAMES.size():
        mortgaged.resize(TILE_NAMES.size())

    current_player = int(cfg.get_value("game", "current_player", 0))
    turn_count = int(cfg.get_value("game", "turn_count", 1))
    log_lines = cfg.get_value("game", "log_lines", [])

    awaiting_purchase = false
    game_over = false

    _log("تم تحميل آخر حفظ.")
    _refresh()

    if not bool(players[current_player].human):
        _run_ai_turn()


func _confirm_new_game() -> void:
    var dialog := ConfirmationDialog.new()

    dialog.title = "بدء لعبة جديدة"
    dialog.dialog_text = "هل تريد بدء لعبة جديدة؟ سيتم استبدال التقدم الحالي."

    dialog.confirmed.connect(_restart_game)

    add_child(dialog)
    dialog.popup_centered()


func _restart_game() -> void:
    _new_game()
    _refresh()


func _show_help() -> void:
    var dialog := AcceptDialog.new()

    dialog.title = "قواعد EGYPT EMPIRE"

    dialog.dialog_text = "الهدف: اجمع العقارات وارفع إيجاراتها حتى تتفوق على المنافسين.\n\n• كل لاعب يرمي نردين ويتحرك.\n• المرور على البداية يمنح 200 جنيه.\n• اشترِ المدن عندما تقف عليها.\n• ادفع الإيجار إذا وقفت على عقار يملكه منافس.\n• طوّر عقارك من خانة موقعك مقابل 100 جنيه؛ حتى 4 مستويات.\n• امتلاك كل عقارات المجموعة يضاعف الإيجار الأساسي.\n• يمكنك رهن عقارك دون تطوير مقابل نصف سعره، ثم فك الرهن مقابل 60% من السعر. العقار المرهون لا يحصل على إيجار ولا يقبل التطوير.\n• عند رمي رقمين متساويين تحصل على دور إضافي.\n• بطاقات الفرصة والضرائب قد تزيد أو تنقص رصيدك.\n• الحفظ محلي على الهاتف ويعمل دون إنترنت.\n\nهذه نسخة تطويرية بقواعد مبسطة."

    add_child(dialog)
    dialog.popup_centered(Vector2i(560, 420))


func _log(message: String) -> void:
    log_lines.append(message)

    while log_lines.size() > 8:
        log_lines.pop_front()


func _notification(what: int) -> void:
    if what == NOTIFICATION_RESIZED and is_instance_valid(board_panel):
        board_panel.queue_redraw()
