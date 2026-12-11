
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

var current_player := 0
var last_roll := 0
var die_a := 1
var die_b := 1
var awaiting_purchase := false
var game_over := false
var rolling := false
var ai_running := false
var last_doubles := false
var extra_turn := false
var pending_rent_amount := 0
var pending_rent_owner := -1
var animation_progress := 0.0

var log_lines: Array[String] = []
var rng := RandomNumberGenerator.new()

var board_view: Control
var status_label: Label
var money_label: Label
var dice_label: Label

var roll_button: Button
var buy_button: Button
var build_button: Button
var rent_button: Button
var properties_button: Button
var end_button: Button

var sound_enabled := true
var music_enabled := true
var sound_player: AudioStreamPlayer
var animation_tween: Tween


func _ready() -> void:
    rng.randomize()
    _new_game()
    _build_interface()
    _refresh()


func _new_game() -> void:
    players = [
        {"name":"أنت","money":15000,"pos":0,"human":true,"jailed":false},
        {"name":"أحمد","money":12500,"pos":0,"human":false,"jailed":false},
        {"name":"سارة","money":13700,"pos":0,"human":false,"jailed":false},
        {"name":"محمود","money":14200,"pos":0,"human":false,"jailed":false}
    ]

    owners.clear()
    buildings.clear()
    mortgaged.clear()

    for i in range(TILE_NAMES.size()):
        owners.append(-1)
        buildings.append(0)
        mortgaged.append(false)

    current_player = 0
    last_roll = 0
    die_a = 1
    die_b = 1
    awaiting_purchase = false
    game_over = false
    rolling = false
    ai_running = false
    last_doubles = false
    extra_turn = false
    pending_rent_amount = 0
    pending_rent_owner = -1
    animation_progress = 0.0
    log_lines.clear()
    _log("أهلاً بك في إمبراطورية مصر!")


func _build_interface() -> void:
    for child in get_children():
        remove_child(child)
        child.queue_free()

    board_view = Control.new()
    board_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    board_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
    board_view.draw.connect(_draw_game)
    add_child(board_view)

    var menu := VBoxContainer.new()
    menu.anchor_left = 0.825
    menu.anchor_right = 0.985
    menu.anchor_top = 0.205
    menu.anchor_bottom = 0.91
    menu.add_theme_constant_override("separation", 10)
    add_child(menu)

    status_label = _make_label(20, GOLD)
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    menu.add_child(status_label)

    money_label = _make_label(17, CREAM)
    money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    menu.add_child(money_label)

    dice_label = _make_label(25, GOLD)
    dice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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

    var bottom := HBoxContainer.new()
    bottom.anchor_left = 0.83
    bottom.anchor_right = 0.985
    bottom.anchor_top = 0.925
    bottom.anchor_bottom = 0.99
    add_child(bottom)

    var sound_button := _make_button("🔊")
    sound_button.pressed.connect(_toggle_sound)
    bottom.add_child(sound_button)

    var music_button := _make_button("🎵")
    music_button.pressed.connect(_toggle_music)
    bottom.add_child(music_button)

    var save_button := _make_button("حفظ")
    save_button.pressed.connect(_save_game)
    bottom.add_child(save_button)

    var load_button := _make_button("تحميل")
    load_button.pressed.connect(_load_game)
    bottom.add_child(load_button)


func _make_label(font_size: int, color: Color) -> Label:
    var label := Label.new()
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    return label


func _make_button(caption: String) -> Button:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(0, 53)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", 18)

    var normal := StyleBoxFlat.new()
    normal.bg_color = Color("#173b61")
    normal.border_color = GOLD
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(14)
    normal.content_margin_left = 8
    normal.content_margin_right = 8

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


func _draw_game() -> void:
    var scale_factor := get_viewport_rect().size / DESIGN_SIZE
    board_view.draw_set_transform(Vector2.ZERO, 0.0, scale_factor)

    _draw_background()
    _draw_top_cards()
    _draw_board()
    _draw_player_pieces()
    _draw_center_scene()
    _draw_side_information()


