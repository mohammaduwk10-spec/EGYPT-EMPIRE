extends Control

const DESIGN_SIZE := Vector2(1600, 900)
const SAVE_PATH := "user://egypt_empire_save.cfg"
const GOLD := Color("#f7ce65")
const CREAM := Color("#fff0d5")
const PLAYER_COLORS := [
    Color("#1689ed"), Color("#e83f45"),
    Color("#c52cce"), Color("#16a85c")
]

const TILE_NAMES := [
    "البداية", "الإسكندرية", "ضريبة", "طنطا",
    "المنصورة", "فرصة", "بورسعيد", "الإسماعيلية",
    "استراحة", "السويس", "الأقصر", "ضريبة",
    "أسوان", "الفيوم", "فرصة", "شرم الشيخ",
    "الغردقة", "السجن", "الجيزة", "القاهرة",
    "ضريبة", "دمياط", "المنيا", "فرصة",
    "العلمين", "سوهاج", "استراحة", "مصر الجديدة"
]

const TILE_PRICES := [
    0,120,0,140,160,0,180,190,0,210,230,0,
    250,260,0,280,300,0,320,350,0,370,390,0,
    410,430,0,460
]

const TILE_RENTS := [
    0,18,0,22,25,0,28,30,0,34,38,0,
    42,45,0,50,55,0,60,68,0,72,76,0,
    82,86,0,95
]

var players: Array = []
var owners: Array[int] = []
var buildings: Array[int] = []
var mortgaged: Array[bool] = []

var current_player: int = 0
var die_a: int = 1
var die_b: int = 1
var last_roll: int = 0
var rolling: bool = false
var ai_running: bool = false
var awaiting_purchase: bool = false
var pending_rent_amount: int = 0
var pending_rent_owner: int = -1
var last_doubles: bool = false
var extra_turn: bool = false
var game_over: bool = false

var sound_enabled: bool = true
var music_enabled: bool = true
var rng := RandomNumberGenerator.new()
var sound_player: AudioStreamPlayer

var status_label: Label
var money_label: Label
var dice_label: Label
var log_label: Label
var roll_button: Button
var buy_button: Button
var build_button: Button
var rent_button: Button
var properties_button: Button
var end_button: Button


func _ready() -> void:
    rng.randomize()
    _new_game()
    _build_interface()
    _refresh()


func _new_game() -> void:
    players = [
        {"name":"أنت", "money":15000, "pos":0, "human":true, "active":true},
        {"name":"أحمد", "money":12500, "pos":0, "human":false, "active":true},
        {"name":"سارة", "money":13700, "pos":0, "human":false, "active":true},
        {"name":"محمود", "money":14200, "pos":0, "human":false, "active":true}
    ]
    owners.clear()
    buildings.clear()
    mortgaged.clear()
    for i in range(28):
        owners.append(-1)
        buildings.append(0)
        mortgaged.append(false)

    current_player = 0
    die_a = 1
    die_b = 1
    last_roll = 0
    rolling = false
    ai_running = false
    awaiting_purchase = false
    pending_rent_amount = 0
    pending_rent_owner = -1
    last_doubles = false
    extra_turn = false
    game_over = false
    _log("أهلاً بك في إمبراطورية مصر!")


func _build_interface() -> void:
    for child in get_children():
        remove_child(child)
        child.queue_free()

    var menu := VBoxContainer.new()
    menu.anchor_left = 0.82
    menu.anchor_right = 0.99
    menu.anchor_top = 0.15
    menu.anchor_bottom = 0.91
    menu.add_theme_constant_override("separation", 8)
    add_child(menu)

    status_label = _make_label(21, GOLD)
    menu.add_child(status_label)
    money_label = _make_label(18, CREAM)
    menu.add_child(money_label)
    dice_label = _make_label(25, GOLD)
    menu.add_child(dice_label)

    roll_button = _make_button("🎲 رمي النرد")
    roll_button.pressed.connect(_on_roll)
    menu.add_child(roll_button)

    buy_button = _make_button("🏠 شراء العقار")
    buy_button.pressed.connect(_buy_property)
    menu.add_child(buy_button)

    build_button = _make_button("🏗 تطوير العقار")
    build_button.pressed.connect(_build_property)
    menu.add_child(build_button)

    rent_button = _make_button("💰 دفع الإيجار")
    rent_button.pressed.connect(_pay_current_rent)
    menu.add_child(rent_button)

    properties_button = _make_button("📋 العقارات")
    properties_button.pressed.connect(_show_properties)
    menu.add_child(properties_button)

    end_button = _make_button("▶ إنهاء الدور")
    end_button.pressed.connect(_end_turn)
    menu.add_child(end_button)

    var sound_button := _make_button("🔊 المؤثرات")
    sound_button.pressed.connect(_toggle_sound)
    menu.add_child(sound_button)

    var music_button := _make_button("🎵 الموسيقى")
    music_button.pressed.connect(_toggle_music)
    menu.add_child(music_button)

    var save_button := _make_button("💾 حفظ اللعبة")
    save_button.pressed.connect(_save_game)
    menu.add_child(save_button)

    var load_button := _make_button("📂 تحميل اللعبة")
    load_button.pressed.connect(_load_game)
    menu.add_child(load_button)

    log_label = _make_label(15, CREAM)
    log_label.anchor_left = 0.02
    log_label.anchor_right = 0.79
    log_label.anchor_top = 0.90
    log_label.anchor_bottom = 0.99
    log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    add_child(log_label)


func _make_label(font_size: int, color: Color) -> Label:
    var label := Label.new()
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    return label


func _make_button(caption: String) -> Button:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(0, 45)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", 16)

    var normal := StyleBoxFlat.new()
    normal.bg_color = Color("#173b61")
    normal.border_color = GOLD
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(12)
    var hover := normal.duplicate()
    hover.bg_color = Color("#24649a")
    var pressed := normal.duplicate()
    pressed.bg_color = Color("#a66b20")

    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_color_override("font_color", Color.WHITE)
    button.add_theme_color_override("font_hover_color", GOLD)
    return button


func _draw() -> void:
    var viewport_size := get_viewport_rect().size
    var scale_factor := Vector2(
        viewport_size.x / DESIGN_SIZE.x,
        viewport_size.y / DESIGN_SIZE.y
    )
    draw_set_transform(Vector2.ZERO, 0.0, scale_factor)
    _draw_background()
    _draw_player_cards()
    _draw_board()
    _draw_pieces()
    _draw_side_panel()


func _draw_background() -> void:
    draw_rect(Rect2(0, 0, 1600, 900), Color("#101827"))
    draw_rect(Rect2(0, 0, 1600, 120), Color("#09121f"))
    draw_rect(Rect2(0, 0, 1600, 8), GOLD)
    for i in range(45):
        var x: float = float((i * 173) % 1600)
        var y: float = float((i * 97) % 900)
        draw_circle(Vector2(x, y), 1.5, Color(1, 0.77, 0.35, 0.35))
    draw_rect(Rect2(15, 130, 1265, 740), Color("#172b36"))
    draw_rect(Rect2(15, 130, 1265, 740), GOLD, false, 4)


func _draw_player_cards() -> void:
    for i in range(4):
        var x: float = 25.0 + float(i) * 310.0
        var rect := Rect2(x, 17, 290, 88)
        draw_rect(rect, Color("#101827"))
        draw_rect(rect, PLAYER_COLORS[i], false, 3)
        draw_circle(Vector2(x + 38, 61), 20, PLAYER_COLORS[i])
        draw_string(ThemeDB.fallback_font, Vector2(x + 70, 50),
            str(players[i]["name"]), HORIZONTAL_ALIGNMENT_LEFT, 190, 22, Color.WHITE)
        draw_string(ThemeDB.fallback_font, Vector2(x + 70, 81),
            str(players[i]["money"]) + " جنيه", HORIZONTAL_ALIGNMENT_LEFT, 190, 18, GOLD)
        if current_player == i:
            draw_rect(rect, GOLD, false, 4)


func _get_tile_points() -> Array[Vector2]:
    var points: Array[Vector2] = []
    for i in range(28):
        var point := Vector2.ZERO
        if i <= 7:
            point = Vector2(205 + i * 140, 205)
        elif i <= 14:
            point = Vector2(1195, 205 + (i - 7) * 82)
        elif i <= 21:
            point = Vector2(1195 - (i - 14) * 140, 779)
        else:
            point = Vector2(205, 779 - (i - 21) * 94)
        points.append(point)
    return points