func _draw_background() -> void:
    board_view.draw_rect(Rect2(0,0,1600,900), Color("#101827"))
    board_view.draw_rect(Rect2(0,0,1600,130), Color("#09121f"))
    board_view.draw_rect(Rect2(0,0,1600,8), GOLD)

    for i in range(45):
        var x := float((i * 173) % 1600)
        var y := float((i * 97) % 900)
        board_view.draw_circle(Vector2(x,y), 1.5, Color(1,0.77,0.35,0.35))

    board_view.draw_rect(Rect2(15,135,1265,730), Color("#172b36"))
    board_view.draw_rect(Rect2(15,135,1265,730), GOLD, false, 5)


func _draw_top_cards() -> void:
    for i in range(4):
        var x := 25.0 + i * 310.0
        var rect := Rect2(x,18,290,91)

        board_view.draw_rect(rect, Color("#101827"))
        board_view.draw_rect(rect, PLAYER_COLORS[i], false, 4)
        board_view.draw_circle(Vector2(x+45,63), 25, PLAYER_COLORS[i])

        board_view.draw_string(
            ThemeDB.fallback_font,
            Vector2(x+85,49),
            str(players[i].name),
            HORIZONTAL_ALIGNMENT_LEFT,
            175, 23, Color.WHITE
        )

        board_view.draw_string(
            ThemeDB.fallback_font,
            Vector2(x+85,80),
            _money(int(players[i].money)) + " جنيه",
            HORIZONTAL_ALIGNMENT_LEFT,
            175, 19, GOLD
        )

        if current_player == i:
            board_view.draw_rect(rect, GOLD, false, 3)


func _draw_board() -> void:
    var outer := Rect2(160,155,1080,660)
    board_view.draw_rect(outer, Color("#5b3018"))
    board_view.draw_rect(outer, GOLD, false, 7)

    board_view.draw_rect(Rect2(190,185,1020,600), Color("#e4b86f"))

    var points := _get_tile_points()
    for i in range(points.size()):
        _draw_tile(i, points[i])


func _get_tile_points() -> Array[Vector2]:
    var points: Array[Vector2] = []

    for i in range(28):
        var p := Vector2.ZERO

        if i <= 7:
            p = Vector2(205 + i * 142, 205)
        elif i <= 14:
            p = Vector2(1199, 205 + (i-7) * 78)
        elif i <= 21:
            p = Vector2(1199 - (i-14) * 142, 751)
        else:
            p = Vector2(205, 751 - (i-21) * 78)

        points.append(p)

    return points


func _draw_tile(index: int, center: Vector2) -> void:
    var rect := Rect2(center-Vector2(66,34), Vector2(132,68))
    board_view.draw_rect(rect, Color("#fff0d5"))
    board_view.draw_rect(rect, Color("#75431e"), false, 2)

    var group_color := Color("#d49a39")
    if index % 4 == 1:
        group_color = Color("#1d9bd1")
    elif index % 4 == 2:
        group_color = Color("#d94b4b")
    elif index % 4 == 3:
        group_color = Color("#289c62")

    if TILE_PRICES[index] > 0:
        board_view.draw_rect(Rect2(rect.position,Vector2(132,8)),group_color)

    board_view.draw_string(
        ThemeDB.fallback_font,
        center+Vector2(-60,5),
        TILE_NAMES[index],
        HORIZONTAL_ALIGNMENT_CENTER,
        120, 16, Color("#17202a")
    )

    if owners[index] >= 0:
        board_view.draw_circle(
            center+Vector2(0,23), 7,
            PLAYER_COLORS[owners[index]]
        )

    for b in range(buildings[index]):
        board_view.draw_rect(
            Rect2(center+Vector2(-20+b*14,-24),Vector2(9,9)),
            Color("#b52e22")
        )