func _draw_board() -> void:
    draw_rect(Rect2(160, 155, 1080, 660), Color("#5b3018"))
    draw_rect(Rect2(160, 155, 1080, 660), GOLD, false, 6)
    draw_rect(Rect2(190, 185, 1020, 600), Color("#e4b86f"))
    var points := _get_tile_points()
    for i in range(points.size()):
        _draw_tile(i, points[i])
    _draw_center_scene()


func _draw_tile(index: int, center: Vector2) -> void:
    var rect := Rect2(center - Vector2(63, 33), Vector2(126, 66))
    draw_rect(rect, Color("#fff0d5"))
    draw_rect(rect, Color("#75431e"), false, 2)
    var group_color := Color("#d49a39")
    if index % 4 == 1:
        group_color = Color("#1d9bd1")
    elif index % 4 == 2:
        group_color = Color("#d94b4b")
    elif index % 4 == 3:
        group_color = Color("#289c62")
    if TILE_PRICES[index] > 0:
        draw_rect(Rect2(rect.position, Vector2(126, 8)), group_color)
    draw_string(ThemeDB.fallback_font, center + Vector2(-59, 5),
        TILE_NAMES[index], HORIZONTAL_ALIGNMENT_CENTER, 118, 15, Color("#17202a"))
    if owners[index] >= 0:
        draw_circle(center + Vector2(0, 22), 7, PLAYER_COLORS[owners[index]])
    for b in range(buildings[index]):
        draw_rect(Rect2(center + Vector2(-20 + b * 14, -24), Vector2(9, 9)), Color("#b52e22"))


func _draw_center_scene() -> void:
    draw_rect(Rect2(350, 300, 700, 360), Color("#14515c"))
    draw_rect(Rect2(350, 300, 700, 360), GOLD, false, 5)
    draw_colored_polygon(PackedVector2Array([
        Vector2(370, 580), Vector2(480, 390), Vector2(610, 470),
        Vector2(720, 360), Vector2(840, 470), Vector2(1015, 570),
        Vector2(990, 635), Vector2(390, 635)
    ]), Color("#1689b5"))
    _draw_pyramid(Vector2(520, 440), 170, Color("#e5b75e"))
    _draw_pyramid(Vector2(665, 460), 125, Color("#d8a34e"))
    _draw_pyramid(Vector2(775, 475), 90, Color("#c98e42"))
    draw_circle(Vector2(865, 482), 22, Color("#edc477"))
    draw_rect(Rect2(845, 495, 42, 35), Color("#c18b45"))
    draw_string(ThemeDB.fallback_font, Vector2(510, 340), "EGYPT EMPIRE",
        HORIZONTAL_ALIGNMENT_CENTER, 370, 34, GOLD)
    draw_string(ThemeDB.fallback_font, Vector2(520, 380), "إمبراطورية مصر",
        HORIZONTAL_ALIGNMENT_CENTER, 350, 27, Color.WHITE)


func _draw_pyramid(base: Vector2, width: float, color: Color) -> void:
    draw_colored_polygon(PackedVector2Array([
        base + Vector2(-width / 2.0, 0),
        base + Vector2(0, -width * 0.72),
        base + Vector2(width / 2.0, 0)
    ]), color)
    draw_line(base + Vector2(0, -width * 0.72), base, Color("#f8d58a"), 3)


func _draw_pieces() -> void:
    if players.size() != 4:
        return
    var points := _get_tile_points()
    var offsets: Array[Vector2] = [
        Vector2(-13, -12), Vector2(13, -12),
        Vector2(-13, 12), Vector2(13, 12)
    ]
    for i in range(4):
        if not bool(players[i]["active"]):
            continue
        var position_index: int = clampi(int(players[i]["pos"]), 0, 27)
        var piece_position: Vector2 = points[position_index] + offsets[i]
        draw_circle(piece_position + Vector2(3, 5), 14, Color(0, 0, 0, 0.4))
        draw_circle(piece_position, 13, PLAYER_COLORS[i])
        draw_circle(piece_position + Vector2(-4, -4), 4, Color.WHITE)
        draw_arc(piece_position, 13, 0.0, TAU, 32, GOLD, 2.0)


func _draw_side_panel() -> void:
    draw_rect(Rect2(1295, 135, 290, 735), Color("#0c1727"))
    draw_rect(Rect2(1295, 135, 290, 735), GOLD, false, 4)
    draw_string(ThemeDB.fallback_font, Vector2(1320, 180), "إمبراطورية مصر",
        HORIZONTAL_ALIGNMENT_CENTER, 230, 25, GOLD)
    draw_string(ThemeDB.fallback_font, Vector2(1320, 225), "لوحة المدن المصرية",
        HORIZONTAL_ALIGNMENT_CENTER, 230, 18, CREAM)
    draw_string(ThemeDB.fallback_font, Vector2(1320, 280), "النرد",
        HORIZONTAL_ALIGNMENT_CENTER, 230, 20, GOLD)
    draw_string(ThemeDB.fallback_font, Vector2(1320, 320),
        str(die_a) + "  +  " + str(die_b) + "  =  " + str(last_roll),
        HORIZONTAL_ALIGNMENT_CENTER, 230, 23, Color.WHITE)
    draw_string(ThemeDB.fallback_font, Vector2(1320, 390), "الدور الحالي",
        HORIZONTAL_ALIGNMENT_CENTER, 230, 18, GOLD)
    draw_string(ThemeDB.fallback_font, Vector2(1320, 430),
        str(players[current_player]["name"]),
        HORIZONTAL_ALIGNMENT_CENTER, 230, 24, Color.WHITE)


func _on_roll() -> void:
    if game_over or rolling or ai_running or current_player != 0:
        return
    if awaiting_purchase or pending_rent_amount > 0:
        return
    await _start_dice_animation()
    if not is_inside_tree() or game_over:
        return
    await _animate_player_move(0, last_roll)
    if not is_inside_tree() or game_over:
        return
    _resolve_tile(0)
    extra_turn = last_doubles
    _refresh()


func _start_dice_animation() -> void:
    if rolling or game_over:
        return
    rolling = true
    _refresh()
    _play_sound("dice")
    for i in range(10):
        die_a = rng.randi_range(1, 6)
        die_b = rng.randi_range(1, 6)
        last_roll = die_a + die_b
        _refresh()
        await get_tree().create_timer(0.07).timeout
    die_a = rng.randi_range(1, 6)
    die_b = rng.randi_range(1, 6)
    last_roll = die_a + die_b
    last_doubles = die_a == die_b
    rolling = false
    _refresh()


func _animate_player_move(player_id: int, steps: int) -> void:
    if player_id < 0 or player_id >= players.size():
        return
    for step in range(steps):
        var old_position: int = int(players[player_id]["pos"])
        var new_position: int = (old_position + 1) % TILE_NAMES.size()
        players[player_id]["pos"] = new_position
        if new_position == 0:
            players[player_id]["money"] = int(players[player_id]["money"]) + 200
            _log(str(players[player_id]["name"]) + " عبر البداية وحصل على 200 جنيه")
        queue_redraw()
        _play_sound("step")
        await get_tree().create_timer(0.16).timeout


func _resolve_tile(player_id: int) -> void:
    if player_id < 0 or player_id >= players.size():
        return
    var position_index: int = int(players[player_id]["pos"])
    if position_index < 0 or position_index >= TILE_NAMES.size():
        return

    if TILE_PRICES[position_index] > 0:
        if owners[position_index] == -1:
            if player_id == 0:
                awaiting_purchase = true
                _log("العقار متاح للشراء: " + TILE_NAMES[position_index])
            else:
                _ai_buy_property(player_id, position_index)
        elif owners[position_index] != player_id:
            var owner_id: int = owners[position_index]
            var rent: int = int(TILE_RENTS[position_index]) + buildings[position_index] * 50
            if player_id == 0:
                pending_rent_amount = rent
                pending_rent_owner = owner_id
                _log("إيجار " + TILE_NAMES[position_index] + ": " + str(rent) + " جنيه")
            else:
                _pay_rent_for_player(player_id, owner_id, rent)
        _refresh()
        return

    match position_index:
        2, 11, 20:
            _charge_player(player_id, 150, "ضريبة")
        5, 14, 23:
            _chance_card(player_id)
        8, 26:
            _log(str(players[player_id]["name"]) + " في استراحة")
        17:
            _log(str(players[player_id]["name"]) + " وصل إلى خانة السجن")
        _:
            _log(str(players[player_id]["name"]) + " وصل إلى " + TILE_NAMES[position_index])
    _refresh()