func _draw_center_scene() -> void:
    board_view.draw_rect(Rect2(350,300,700,360),Color("#14515c"))
    board_view.draw_rect(Rect2(350,300,700,360),GOLD,false,5)

    board_view.draw_colored_polygon(
        PackedVector2Array([
            Vector2(370,580),Vector2(480,390),
            Vector2(610,470),Vector2(720,360),
            Vector2(840,470),Vector2(1015,570),
            Vector2(990,635),Vector2(390,635)
        ]),
        Color("#1689b5")
    )

    _draw_pyramid(Vector2(520,440),170,Color("#e5b75e"))
    _draw_pyramid(Vector2(665,460),125,Color("#d8a34e"))
    _draw_pyramid(Vector2(775,475),90,Color("#c98e42"))

    board_view.draw_rect(Rect2(820,490,100,40),Color("#d5a75b"))
    board_view.draw_circle(Vector2(865,482),22,Color("#edc477"))
    board_view.draw_rect(Rect2(845,495,42,35),Color("#c18b45"))

    board_view.draw_string(
        ThemeDB.fallback_font,Vector2(510,340),
        "EGYPT EMPIRE",HORIZONTAL_ALIGNMENT_CENTER,
        370,34,GOLD
    )

    board_view.draw_string(
        ThemeDB.fallback_font,Vector2(520,380),
        "إمبراطورية مصر",HORIZONTAL_ALIGNMENT_CENTER,
        350,27,Color.WHITE
    )


func _draw_pyramid(base: Vector2, width: float, color: Color) -> void:
    board_view.draw_colored_polygon(
        PackedVector2Array([
            base+Vector2(-width/2,0),
            base+Vector2(0,-width*0.72),
            base+Vector2(width/2,0)
        ]),
        color
    )

    board_view.draw_line(
        base+Vector2(0,-width*0.72),
        base,
        Color("#f8d58a"),3
    )


func _draw_side_information() -> void:
    board_view.draw_rect(Rect2(1295,145,285,720),Color("#0c1727"))
    board_view.draw_rect(Rect2(1295,145,285,720),GOLD,false,4)

    board_view.draw_string(
        ThemeDB.fallback_font,Vector2(1320,175),
        "إمبراطورية مصر",HORIZONTAL_ALIGNMENT_CENTER,
        230,25,GOLD
    )

# ==========================================
# PART 2 - PIECES / DICE / SOUND / EFFECTS
# ==========================================

func _draw_player_pieces() -> void:
    if players.is_empty():
        return

    var points := _get_tile_points()
    var offsets := [
        Vector2(-13,-12), Vector2(13,-12),
        Vector2(-13,12), Vector2(13,12)
    ]

    for i in range(players.size()):
        var pos_index := clampi(int(players[i].pos),0,27)
        var piece_pos := points[pos_index] + offsets[i]

        board_view.draw_circle(
            piece_pos+Vector2(3,5),14,
            Color(0,0,0,0.35)
        )

        board_view.draw_circle(
            piece_pos,13,PLAYER_COLORS[i]
        )

        board_view.draw_circle(
            piece_pos+Vector2(-4,-4),4,Color.WHITE
        )

        board_view.draw_arc(
            piece_pos,13,0.0,TAU,32,GOLD,2.0
        )


func _play_visual_effect() -> void:
    if not is_inside_tree():
        return

    if animation_tween and animation_tween.is_running():
        animation_tween.kill()

    animation_tween = create_tween()
    modulate = Color(1.12,1.07,0.92)

    animation_tween.tween_property(
        self,"modulate",Color.WHITE,0.3
    )

    if board_view:
        board_view.queue_redraw()


func _start_dice_animation() -> void:
    if rolling or game_over:
        return

    rolling = true

    if roll_button:
        roll_button.disabled = true

    _play_sound("dice")

    for i in range(12):
        die_a = rng.randi_range(1,6)
        die_b = rng.randi_range(1,6)

        dice_label.text = "🎲 %d - %d" % [die_a,die_b]

        await get_tree().create_timer(0.07).timeout

    die_a = rng.randi_range(1,6)
    die_b = rng.randi_range(1,6)
    last_roll = die_a + die_b
    last_doubles = die_a == die_b

    dice_label.text = "🎲 %d + %d = %d" % [
        die_a,die_b,last_roll
    ]

    rolling = false
    _play_visual_effect()


func _animate_player_move(player_id: int, steps: int) -> void:
    if player_id < 0 or player_id >= players.size():
        return

    for i in range(steps):
        var old_pos := int(players[player_id].pos)
        var new_pos := (old_pos+1) % TILE_NAMES.size()

        players[player_id].pos = new_pos

        if new_pos == 0:
            players[player_id].money += 200
            _log(players[player_id].name + " عبر البداية وحصل على 200 جنيه")

        if board_view:
            board_view.queue_redraw()

        _play_sound("step")
        await get_tree().create_timer(0.18).timeout

    if board_view:
        board_view.queue_redraw()