func _buy_property() -> void:
    if not awaiting_purchase or current_player != 0:
        return
    var position_index: int = int(players[0]["pos"])
    var price: int = int(TILE_PRICES[position_index])
    if int(players[0]["money"]) < price:
        _log("رصيدك لا يكفي لشراء العقار")
        return
    players[0]["money"] = int(players[0]["money"]) - price
    owners[position_index] = 0
    awaiting_purchase = false
    _play_sound("buy")
    _log("اشتريت " + TILE_NAMES[position_index] + " مقابل " + str(price) + " جنيه")
    _refresh()


func _ai_buy_property(player_id: int, position_index: int) -> void:
    if player_id < 0 or player_id >= players.size():
        return
    var price: int = int(TILE_PRICES[position_index])
    if int(players[player_id]["money"]) >= price + 500:
        players[player_id]["money"] = int(players[player_id]["money"]) - price
        owners[position_index] = player_id
        _log(str(players[player_id]["name"]) + " اشترى " + TILE_NAMES[position_index])


func _build_property() -> void:
    if current_player != 0 or game_over or ai_running:
        return
    var position_index: int = int(players[0]["pos"])
    if TILE_PRICES[position_index] <= 0 or owners[position_index] != 0:
        _log("يجب أن تقف على عقار تملكه لتطويره")
        return
    if buildings[position_index] >= 3:
        _log("وصل العقار لأقصى مستوى تطوير")
        return
    var cost: int = 100 + buildings[position_index] * 100
    if int(players[0]["money"]) < cost:
        _log("رصيدك لا يكفي للتطوير")
        return
    players[0]["money"] = int(players[0]["money"]) - cost
    buildings[position_index] += 1
    _play_sound("build")
    _log("تم تطوير " + TILE_NAMES[position_index])
    _refresh()


func _pay_current_rent() -> void:
    if pending_rent_amount <= 0 or pending_rent_owner < 0:
        return
    var amount: int = pending_rent_amount
    var owner_id: int = pending_rent_owner
    pending_rent_amount = 0
    pending_rent_owner = -1
    _pay_rent_for_player(0, owner_id, amount)
    _refresh()


func _pay_rent_for_player(player_id: int, owner_id: int, amount: int) -> void:
    if player_id < 0 or player_id >= players.size():
        return
    if owner_id < 0 or owner_id >= players.size() or amount <= 0:
        return
    var available: int = maxi(0, int(players[player_id]["money"]))
    var paid: int = mini(available, amount)
    players[player_id]["money"] = int(players[player_id]["money"]) - paid
    players[owner_id]["money"] = int(players[owner_id]["money"]) + paid
    _play_sound("rent")
    if paid < amount:
        _log(str(players[player_id]["name"]) + " لم يستطع دفع كامل الإيجار")
        _bankrupt_player(player_id)
    else:
        _log(str(players[player_id]["name"]) + " دفع " + str(paid) + " جنيه إيجارًا")


func _charge_player(player_id: int, amount: int, reason: String) -> void:
    if player_id < 0 or player_id >= players.size():
        return
    players[player_id]["money"] = int(players[player_id]["money"]) - amount
    _play_sound("tax")
    _log(str(players[player_id]["name"]) + " دفع " + str(amount) + " جنيه - " + reason)
    if int(players[player_id]["money"]) < 0:
        _bankrupt_player(player_id)


func _chance_card(player_id: int) -> void:
    if player_id < 0 or player_id >= players.size():
        return
    var card: int = rng.randi_range(0, 3)
    match card:
        0:
            players[player_id]["money"] = int(players[player_id]["money"]) + 300
            _log("بطاقة فرصة: مكافأة 300 جنيه")
        1:
            _charge_player(player_id, 200, "بطاقة فرصة")
        2:
            players[player_id]["money"] = int(players[player_id]["money"]) + 150
            _log("بطاقة فرصة: هدية 150 جنيه")
        3:
            _charge_player(player_id, 100, "مصاريف مفاجئة")


func _bankrupt_player(player_id: int) -> void:
    if player_id < 0 or player_id >= players.size():
        return
    if not bool(players[player_id]["active"]):
        return
    _log(str(players[player_id]["name"]) + " خرج من المنافسة!")
    for i in range(owners.size()):
        if owners[i] == player_id:
            owners[i] = -1
            buildings[i] = 0
            mortgaged[i] = false
    players[player_id]["money"] = 0
    players[player_id]["active"] = false
    _check_winner()