func _play_sound(sound_type: String) -> void:
    if not sound_enabled:
        return

    if sound_player == null:
        sound_player = AudioStreamPlayer.new()
        sound_player.volume_db = -8.0
        add_child(sound_player)

    var frequency := 440.0
    var duration := 0.12

    match sound_type:
        "dice":
            frequency = 280.0
            duration = 0.35
        "step":
            frequency = 180.0
            duration = 0.06
        "buy":
            frequency = 650.0
            duration = 0.2
        "rent":
            frequency = 220.0
            duration = 0.25
        "win":
            frequency = 880.0
            duration = 0.5
        "build":
            frequency = 520.0
            duration = 0.3
        "tax":
            frequency = 140.0
            duration = 0.25

    var sample_rate := 22050
    var sample_count := int(sample_rate*duration)
    var data := PackedByteArray()

    for i in range(sample_count):
        var time := float(i)/float(sample_rate)
        var envelope := 1.0-float(i)/float(sample_count)
        var sample := sin(TAU*frequency*time)
        var value := int(sample*envelope*10000.0)

        data.append(value & 0xff)
        data.append((value >> 8) & 0xff)

    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = sample_rate
    stream.stereo = false
    stream.data = data

    sound_player.stream = stream
    sound_player.play()


func _toggle_sound() -> void:
    sound_enabled = not sound_enabled

    if not sound_enabled and sound_player:
        sound_player.stop()

    _log("المؤثرات الصوتية: " + ("تشغيل" if sound_enabled else "إيقاف"))
    _refresh()


func _toggle_music() -> void:
    music_enabled = not music_enabled
    _log("الموسيقى: " + ("تشغيل" if music_enabled else "إيقاف"))
    _refresh()

# ==========================================
# PART 3 - GAMEPLAY / AI / SAVE / UI
# ==========================================

func _on_roll() -> void:
    if game_over or rolling or ai_running:
        return
    if current_player != 0:
extra_turn = last_doubles
        return
    if awaiting_purchase or pending_rent_amount > 0:
        return

    await _start_dice_animation()

    var rolled := last_roll
    await _animate_player_move(current_player,rolled)

    _resolve_tile(current_player)
    _refresh()


func _resolve_tile(player_id: int) -> void:
    var pos := int(players[player_id].pos)

    awaiting_purchase = false
    pending_rent_amount = 0
    pending_rent_owner = -1

    if TILE_PRICES[pos] > 0:
        if owners[pos] == -1:
            if player_id == 0:
                awaiting_purchase = true
                _log("يمكنك شراء " + TILE_NAMES[pos])
            else:
                _ai_buy_property(player_id,pos)

        elif owners[pos] != player_id:
            var rent := TILE_RENTS[pos] * (1 + buildings[pos])

            if mortgaged[pos]:
                rent = 0

            if player_id == 0:
                pending_rent_amount = rent
                pending_rent_owner = owners[pos]
                _log("عليك دفع إيجار " + str(rent) + " جنيه")
            else:
                _pay_rent_for_player(player_id,owners[pos],rent)

    elif TILE_NAMES[pos] == "ضريبة":
        _charge_player(player_id,150,"ضريبة")

    elif TILE_NAMES[pos] == "فرصة":
        _chance_card(player_id)

    elif TILE_NAMES[pos] == "السجن":
        if pos == 17:
            players[player_id].jailed = true
            _log(players[player_id].name + " دخل السجن!")

    elif TILE_NAMES[pos] == "استراحة":
        _log(players[player_id].name + " في استراحة")

    _check_winner()
    _refresh()


func _buy_property() -> void:
    if not awaiting_purchase or current_player != 0:
        return

    var pos := int(players[0].pos)
    var price := TILE_PRICES[pos]

    if int(players[0].money) < price:
        _log("رصيدك لا يكفي لشراء العقار")
        return

    players[0].money -= price
    owners[pos] = 0
    awaiting_purchase = false

    _play_sound("buy")
    _log("اشتريت " + TILE_NAMES[pos] + " مقابل " + str(price) + " جنيه")
    _refresh()


func _ai_buy_property(player_id: int, pos: int) -> void:
    var price := TILE_PRICES[pos]

    if int(players[player_id].money) >= price + 500:
        players[player_id].money -= price
        owners[pos] = player_id
        _log(players[player_id].name + " اشترى " + TILE_NAMES[pos])


func _build_property() -> void:
    if current_player != 0 or game_over:
        return

    var pos := int(players[0].pos)

    if owners[pos] != 0:
        _log("يجب أن تقف على عقار تملكه لتطويره")
        return

    if buildings[pos] >= 3:
        _log("وصل العقار لأقصى مستوى تطوير")
        return

    var cost := 100 + buildings[pos] * 100

    if int(players[0].money) < cost:
        _log("رصيدك لا يكفي للتطوير")
        return

    players[0].money -= cost
    buildings[pos] += 1

    _play_sound("build")
    _log("تم تطوير " + TILE_NAMES[pos])
    _refresh()


func _pay_current_rent() -> void:
    if pending_rent_amount <= 0:
        return

    var amount := pending_rent_amount
    var owner_id := pending_rent_owner

    pending_rent_amount = 0
    pending_rent_owner = -1

    _pay_rent_for_player(0,owner_id,amount)
    _refresh()


func _pay_rent_for_player(
    player_id: int,
    owner_id: int,
    amount: int
) -> void:
    if amount <= 0:
        _log("لا يوجد إيجار مستحق")
        return

    if owner_id < 0 or owner_id >= players.size():
        return

    var available := int(players[player_id].money)
    var paid := mini(available,amount)

    players[player_id].money -= paid
    players[owner_id].money += paid

    _play_sound("rent")

    if paid < amount:
        _log(players[player_id].name + " لم يستطع دفع كامل الإيجار")
        _bankrupt_player(player_id)
    else:
        _log(players[player_id].name + " دفع " + str(paid) + " جنيه إيجارًا")


func _charge_player(player_id: int, amount: int, reason: String) -> void:
    players[player_id].money -= amount
    _play_sound("tax")
    _log(players[player_id].name + " دفع " + str(amount) + " جنيه - " + reason)

    if int(players[player_id].money) < 0:
        _bankrupt_player(player_id)


func _chance_card(player_id: int) -> void:
    var card := rng.randi_range(0,3)

    match card:
        0:
            players[player_id].money += 300
            _log("بطاقة فرصة: مكافأة 300 جنيه")
        1:
            _charge_player(player_id,200,"بطاقة فرصة")
        2:
            players[player_id].money += 150
            _log("بطاقة فرصة: هدية 150 جنيه")
        3:
            _charge_player(player_id,100,"مصاريف مفاجئة")


func _bankrupt_player(player_id: int) -> void:
    _log(players[player_id].name + " خرج من المنافسة!")

    for i in range(owners.size()):
        if owners[i] == player_id:
            owners[i] = -1
            buildings[i] = 0
            mortgaged[i] = false

    players[player_id].money = 0
    players[player_id].jailed = false

    _check_winner()


func _check_winner() -> void:
    var active := 0
    var winner := -1

    for i in range(players.size()):
        if int(players[i].money) > 0:
            active += 1
            winner = i

    if active <= 1:
        game_over = true
        if winner >= 0:
            _log("الفائز هو " + players[winner].name)
            _play_sound("win")
        else:
            _log("انتهت اللعبة!")
        _refresh()


func _end_turn() -> void:
    if game_over or current_player != 0 or ai_running:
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

    current_player = (current_player + 1) % players.size()

    if int(players[current_player].money) <= 0:
        _advance_turn()
        return

    _refresh()

    if current_player != 0:
        _run_ai_turn()


func _run_ai_turn() -> void:
    if ai_running or game_over:
        return

    ai_running = true
    _refresh()

    await get_tree().create_timer(0.7).timeout

    if game_over:
        ai_running = false
        return

    await _start_dice_animation()

    var ai_id := current_player
    await _animate_player_move(ai_id,last_roll)

    _resolve_tile(ai_id)

    if pending_rent_amount > 0 and ai_id != 0:
        pending_rent_amount = 0
        pending_rent_owner = -1

    if int(players[ai_id].money) > 1000:
        _ai_try_build(ai_id)

    await get_tree().create_timer(0.6).timeout

    ai_running = false

    if game_over:
        return

    if last_doubles:
        _log(players[ai_id].name + " حصل على دور إضافي")
        _run_ai_turn()
    else:
        _advance_turn()