func _check_winner() -> void:
    var active_count: int = 0
    var winner: int = -1
    for i in range(players.size()):
        if bool(players[i]["active"]) and int(players[i]["money"]) > 0:
            active_count += 1
            winner = i
    if active_count <= 1:
        game_over = true
        if winner >= 0:
            _log("الفائز هو " + str(players[winner]["name"]))
            _play_sound("win")
        else:
            _log("انتهت اللعبة!")
        _refresh()


func _end_turn() -> void:
    if game_over or current_player != 0 or ai_running or rolling:
        return
    if awaiting_purchase:
        awaiting_purchase = false
        _log("تركت العقار دون شراء")
    if pending_rent_amount > 0:
        _pay_current_rent()
    if extra_turn and last_doubles:
        extra_turn = false
        _log("حصلت على دور إضافي بسبب الرقم المزدوج")
        _refresh()
        return
    _advance_turn()


func _advance_turn() -> void:
    if game_over:
        return
    var attempts: int = 0
    while attempts < players.size():
        current_player = (current_player + 1) % players.size()
        attempts += 1
        if bool(players[current_player]["active"]) and int(players[current_player]["money"]) > 0:
            break
    _refresh()
    if game_over:
        return
    if current_player != 0:
        _run_ai_turn()


func _run_ai_turn() -> void:
    if ai_running or game_over:
        return
    ai_running = true
    _refresh()
    await get_tree().create_timer(0.6).timeout
    if not is_inside_tree() or game_over:
        ai_running = false
        return
    var ai_id: int = current_player
    await _start_dice_animation()
    if not is_inside_tree() or game_over:
        ai_running = false
        return
    await _animate_player_move(ai_id, last_roll)
    if not is_inside_tree() or game_over:
        ai_running = false
        return
    _resolve_tile(ai_id)
    if pending_rent_amount > 0 and ai_id != 0:
        pending_rent_amount = 0
        pending_rent_owner = -1
    if int(players[ai_id]["money"]) > 1000:
        _ai_try_build(ai_id)
    await get_tree().create_timer(0.5).timeout
    ai_running = false
    if game_over:
        return
    if last_doubles:
        _log(str(players[ai_id]["name"]) + " حصل على دور إضافي")
        current_player = ai_id
        _run_ai_turn()
    else:
        _advance_turn()
    _refresh()


func _ai_try_build(player_id: int) -> void:
    var position_index: int = int(players[player_id]["pos"])
    if owners[position_index] == player_id and buildings[position_index] < 2:
        var cost: int = 100 + buildings[position_index] * 100
        if int(players[player_id]["money"]) > cost + 1000:
            players[player_id]["money"] = int(players[player_id]["money"]) - cost
            buildings[position_index] += 1
            _log(str(players[player_id]["name"]) + " طوّر عقاره")


func _show_properties() -> void:
    var lines: Array[String] = []
    for i in range(owners.size()):
        if owners[i] >= 0:
            var owner_name: String = str(players[owners[i]]["name"])
            lines.append(TILE_NAMES[i] + " — " + owner_name + " — تطوير: " + str(buildings[i]))
    if lines.is_empty():
        lines.append("لا توجد عقارات مملوكة حتى الآن")
    var dialog := AcceptDialog.new()
    dialog.title = "العقارات المملوكة"
    dialog.dialog_text = "\n".join(lines)
    add_child(dialog)
    dialog.confirmed.connect(dialog.queue_free)
    dialog.canceled.connect(dialog.queue_free)
    dialog.popup_centered(Vector2i(600, 500))


func _toggle_sound() -> void:
    sound_enabled = not sound_enabled
    if not sound_enabled and sound_player != null:
        sound_player.stop()
    _log("المؤثرات الصوتية: " + ("تشغيل" if sound_enabled else "إيقاف"))
    _refresh()


func _toggle_music() -> void:
    music_enabled = not music_enabled
    _log("الموسيقى: " + ("تشغيل" if music_enabled else "إيقاف"))
    _log("الموسيقى الخلفية تحتاج ملفاً صوتياً مخصصاً.")
    _refresh()