func _ai_try_build(player_id: int) -> void:
    var pos := int(players[player_id].pos)

    if owners[pos] == player_id and buildings[pos] < 2:
        var cost := 100 + buildings[pos] * 100

        if int(players[player_id].money) > cost + 1000:
            players[player_id].money -= cost
            buildings[pos] += 1
            _log(players[player_id].name + " طوّر عقاره")


func _show_properties() -> void:
    var lines: Array[String] = []

    for i in range(owners.size()):
        if owners[i] >= 0:
            var owner_name: String = players[owners[i]].name
            lines.append(
                TILE_NAMES[i] + " — " + owner_name
                + " — تطوير: " + str(buildings[i])
            )

    if lines.is_empty():
        lines.append("لا توجد عقارات مملوكة حتى الآن")

    var dialog := AcceptDialog.new()
    dialog.title = "العقارات المملوكة"
    dialog.dialog_text = "\n".join(lines)
    add_child(dialog)
    dialog.confirmed.connect(dialog.queue_free)
    dialog.canceled.connect(dialog.queue_free)
    dialog.popup_centered(Vector2i(600,500))


func _log(message: String) -> void:
    log_lines.append(message)

    while log_lines.size() > 8:
        log_lines.pop_front()

    print(message)


func _refresh() -> void:
    if not is_node_ready():
        return

    if status_label:
        status_label.text = "الدور: " + str(players[current_player].name)

    if money_label:
        money_label.text = "رصيدك: " + _money(int(players[0].money)) + " جنيه"

    if dice_label and not rolling:
        dice_label.text = "🎲 %d + %d = %d" % [
            die_a,die_b,last_roll
        ]

    if roll_button:
        roll_button.disabled = (
            game_over or rolling or ai_running
            or current_player != 0
            or awaiting_purchase
            or pending_rent_amount > 0
        )

    if buy_button:
        buy_button.disabled = (
            game_over or not awaiting_purchase
            or current_player != 0
        )

    if build_button:
        var pos := int(players[0].pos)
        build_button.disabled = (
            game_over or current_player != 0
            or owners[pos] != 0 or buildings[pos] >= 3
        )

    if rent_button:
        rent_button.disabled = (
            game_over or pending_rent_amount <= 0
            or current_player != 0
        )

    if end_button:
        end_button.disabled = (
            game_over or current_player != 0 or ai_running
        )

    if board_view:
        board_view.queue_redraw()


func _money(value: int) -> String:
    return "%,d" % value


func _save_game() -> void:
    var config := ConfigFile.new()

    config.set_value("game","players",players)
    config.set_value("game","owners",owners)
    config.set_value("game","buildings",buildings)
    config.set_value("game","mortgaged",mortgaged)
    config.set_value("game","current_player",current_player)

    var error := config.save(SAVE_PATH)

    if error == OK:
        _log("تم حفظ اللعبة على الجهاز")
    else:
        _log("تعذر حفظ اللعبة")


func _load_game() -> void:
    var config := ConfigFile.new()
    var error := config.load(SAVE_PATH)

    if error != OK:
        _log("لا توجد لعبة محفوظة")
        return

    var saved_players = config.get_value("game","players",[])
    var saved_owners = config.get_value("game","owners",[])
    var saved_buildings = config.get_value("game","buildings",[])
    var saved_mortgaged = config.get_value("game","mortgaged",[])

    if saved_players.size() != 4 or saved_owners.size() != 28:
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

    current_player = int(config.get_value("game","current_player",0))
    current_player = clampi(current_player,0,3)

    awaiting_purchase = false
    pending_rent_amount = 0
    pending_rent_owner = -1
    game_over = false

    _log("تم تحميل اللعبة")
    _refresh()


func _confirm_new_game() -> void:
    var dialog := ConfirmationDialog.new()
    dialog.title = "لعبة جديدة"
    dialog.dialog_text = "هل تريد بدء لعبة جديدة؟"
    add_child(dialog)

    dialog.confirmed.connect(func():
        _new_game()
        _refresh()
        dialog.queue_free()
    )

    dialog.canceled.connect(dialog.queue_free)
    dialog.popup_centered()


func _process(_delta: float) -> void:
    pass