func _play_sound(kind: String) -> void:
    if not sound_enabled:
        return
    if sound_player == null:
        sound_player = AudioStreamPlayer.new()
        sound_player.volume_db = -10.0
        add_child(sound_player)

    var frequency: float = 440.0
    var duration: float = 0.12
    match kind:
        "dice":
            frequency = 280.0
            duration = 0.30
        "step":
            frequency = 180.0
            duration = 0.06
        "buy":
            frequency = 650.0
            duration = 0.20
        "rent":
            frequency = 220.0
            duration = 0.20
        "win":
            frequency = 880.0
            duration = 0.50
        "build":
            frequency = 520.0
            duration = 0.25
        "tax":
            frequency = 140.0
            duration = 0.20

    var sample_rate: int = 22050
    var sample_count: int = int(sample_rate * duration)
    var data := PackedByteArray()
    for i in range(sample_count):
        var t: float = float(i) / float(sample_rate)
        var envelope: float = 1.0 - float(i) / float(sample_count)
        var sample: float = sin(TAU * frequency * t)
        var value: int = int(sample * envelope * 10000.0)
        data.append(value & 0xff)
        data.append((value >> 8) & 0xff)

    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = sample_rate
    stream.stereo = false
    stream.data = data
    sound_player.stream = stream
    sound_player.play()


func _log(message: String) -> void:
    print(message)
    if log_label != null:
        var old_text: String = log_label.text
        var entries: PackedStringArray = old_text.split("\n", false)
        entries.append(message)
        while entries.size() > 4:
            entries.remove_at(0)
        log_label.text = "\n".join(entries)


func _refresh() -> void:
    if not is_node_ready() or players.size() != 4:
        queue_redraw()
        return

    if status_label != null:
        status_label.text = "الدور: " + str(players[current_player]["name"])
    if money_label != null:
        money_label.text = "رصيدك: " + str(players[0]["money"]) + " جنيه"
    if dice_label != null:
        dice_label.text = "🎲 %d + %d = %d" % [die_a, die_b, last_roll]

    if roll_button != null:
        roll_button.disabled = game_over or rolling or ai_running or current_player != 0 or awaiting_purchase or pending_rent_amount > 0
    if buy_button != null:
        buy_button.disabled = game_over or not awaiting_purchase or current_player != 0
    if build_button != null:
        var position_index: int = int(players[0]["pos"])
        build_button.disabled = game_over or current_player != 0 or TILE_PRICES[position_index] <= 0 or owners[position_index] != 0 or buildings[position_index] >= 3
    if rent_button != null:
        rent_button.disabled = game_over or pending_rent_amount <= 0 or current_player != 0
    if end_button != null:
        end_button.disabled = game_over or current_player != 0 or ai_running or rolling

    queue_redraw()


func _save_game() -> void:
    var config := ConfigFile.new()
    config.set_value("game", "players", players)
    config.set_value("game", "owners", owners)
    config.set_value("game", "buildings", buildings)
    config.set_value("game", "mortgaged", mortgaged)
    config.set_value("game", "current_player", current_player)
    var error: Error = config.save(SAVE_PATH)
    if error == OK:
        _log("تم حفظ اللعبة على الجهاز")
    else:
        _log("تعذر حفظ اللعبة: " + str(error))


func _load_game() -> void:
    var config := ConfigFile.new()
    var error: Error = config.load(SAVE_PATH)
    if error != OK:
        _log("لا توجد لعبة محفوظة")
        return

    var saved_players: Array = config.get_value("game", "players", [])
    var saved_owners: Array = config.get_value("game", "owners", [])
    var saved_buildings: Array = config.get_value("game", "buildings", [])
    var saved_mortgaged: Array = config.get_value("game", "mortgaged", [])

    if saved_players.size() != 4 or saved_owners.size() != 28 or saved_buildings.size() != 28 or saved_mortgaged.size() != 28:
        _log("ملف الحفظ غير صالح")
        return

    players = saved_players
    owners.clear()
    buildings.clear()
    mortgaged.clear()
    for value in saved_owners:
        owners.append(int(value))
    for value in saved_buildings:
        buildings.append(int(value))
    for value in saved_mortgaged:
        mortgaged.append(bool(value))

    current_player = clampi(int(config.get_value("game", "current_player", 0)), 0, 3)
    awaiting_purchase = false
    pending_rent_amount = 0
    pending_rent_owner = -1
    rolling = false
    ai_running = false
    game_over = false
    _log("تم تحميل اللعبة")
    _refresh()


func _process(_delta: float) -> void:
    pass
