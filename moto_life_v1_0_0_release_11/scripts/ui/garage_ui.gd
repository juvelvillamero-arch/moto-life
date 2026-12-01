class_name GarageUI
extends CanvasLayer
## Interactive 3D Motorcycle Workshop, Dealership, Cloud Wallet & PHP Load,
## Friends Hub, and Authoritative Cloud/LAN Multiplayer UI for MOTO LIFE.

@export var workshop_path: NodePath

@onready var bike_option: OptionButton = %BikeOption
@onready var mc_label: Label = %MCBalanceLabel
@onready var drag_race_btn: Button = %DragRaceBtn
@onready var motocross_btn: Button = %MotocrossBtn
@onready var circuit_gp_btn: Button = %CircuitGPBtn
@onready var test_ride_btn: Button = %TestRideBtn
@onready var rev_btn: Button = %RevEngineBtn
@onready var zoom_in_btn: Button = %ZoomInBtn
@onready var zoom_out_btn: Button = %ZoomOutBtn
@onready var reset_cam_btn: Button = %ResetCamBtn

@onready var stage_full_btn: Button = %StageFullBtn
@onready var stage_partial_btn: Button = %StagePartialBtn
@onready var stage_stripped_btn: Button = %StageStrippedBtn

@onready var tab_parts_btn: Button = %TabPartsBtn
@onready var tab_paint_btn: Button = %TabPaintBtn
@onready var tab_presets_btn: Button = %TabPresetsBtn

@onready var slot_bar_row: HBoxContainer = %SlotBarRow
@onready var slot_prev_btn: Button = %SlotPrevBtn
@onready var slot_next_btn: Button = %SlotNextBtn
@onready var slot_scroll_box: HBoxContainer = %SlotButtonsBox
@onready var parts_list_box: VBoxContainer = %PartsListBox
@onready var paint_panel: VBoxContainer = %PaintPanel
@onready var presets_panel: VBoxContainer = %PresetsPanel

@onready var specs_label: RichTextLabel = %SpecsCompareText
@onready var warning_banner: PanelContainer = %WarningBanner
@onready var warning_label: Label = %WarningLabel
@onready var close_warning_btn: Button = %CloseWarningBtn

@onready var confirm_dialog: ConfirmationDialog = %PurchaseConfirmDialog
@onready var preset_name_input: LineEdit = %PresetNameInput
@onready var save_preset_btn: Button = %SavePresetBtn
@onready var preset_drag_btn: Button = %PresetDragBtn
@onready var preset_mx_btn: Button = %PresetMXBtn
@onready var preset_circuit_btn: Button = %PresetCircuitBtn
@onready var saved_presets_box: VBoxContainer = %SavedPresetsBox

@onready var primary_swatch_box: HBoxContainer = %PrimarySwatchBox
@onready var accent_swatch_box: HBoxContainer = %AccentSwatchBox
@onready var rim_swatch_box: HBoxContainer = %RimSwatchBox
@onready var livery_option: OptionButton = %LiveryOption

var _workshop: GarageWorkshop
var _selected_slot: BikePart.Slot = BikePart.Slot.EXHAUST
var _active_tab: int = 0 # 0=Parts, 1=Paint, 2=Presets
var _pending_buy_part_id: String = ""
var _pending_buy_bike_id: String = ""
var _bike_ids: Array[String] = []

# --- In-Game Dealership UI ---
var _shop_btn: Button
var _shop_dialog: AcceptDialog
var _shop_balance_lbl: Label
var _shop_grid_box: VBoxContainer
var _shop_category_filter: String = "ALL"
var _shop_cat_btns: Dictionary = {}

# --- Pre-Purchase 3D & Spec Preview UI ---
var _preview_buy_dialog: AcceptDialog
var _preview_buy_summary: RichTextLabel
var _preview_inspect_btn: Button
var _preview_cancel_btn: Button
var _preview_buy_confirm_btn: Button
var _preview_keep_on_hide: bool = false
var _showroom_preview_bar: PanelContainer
var _showroom_preview_lbl: Label
var _showroom_preview_rev_btn: Button
var _showroom_preview_buy_btn: Button
var _showroom_preview_back_btn: Button
var _preview_mode_kind: String = "" # "part" or "bike"
var _preview_mode_id: String = ""
var _preview_return_to_shop: bool = false

# --- In-Game Account, Wallet & PHP Load UI ---
var _account_btn: Button
var _account_dialog: AcceptDialog
var _account_status_lbl: Label
var _rider_tag_input: LineEdit
var _account_feedback_lbl: Label
var _rate_info_lbl: Label
var _load_method_opt: OptionButton
var _load_ref_input: LineEdit
var _load_php_input: LineEdit
var _load_preview_lbl: Label
var _load_requests_lbl: RichTextLabel
var _wallet_ledger_lbl: RichTextLabel
var _account_json_input: LineEdit

# --- In-Game Multiplayer, Match Logs & Friends Hub UI ---
var _mp_btn: Button
var _logs_quick_btn: Button
var _mp_overlay: ColorRect
var _mp_window: PanelContainer
var _mp_modal_header: PanelContainer
var _mp_size_lbl: Label
var _mp_resize_btn: Button
var _mp_cfg_panel: PanelContainer
var _mp_cloud_split: BoxContainer
var _mp_rooms_count_lbl: Label
var _mp_poll_timer: Timer
var _mp_has_custom_size: bool = false
var _mp_dragging: bool = false
var _mp_resizing: bool = false
var _mp_drag_offset: Vector2 = Vector2.ZERO
var _mp_resize_start_mouse: Vector2 = Vector2.ZERO
var _mp_resize_start_size: Vector2 = Vector2.ZERO
var _mp_tabs: TabContainer
var _mp_status_lbl: Label
var _mp_roster_lbl: RichTextLabel
var _mp_enet_roster_lbl: RichTextLabel
var _mp_rooms_box: VBoxContainer
var _mp_mode_opt: OptionButton
var _mp_dist_opt: OptionButton
var _mp_laps_opt: OptionButton
var _mp_private_chk: CheckBox
var _mp_bet_opt: OptionButton
var _mp_payout_opt: OptionButton
var _mp_pot_preview_lbl: Label
var _mp_code_input: LineEdit
var _mp_ip_input: LineEdit
var _mp_start_btn: Button
var _mp_copy_code_btn: Button
var _mp_leave_btn: Button
var _mp_enet_start_btn: Button
var _mp_enet_ready_btn: Button
var _mp_enet_host_btn: Button
var _mp_enet_join_btn: Button
var _mp_enet_ip_hint_lbl: Label
var _mp_ready_btn: Button
var _mp_ready_state: bool = false
var _mp_enet_ready_state: bool = false

var _match_logs_summary_lbl: Label
var _match_logs_box: VBoxContainer
var _match_logs_filter: String = "ALL"
var _match_logs_filter_btns: Dictionary = {}

var _friend_my_pid_lbl: Label
var _friend_search_input: LineEdit
var _friend_search_status_lbl: Label
var _friend_result_panel: PanelContainer
var _friend_result_lbl: Label
var _friend_requests_box: VBoxContainer
var _friends_list_box: VBoxContainer
var _friend_feedback_lbl: Label
var _searched_profile: Dictionary = {}

var _invite_dialog: ConfirmationDialog
var _pending_invite: Dictionary = {}

const PAINT_COLORS: Array[Color] = [
	Color(0.86, 0.14, 0.14), # Racing Red
	Color(0.11, 0.38, 0.86), # Deep Blue
	Color(0.95, 0.45, 0.08), # Sunset Orange
	Color(0.92, 0.78, 0.12), # Sunburst Yellow
	Color(0.10, 0.65, 0.38), # Emerald
	Color(0.12, 0.13, 0.16), # Matte Graphite
	Color(0.94, 0.95, 0.97), # Pearl White
	Color(0.76, 0.78, 0.82), # Brushed Silver
	Color(0.88, 0.66, 0.16), # Anodized Gold
]


func _ready() -> void:
	if not AccountManager.is_signed_in:
		get_tree().call_deferred("change_scene_to_file", "res://scenes/ui/login_screen.tscn")
		return

	_workshop = get_node_or_null(workshop_path) as GarageWorkshop

	_bike_ids = PartsCatalog.bike_order.duplicate()
	_refresh_bike_dropdown()
	bike_option.item_selected.connect(func(idx: int) -> void:
		var chosen_id: String = _bike_ids[idx]
		if GarageManager.is_bike_owned(chosen_id):
			_exit_3d_preview(false)
			GarageManager.set_active_bike(chosen_id)
		else:
			_prompt_buy_bike(chosen_id, false)
	)

	drag_race_btn.pressed.connect(func() -> void:
		_exit_3d_preview(false)
		_leave_any_online_room_for_solo()
		get_tree().change_scene_to_file("res://scenes/drag/drag_strip.tscn")
	)
	motocross_btn.pressed.connect(func() -> void:
		_exit_3d_preview(false)
		_leave_any_online_room_for_solo()
		RaceSession.active_mode = RaceSession.RaceMode.MOTOCROSS
		get_tree().change_scene_to_file("res://scenes/racing/race_track.tscn")
	)
	circuit_gp_btn.pressed.connect(func() -> void:
		_exit_3d_preview(false)
		_leave_any_online_room_for_solo()
		RaceSession.active_mode = RaceSession.RaceMode.CIRCUIT_GP
		get_tree().change_scene_to_file("res://scenes/racing/race_track.tscn")
	)
	test_ride_btn.pressed.connect(func() -> void:
		_exit_3d_preview(false)
		_leave_any_online_room_for_solo()
		get_tree().change_scene_to_file("res://scenes/main.tscn")
	)

	rev_btn.button_down.connect(func() -> void:
		if _workshop: _workshop.set_revving(true)
	)
	rev_btn.button_up.connect(func() -> void:
		if _workshop: _workshop.set_revving(false)
	)
	zoom_in_btn.pressed.connect(func() -> void:
		if _workshop: _workshop.adjust_zoom(-0.25)
	)
	zoom_out_btn.pressed.connect(func() -> void:
		if _workshop: _workshop.adjust_zoom(0.25)
	)
	reset_cam_btn.pressed.connect(func() -> void:
		if _workshop: _workshop.reset_camera_angle()
	)

	stage_full_btn.pressed.connect(func() -> void:
		_exit_3d_preview(false)
		GarageManager.apply_body_stage(GarageManager.BodyStage.FULL)
	)
	stage_partial_btn.pressed.connect(func() -> void:
		_exit_3d_preview(false)
		GarageManager.apply_body_stage(GarageManager.BodyStage.PARTIAL)
	)
	stage_stripped_btn.pressed.connect(func() -> void:
		_exit_3d_preview(false)
		GarageManager.apply_body_stage(GarageManager.BodyStage.STRIPPED)
	)

	tab_parts_btn.pressed.connect(func() -> void: _switch_tab(0))
	tab_paint_btn.pressed.connect(func() -> void: _switch_tab(1))
	tab_presets_btn.pressed.connect(func() -> void: _switch_tab(2))

	close_warning_btn.pressed.connect(func() -> void: warning_banner.visible = false)
	warning_banner.visible = false

	confirm_dialog.confirmed.connect(_on_purchase_confirmed)
	confirm_dialog.canceled.connect(func() -> void:
		_pending_buy_bike_id = ""
		_pending_buy_part_id = ""
		_refresh_bike_dropdown()
	)

	save_preset_btn.pressed.connect(func() -> void:
		GarageManager.save_build_preset(preset_name_input.text)
		preset_name_input.text = ""
	)
	preset_drag_btn.pressed.connect(func() -> void: GarageManager.apply_tuning_mode_preset("Drag"))
	preset_mx_btn.pressed.connect(func() -> void: GarageManager.apply_tuning_mode_preset("Motocross"))
	preset_circuit_btn.pressed.connect(func() -> void: GarageManager.apply_tuning_mode_preset("Circuit"))

	slot_prev_btn.pressed.connect(func() -> void: _nudge_slot_scroll(-180.0))
	slot_next_btn.pressed.connect(func() -> void: _nudge_slot_scroll(180.0))

	_build_slot_buttons()
	_build_paint_controls()
	_build_shop_controls()
	_build_purchase_preview_controls()
	_build_account_controls()
	_build_multiplayer_controls()
	_build_invite_dialog()
	_build_specs_match_logs_button()
	_apply_studio_theme()

	TouchScrollHelper.attach(slot_scroll_box.get_parent() as Control)
	TouchScrollHelper.attach(parts_list_box.get_parent() as Control)
	TouchScrollHelper.attach(saved_presets_box.get_parent() as Control)
	TouchScrollHelper.attach(specs_label)

	AccountManager.account_changed.connect(_refresh_account_ui)
	WalletManager.ledger_changed.connect(_refresh_account_ui)
	WalletManager.match_logs_changed.connect(_refresh_match_logs_ui)
	GarageManager.garage_changed.connect(_refresh_all)

	FirebaseClient.cloud_synced.connect(func(ok: bool, msg: String) -> void:
		_refresh_account_ui()
		_refresh_shop_list()
		_refresh_match_logs_ui()
		if _account_feedback_lbl and not _account_feedback_lbl.text.begins_with("Submitted"):
			_account_feedback_lbl.text = msg
			_account_feedback_lbl.modulate = Color(0.35, 0.92, 0.55) if ok else Color(0.95, 0.72, 0.30)
	)
	FirebaseClient.rate_config_updated.connect(func(_cfg: Dictionary) -> void:
		_refresh_rate_preview()
	)
	FirebaseClient.load_requests_updated.connect(func(_items: Array) -> void:
		_refresh_load_requests_ui()
	)
	FirebaseClient.friends_updated.connect(_refresh_friends_ui)
	FirebaseClient.friend_lookup_result.connect(_on_friend_lookup_result)
	FirebaseClient.action_feedback.connect(func(ok: bool, msg: String) -> void:
		if _account_feedback_lbl:
			_account_feedback_lbl.text = msg
			_account_feedback_lbl.modulate = Color(0.35, 0.92, 0.55) if ok else Color(0.96, 0.42, 0.42)
		if _friend_feedback_lbl:
			_friend_feedback_lbl.text = msg
			_friend_feedback_lbl.modulate = Color(0.35, 0.92, 0.55) if ok else Color(0.96, 0.42, 0.42)
		if not ok:
			_show_warning(msg)
	)

	NetworkManager.ensure_cloud_connected()
	if FirebaseClient.has_cloud_session():
		FirebaseClient.sync_all()

	_switch_tab(0)
	_refresh_all()
	_refresh_account_ui()
	_refresh_friends_ui()
	_refresh_match_logs_ui()


func _leave_any_online_room_for_solo() -> void:
	if NetworkManager.is_cloud_transport():
		NetworkManager.leave_cloud_room()
	elif NetworkManager.transport_mode == NetworkManager.TransportMode.ENET:
		NetworkManager.disconnect_all()
	NetworkManager.is_online_match = false


func _prompt_buy_bike(chosen_id: String, from_shop: bool = false) -> void:
	var base: Dictionary = PartsCatalog.base_bikes.get(chosen_id, {})
	var spec: MotorcycleSpec = base.get("spec") as MotorcycleSpec
	var price_mc: int = int(base.get("price_mc", 0))
	if spec == null:
		return
	_pending_buy_part_id = ""
	_pending_buy_bike_id = chosen_id
	_preview_mode_kind = "bike"
	_preview_mode_id = chosen_id
	_preview_return_to_shop = from_shop
	if from_shop and _shop_dialog and _shop_dialog.visible:
		_shop_dialog.hide()
	if _workshop:
		_workshop.preview_bike(chosen_id)
	_refresh_specs_for_bike_preview(chosen_id)
	_update_showroom_preview_bar(true)

	var current_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	var next_cfg: Dictionary = GarageManager.bike_configs.get(chosen_id, GarageManager._create_default_config(chosen_id))
	var next_spec: MotorcycleSpec = GarageManager.build_modified_spec_with_config(chosen_id, next_cfg)
	var cur_stats: Dictionary = current_spec.compute_estimated_stats() if current_spec else spec.compute_estimated_stats()
	var nxt_stats: Dictionary = next_spec.compute_estimated_stats() if next_spec else spec.compute_estimated_stats()

	var trans_txt := "CVT Automatic" if spec.transmission == MotorcycleSpec.TransmissionType.CVT_AUTOMATIC else "Manual Gearbox (%d-Speed)" % spec.manual_gear_ratios.size()
	var bal_now := GarageManager.local_mc_balance
	var bal_after := bal_now - price_mc
	var affordable := bal_now >= price_mc

	var bb := "[color=#fbbf24][b]MOTORCYCLE DEALERSHIP PREVIEW[/b][/color]\n"
	bb += "[b]%s[/b]  ·  %s  ·  %s  ·  %.0fcc\n" % [
		spec.display_name,
		MotorcycleSpec.get_category_label(int(spec.category)),
		trans_txt,
		float(nxt_stats["displacement_cc"]),
	]
	bb += "[color=#94a3b8]Includes factory stock bodywork, engine internals, wheels, and signature paint livery.[/color]\n\n"

	bb += "[color=#38bdf8][b]PERFORMANCE COMPARISON (Your Current Ride → %s)[/b][/color]\n" % spec.display_name
	bb += _fmt_stat("Displacement", cur_stats["displacement_cc"], nxt_stats["displacement_cc"], "cc", 1, true)
	bb += _fmt_stat("Horsepower", cur_stats["horsepower"], nxt_stats["horsepower"], "HP", 1, true)
	bb += _fmt_stat("Peak Torque", cur_stats["torque_nm"], nxt_stats["torque_nm"], "Nm", 1, true)
	bb += _fmt_stat("Dry Weight", cur_stats["weight_kg"], nxt_stats["weight_kg"], "kg", 1, false)
	bb += _fmt_stat("Power/Weight", cur_stats["power_to_weight"], nxt_stats["power_to_weight"], "HP/t", 1, true)
	bb += _fmt_stat("Top Speed", cur_stats["top_speed_kmh"], nxt_stats["top_speed_kmh"], "km/h", 1, true)
	var c60: String = "%.2fs" % cur_stats["zero_to_60_s"] if cur_stats["zero_to_60_s"] > 0 else "—"
	var n60: String = "%.2fs" % nxt_stats["zero_to_60_s"] if nxt_stats["zero_to_60_s"] > 0 else "—"
	bb += "0–60 km/h: %s -> [b]%s[/b]\n" % [c60, n60]
	bb += _fmt_stat("Handling", cur_stats["handling"], nxt_stats["handling"], "pts", 0, true)
	bb += _fmt_stat("Braking", cur_stats["braking"], nxt_stats["braking"], "pts", 0, true)

	bb += "\n[color=#fbbf24][b]HOW BUYING WORKS & WALLET BREAKDOWN[/b][/color]\n"
	bb += "• Current Wallet:    [b]%d MC[/b]\n" % bal_now
	bb += "• Dealership Price:  [b]-%d MC[/b]\n" % price_mc
	if affordable:
		bb += "• Balance After Buy: [color=#4ade80][b]%d MC[/b][/color]\n" % bal_after
	else:
		bb += "• Status:            [color=#f87171][b]Need %d more MC[/b][/color] (Earn from Races, Daily Bonus, or PHP Load)\n" % (price_mc - bal_now)
	bb += "• [b]Step 1:[/b] Paying deducts %d MC from your wallet and logs the purchase in your Cloud Wallet Ledger.\n" % price_mc
	bb += "• [b]Step 2:[/b] %s unlocks permanently in your Garage dropdown and Dealership list.\n" % spec.display_name
	bb += "• [b]Step 3:[/b] It becomes your active ride right away with all stock parts ready for racing or tuning.\n"
	bb += "• [b]Tip:[/b] Tap [i]Preview 3D on Turntable[/i] below to spin 360°, zoom in, and REV the engine before buying!"

	_open_purchase_preview_dialog(
		"Preview Motorcycle: %s (%d MC)" % [spec.display_name, price_mc],
		bb,
		"Confirm Buy (-%d MC)" % price_mc,
		affordable,
		true
	)


func _prompt_buy_part(part_id: String) -> void:
	var part: BikePart = PartsCatalog.get_part(part_id)
	if part == null:
		return
	var base_spec: MotorcycleSpec = GarageManager.get_base_spec()
	if base_spec == null:
		return
	var compat: Dictionary = part.check_compatibility(GarageManager.active_bike_id, int(base_spec.category))
	var is_compat: bool = bool(compat.get("ok", false))

	_pending_buy_bike_id = ""
	_pending_buy_part_id = part_id
	_preview_mode_kind = "part"
	_preview_mode_id = part_id
	_preview_return_to_shop = false

	if is_compat and _workshop:
		_workshop.preview_part(part_id)
		_refresh_specs_for_part_preview(part_id)
		_update_showroom_preview_bar(true)

	var cur_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	var prev_cfg: Dictionary = GarageManager.build_preview_config_with_part(part_id, GarageManager.active_bike_id)
	var prev_spec: MotorcycleSpec = GarageManager.build_modified_spec_with_config(GarageManager.active_bike_id, prev_cfg)
	var cur_stats: Dictionary = cur_spec.compute_estimated_stats() if cur_spec else base_spec.compute_estimated_stats()
	var nxt_stats: Dictionary = prev_spec.compute_estimated_stats() if prev_spec else cur_stats

	var bal_now := GarageManager.local_mc_balance
	var bal_after := bal_now - part.price_mc
	var affordable := bal_now >= part.price_mc
	var can_confirm := affordable and is_compat
	var sell_refund := int(round(part.price_mc * 0.5))
	var badges := _format_part_stat_badges(part)

	var bb := "[color=#fbbf24][b]WORKSHOP PART PREVIEW[/b][/color]\n"
	bb += "[b]%s[/b]  ·  Slot: %s  ·  Price: [b]%d MC[/b]\n" % [
		part.display_name,
		BikePart.get_slot_label(part.slot),
		part.price_mc,
	]
	if is_compat:
		bb += "Compatibility: [color=#4ade80][b]FITS %s ✓[/b][/color]\n" % base_spec.display_name
	else:
		bb += "Compatibility: [color=#f87171][b]DOES NOT FIT %s — %s[/b][/color]\n" % [base_spec.display_name, str(compat.get("reason", ""))]
	bb += "%s\n" % part.description
	if badges != "":
		bb += "[color=#38bdf8]Part Effects: %s[/color]\n" % badges

	bb += "\n[color=#38bdf8][b]BEFORE → AFTER DYNO PREVIEW (%s)[/b][/color]\n" % base_spec.display_name
	bb += _fmt_stat("Displacement", cur_stats["displacement_cc"], nxt_stats["displacement_cc"], "cc", 1, true)
	bb += _fmt_stat("Horsepower", cur_stats["horsepower"], nxt_stats["horsepower"], "HP", 1, true)
	bb += _fmt_stat("Peak Torque", cur_stats["torque_nm"], nxt_stats["torque_nm"], "Nm", 1, true)
	bb += _fmt_stat("Dry Weight", cur_stats["weight_kg"], nxt_stats["weight_kg"], "kg", 1, false)
	bb += _fmt_stat("Power/Weight", cur_stats["power_to_weight"], nxt_stats["power_to_weight"], "HP/t", 1, true)
	bb += _fmt_stat("Top Speed", cur_stats["top_speed_kmh"], nxt_stats["top_speed_kmh"], "km/h", 1, true)
	var c60: String = "%.2fs" % cur_stats["zero_to_60_s"] if cur_stats["zero_to_60_s"] > 0 else "—"
	var n60: String = "%.2fs" % nxt_stats["zero_to_60_s"] if nxt_stats["zero_to_60_s"] > 0 else "—"
	bb += "0–60 km/h: %s -> [b]%s[/b]\n" % [c60, n60]
	bb += _fmt_stat("Handling", cur_stats["handling"], nxt_stats["handling"], "pts", 0, true)
	bb += _fmt_stat("Braking", cur_stats["braking"], nxt_stats["braking"], "pts", 0, true)

	bb += "\n[color=#fbbf24][b]HOW BUYING WORKS & WALLET BREAKDOWN[/b][/color]\n"
	bb += "• Current Wallet:    [b]%d MC[/b]\n" % bal_now
	bb += "• Part Price:        [b]-%d MC[/b]\n" % part.price_mc
	if not is_compat:
		bb += "• Status:            [color=#f87171][b]Incompatible with current bike[/b][/color] (Switch bike first before buying)\n"
	elif affordable:
		bb += "• Balance After Buy: [color=#4ade80][b]%d MC[/b][/color]\n" % bal_after
	else:
		bb += "• Status:            [color=#f87171][b]Need %d more MC[/b][/color] (Earn from Races, Daily Bonus, or PHP Load)\n" % (part.price_mc - bal_now)
	bb += "• [b]Step 1:[/b] Paying deducts %d MC from your wallet and saves to your Cloud Ledger if signed in.\n" % part.price_mc
	bb += "• [b]Step 2:[/b] The part unlocks in your Workshop Inventory and auto-installs into your %s slot.\n" % BikePart.get_slot_label(part.slot)
	bb += "• [b]Step 3:[/b] You can transfer it across any compatible bikes anytime, or sell it later for [b]+%d MC[/b] (50%% refund).\n" % sell_refund

	var btn_label := "Incompatible" if not is_compat else (("Buy & Install (-%d MC)" % part.price_mc) if affordable else ("Need %d MC" % part.price_mc))
	_open_purchase_preview_dialog(
		"Preview Part: %s (%d MC)" % [part.display_name, part.price_mc],
		bb,
		btn_label,
		can_confirm,
		is_compat
	)


func _build_slot_buttons() -> void:
	for c in slot_scroll_box.get_children():
		c.queue_free()

	for slot_val in BikePart.Slot.values():
		var btn := Button.new()
		btn.text = BikePart.get_slot_label(slot_val)
		btn.custom_minimum_size = Vector2(122, 42)
		btn.set_meta("slot_val", slot_val)
		btn.pressed.connect(func() -> void:
			_selected_slot = slot_val
			_refresh_slot_button_styles()
			if _workshop:
				_workshop.focus_for_slot(slot_val)
			_refresh_parts_list()
		)
		slot_scroll_box.add_child(btn)
	_refresh_slot_button_styles()


func _nudge_slot_scroll(delta_px: float) -> void:
	var sc := slot_scroll_box.get_parent() as ScrollContainer
	if sc == null:
		return
	var hb := sc.get_h_scroll_bar()
	var max_x := int(maxf(0.0, hb.max_value - hb.page)) if hb else 0
	var target_x := clampi(sc.scroll_horizontal + int(round(delta_px)), 0, max_x)
	var tw := create_tween()
	tw.tween_property(sc, "scroll_horizontal", target_x, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _refresh_slot_button_styles() -> void:
	for c in slot_scroll_box.get_children():
		if c is Button:
			var b := c as Button
			var s_val: int = int(b.get_meta("slot_val", -1))
			if s_val == int(_selected_slot):
				_style_button(b, Color(0.92, 0.44, 0.10), Color(1.0, 0.72, 0.30), Color(1, 1, 1))
			else:
				_style_button(b, Color(0.13, 0.17, 0.23), Color(0.28, 0.36, 0.48), Color(0.88, 0.92, 0.98))


func _build_paint_controls() -> void:
	for box in [primary_swatch_box, accent_swatch_box, rim_swatch_box]:
		for c in box.get_children():
			c.queue_free()

	for col in PAINT_COLORS:
		primary_swatch_box.add_child(_make_color_btn(col, func(c: Color) -> void:
			_exit_3d_preview(false)
			var cfg: Dictionary = GarageManager.get_active_config()
			GarageManager.set_appearance(c, Color.html(cfg["accent_hex"]), Color.html(cfg["rim_hex"]), int(cfg["livery"]) as GarageManager.LiveryStyle)
		))
		accent_swatch_box.add_child(_make_color_btn(col, func(c: Color) -> void:
			_exit_3d_preview(false)
			var cfg: Dictionary = GarageManager.get_active_config()
			GarageManager.set_appearance(Color.html(cfg["primary_hex"]), c, Color.html(cfg["rim_hex"]), int(cfg["livery"]) as GarageManager.LiveryStyle)
		))
		rim_swatch_box.add_child(_make_color_btn(col, func(c: Color) -> void:
			_exit_3d_preview(false)
			var cfg: Dictionary = GarageManager.get_active_config()
			GarageManager.set_appearance(Color.html(cfg["primary_hex"]), Color.html(cfg["accent_hex"]), c, int(cfg["livery"]) as GarageManager.LiveryStyle)
		))

	livery_option.clear()
	livery_option.add_item("Solid Factory Paint", 0)
	livery_option.add_item("Center Racing Stripe", 1)
	livery_option.add_item("Two-Tone Split Fairing", 2)
	livery_option.add_item("Drag Number Plate", 3)
	livery_option.item_selected.connect(func(idx: int) -> void:
		_exit_3d_preview(false)
		var cfg: Dictionary = GarageManager.get_active_config()
		GarageManager.set_appearance(Color.html(cfg["primary_hex"]), Color.html(cfg["accent_hex"]), Color.html(cfg["rim_hex"]), idx as GarageManager.LiveryStyle)
	)


func _make_color_btn(col: Color, on_pick: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(40, 36)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.85, 0.88, 0.92, 0.4)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.pressed.connect(func() -> void: on_pick.call(col))
	return b


func _switch_tab(idx: int) -> void:
	_active_tab = idx
	parts_list_box.get_parent().visible = (idx == 0)
	if slot_bar_row:
		slot_bar_row.visible = (idx == 0)
	else:
		slot_scroll_box.get_parent().visible = (idx == 0)
	paint_panel.visible = (idx == 1)
	presets_panel.visible = (idx == 2)


func _refresh_bike_dropdown() -> void:
	if _bike_ids.is_empty():
		return
	bike_option.clear()
	for i in range(_bike_ids.size()):
		var b_id: String = _bike_ids[i]
		var base: Dictionary = PartsCatalog.base_bikes.get(b_id, {})
		var spec: MotorcycleSpec = base.get("spec") as MotorcycleSpec
		if spec == null:
			continue
		var price_mc: int = int(base.get("price_mc", 0))
		if GarageManager.is_bike_owned(b_id):
			bike_option.add_item("%s (%s)" % [spec.display_name, MotorcycleSpec.get_category_label(int(spec.category))], i)
		else:
			bike_option.add_item("[BUY %d MC] %s (%s)" % [price_mc, spec.display_name, MotorcycleSpec.get_category_label(int(spec.category))], i)
	bike_option.selected = max(0, _bike_ids.find(GarageManager.active_bike_id))


func _refresh_all() -> void:
	mc_label.text = "%d MC" % GarageManager.local_mc_balance
	_refresh_bike_dropdown()
	var cfg: Dictionary = GarageManager.get_active_config()
	livery_option.selected = int(cfg.get("livery", 0))
	_refresh_specs_comparison()
	_refresh_parts_list()
	_refresh_saved_presets()
	_refresh_shop_list()


func _refresh_specs_comparison() -> void:
	var stock_spec: MotorcycleSpec = GarageManager.get_base_spec()
	var mod_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	if stock_spec == null or mod_spec == null:
		return
	var s: Dictionary = stock_spec.compute_estimated_stats()
	var m: Dictionary = mod_spec.compute_estimated_stats()

	var text: String = "[b]%s[/b] (%s)\n" % [stock_spec.display_name, MotorcycleSpec.get_category_label(int(stock_spec.category))]
	text += _fmt_stat("Displacement", s["displacement_cc"], m["displacement_cc"], "cc", 1, true)
	text += _fmt_stat("Power", s["horsepower"], m["horsepower"], "HP", 1, true)
	text += _fmt_stat("Torque", s["torque_nm"], m["torque_nm"], "Nm", 1, true)
	text += _fmt_stat("Dry Weight", s["weight_kg"], m["weight_kg"], "kg", 1, false)
	text += _fmt_stat("Power/Weight", s["power_to_weight"], m["power_to_weight"], "HP/t", 1, true)
	text += _fmt_stat("Top Speed", s["top_speed_kmh"], m["top_speed_kmh"], "km/h", 1, true)
	var s60: String = "%.2fs" % s["zero_to_60_s"] if s["zero_to_60_s"] > 0 else "—"
	var m60: String = "%.2fs" % m["zero_to_60_s"] if m["zero_to_60_s"] > 0 else "—"
	text += "0–60 km/h: %s -> [b]%s[/b]\n" % [s60, m60]
	text += _fmt_stat("Handling", s["handling"], m["handling"], "pts", 0, true)
	text += _fmt_stat("Braking", s["braking"], m["braking"], "pts", 0, true)
	specs_label.text = text


func _fmt_stat(label: String, stock_val: float, mod_val: float, unit: String, dec: int, higher_is_better: bool) -> String:
	var fmt: String = "%%.%df" % dec
	var s_str: String = fmt % stock_val
	var m_str: String = fmt % mod_val
	var diff: float = mod_val - stock_val
	if absf(diff) < 0.05:
		return "%s: %s %s\n" % [label, m_str, unit]
	var good: bool = (diff > 0.0) if higher_is_better else (diff < 0.0)
	var col: String = "#4ade80" if good else "#f87171"
	var sign_str: String = "+" if diff > 0.0 else ""
	var d_str: String = (fmt % diff)
	return "%s: %s -> [b]%s %s[/b] [color=%s](%s%s)[/color]\n" % [label, s_str, m_str, unit, col, sign_str, d_str]


func _refresh_parts_list() -> void:
	for c in parts_list_box.get_children():
		c.queue_free()

	var equipped_id: String = GarageManager.get_equipped_part_id(_selected_slot)
	var base_spec: MotorcycleSpec = GarageManager.get_base_spec()
	var slot_parts: Array = PartsCatalog.get_parts_for_slot(_selected_slot)

	if equipped_id != "":
		var eq_part: BikePart = PartsCatalog.get_part(equipped_id)
		if eq_part and eq_part.removable:
			var remove_row := HBoxContainer.new()
			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.text = "Currently Installed: %s" % eq_part.display_name
			remove_row.add_child(lbl)
			var rem_btn := Button.new()
			rem_btn.text = "Remove Part"
			rem_btn.custom_minimum_size = Vector2(124, 38)
			rem_btn.pressed.connect(func() -> void:
				var res: Dictionary = GarageManager.remove_part(_selected_slot)
				if not res["ok"]:
					_show_warning(res["reason"])
			)
			remove_row.add_child(rem_btn)
			parts_list_box.add_child(remove_row)
	else:
		var empty_lbl := Label.new()
		empty_lbl.text = "Slot Status: Removed (Weight reduced)"
		empty_lbl.modulate = Color(0.98, 0.72, 0.32)
		parts_list_box.add_child(empty_lbl)

	for p_var in slot_parts:
		var part: BikePart = p_var as BikePart
		var compat: Dictionary = part.check_compatibility(GarageManager.active_bike_id, int(base_spec.category))
		var is_owned: bool = GarageManager.is_part_owned(part.part_id)
		var is_equipped: bool = (equipped_id == part.part_id)
		var other_bike: String = GarageManager.is_part_equipped_on_other_bike(part.part_id)

		var panel := PanelContainer.new()
		var card_border := Color(0.22, 0.78, 0.45, 0.85) if is_equipped else (Color(0.24, 0.62, 0.96, 0.75) if is_owned else (Color(0.88, 0.28, 0.28, 0.65) if not compat["ok"] else Color(0.28, 0.34, 0.44, 0.85)))
		var card_bg := Color(0.08, 0.14, 0.12, 0.95) if is_equipped else Color(0.09, 0.11, 0.15, 0.95)
		_style_panel(panel, card_bg, card_border, 10, 12, 10)
		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 5)
		panel.add_child(vbox)

		var top := HBoxContainer.new()
		var title := Label.new()
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.text = part.display_name
		title.add_theme_font_size_override("font_size", 15)
		title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
		top.add_child(title)

		var status_lbl := Label.new()
		status_lbl.add_theme_font_size_override("font_size", 13)
		if is_equipped:
			status_lbl.text = "INSTALLED ✓"
			status_lbl.modulate = Color(0.35, 0.95, 0.55)
		elif not compat["ok"]:
			status_lbl.text = "INCOMPATIBLE"
			status_lbl.modulate = Color(0.96, 0.38, 0.38)
		elif is_owned:
			status_lbl.text = "OWNED" if other_bike == "" else ("ON %s" % other_bike.to_upper())
			status_lbl.modulate = Color(0.45, 0.82, 1.0)
		else:
			status_lbl.text = "%d MC" % part.price_mc
			status_lbl.modulate = Color(0.98, 0.72, 0.22)
		top.add_child(status_lbl)
		vbox.add_child(top)

		var desc := Label.new()
		var stat_badges := _format_part_stat_badges(part)
		desc.text = part.description if stat_badges == "" else ("%s\n%s" % [part.description, stat_badges])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)
		desc.modulate = Color(0.76, 0.84, 0.92)
		vbox.add_child(desc)

		var actions := HBoxContainer.new()
		actions.alignment = BoxContainer.ALIGNMENT_END
		actions.add_theme_constant_override("separation", 6)

		var part_id_copy: String = part.part_id
		if compat["ok"] and not is_equipped:
			var btn_prev := Button.new()
			btn_prev.text = "Preview 3D"
			btn_prev.custom_minimum_size = Vector2(98, 36)
			_style_button(btn_prev, Color(0.10, 0.28, 0.42), Color(0.24, 0.72, 0.96))
			btn_prev.pressed.connect(func() -> void:
				_start_3d_preview("part", part_id_copy, false)
			)
			actions.add_child(btn_prev)

		if is_equipped:
			if part.removable:
				var btn_rem := Button.new()
				btn_rem.text = "Remove"
				btn_rem.custom_minimum_size = Vector2(98, 36)
				_style_button(btn_rem, Color(0.24, 0.14, 0.16), Color(0.78, 0.30, 0.32))
				btn_rem.pressed.connect(func() -> void:
					_exit_3d_preview(false)
					GarageManager.remove_part(_selected_slot)
				)
				actions.add_child(btn_rem)
		elif is_owned:
			var btn_inst := Button.new()
			btn_inst.text = "Transfer & Install" if other_bike != "" else "Install"
			btn_inst.custom_minimum_size = Vector2(128, 36)
			_style_button(btn_inst, Color(0.12, 0.34, 0.56), Color(0.28, 0.68, 0.98))
			btn_inst.pressed.connect(func() -> void:
				_exit_3d_preview(false)
				var res: Dictionary = GarageManager.equip_part(part_id_copy)
				if not res["ok"]:
					_show_warning(res["reason"])
			)
			actions.add_child(btn_inst)

			if not part.is_stock:
				var btn_sell := Button.new()
				btn_sell.text = "Sell (+%d MC)" % int(round(part.price_mc * 0.5))
				btn_sell.custom_minimum_size = Vector2(124, 36)
				_style_button(btn_sell, Color(0.20, 0.22, 0.28), Color(0.45, 0.52, 0.62))
				btn_sell.pressed.connect(func() -> void:
					_exit_3d_preview(false)
					GarageManager.sell_part(part_id_copy)
				)
				actions.add_child(btn_sell)
		else:
			var btn_buy := Button.new()
			btn_buy.text = "Buy (%d MC)" % part.price_mc
			btn_buy.custom_minimum_size = Vector2(134, 36)
			_style_button(btn_buy, Color(0.56, 0.26, 0.08), Color(0.98, 0.54, 0.14))
			btn_buy.pressed.connect(func() -> void:
				_prompt_buy_part(part_id_copy)
			)
			actions.add_child(btn_buy)

		vbox.add_child(actions)
		parts_list_box.add_child(panel)


func _on_purchase_confirmed() -> void:
	_preview_keep_on_hide = false
	_showroom_preview_bar.visible = false
	_preview_mode_kind = ""
	_preview_mode_id = ""
	_preview_return_to_shop = false
	if _pending_buy_bike_id != "":
		var b_res: Dictionary = GarageManager.buy_bike(_pending_buy_bike_id)
		_pending_buy_bike_id = ""
		if _workshop:
			_workshop.clear_preview()
		if not b_res["ok"]:
			_show_warning(b_res["reason"])
		_refresh_bike_dropdown()
		_refresh_shop_list()
		_refresh_specs_comparison()
		return
	if _pending_buy_part_id == "":
		if _workshop:
			_workshop.clear_preview()
		return
	var bought_part_id := _pending_buy_part_id
	_pending_buy_part_id = ""
	var res: Dictionary = GarageManager.buy_part(bought_part_id)
	if res["ok"]:
		var eq_res: Dictionary = GarageManager.equip_part(bought_part_id)
		if not eq_res["ok"]:
			_show_warning(eq_res["reason"])
	else:
		_show_warning(res["reason"])
	if _workshop:
		_workshop.clear_preview()
	_refresh_specs_comparison()


func _refresh_saved_presets() -> void:
	for c in saved_presets_box.get_children():
		c.queue_free()

	var cfg: Dictionary = GarageManager.get_active_config()
	var presets: Dictionary = cfg.get("saved_presets", {})
	for p_name in presets.keys():
		var p_key: String = str(p_name)
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = p_key
		row.add_child(lbl)

		var btn := Button.new()
		btn.text = "Load Build"
		btn.custom_minimum_size = Vector2(110, 38)
		btn.pressed.connect(func() -> void:
			GarageManager.load_build_preset(p_key)
		)
		row.add_child(btn)
		saved_presets_box.add_child(row)


func _show_warning(msg: String) -> void:
	warning_label.text = msg
	warning_banner.visible = true


# ==============================================================================
# IN-GAME DEALERSHIP SHOWROOM DIALOG (Visual Cards + Category Filters + Stat Bars)
# ==============================================================================
func _build_shop_controls() -> void:
	var top_bar: Node = mc_label.get_parent()
	_shop_btn = Button.new()
	_shop_btn.name = "ShopBtn"
	_shop_btn.text = "Dealership"
	_shop_btn.custom_minimum_size = Vector2(104, 44)
	_shop_btn.pressed.connect(func() -> void:
		_exit_3d_preview(false)
		_refresh_shop_list()
		var vp := get_viewport().get_visible_rect().size
		_shop_dialog.size = Vector2i(mini(840, int(vp.x * 0.94)), mini(580, int(vp.y * 0.92)))
		_shop_dialog.popup_centered()
	)
	top_bar.add_child(_shop_btn)
	top_bar.move_child(_shop_btn, mc_label.get_index())

	_shop_dialog = AcceptDialog.new()
	_shop_dialog.title = "MOTO LIFE Dealership Showroom (%d Motorcycles)" % _bike_ids.size()
	_shop_dialog.size = Vector2i(820, 560)
	_shop_dialog.ok_button_text = "Close"

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_shop_dialog.add_child(vbox)

	var header_panel := PanelContainer.new()
	_style_panel(header_panel, Color(0.08, 0.11, 0.16, 0.98), Color(0.95, 0.56, 0.14, 0.75), 10, 12, 8)
	vbox.add_child(header_panel)

	var hdr_v := VBoxContainer.new()
	hdr_v.add_theme_constant_override("separation", 4)
	header_panel.add_child(hdr_v)

	_shop_balance_lbl = Label.new()
	_shop_balance_lbl.modulate = Color(0.99, 0.78, 0.25)
	_shop_balance_lbl.add_theme_font_size_override("font_size", 15)
	hdr_v.add_child(_shop_balance_lbl)

	var hint := Label.new()
	hint.text = "Filter by class & compare Horsepower, Top Speed, and Handling before buying with your MOTO CASH."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(0.74, 0.82, 0.92)
	hdr_v.add_child(hint)

	# Category filter row
	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 6)
	vbox.add_child(cat_row)

	var cats := [
		{"id": "ALL", "label": "All Bikes"},
		{"id": "SCOOTER", "label": "Scooters"},
		{"id": "UNDERBONE", "label": "Underbones"},
		{"id": "COMMUTER", "label": "Commuters"},
		{"id": "MOTOCROSS", "label": "Motocross"},
		{"id": "SPORT", "label": "Sportbikes"},
	]
	_shop_cat_btns.clear()
	for c_def in cats:
		var cid: String = str(c_def["id"])
		var b := Button.new()
		b.text = str(c_def["label"])
		b.custom_minimum_size = Vector2(0, 34)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			_shop_category_filter = cid
			_refresh_shop_list()
		)
		cat_row.add_child(b)
		_shop_cat_btns[cid] = b

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 360)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	TouchScrollHelper.attach(scroll)

	_shop_grid_box = VBoxContainer.new()
	_shop_grid_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_grid_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_shop_grid_box)

	add_child(_shop_dialog)


func _matches_shop_category(cat: int) -> bool:
	if _shop_category_filter == "ALL":
		return true
	if _shop_category_filter == "SCOOTER":
		return cat == MotorcycleSpec.Category.AUTOMATIC_SCOOTER or cat == MotorcycleSpec.Category.MAXI_SCOOTER
	if _shop_category_filter == "UNDERBONE":
		return cat == MotorcycleSpec.Category.UNDERBONE
	if _shop_category_filter == "COMMUTER":
		return cat == MotorcycleSpec.Category.COMMUTER
	if _shop_category_filter == "MOTOCROSS":
		return cat == MotorcycleSpec.Category.MOTOCROSS
	if _shop_category_filter == "SPORT":
		return cat == MotorcycleSpec.Category.SPORT_SMALL
	return true


func _add_shop_stat_bar(parent: HBoxContainer, label_txt: String, val: float, max_val: float, bar_col: Color) -> void:
	var col_v := VBoxContainer.new()
	col_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_v.add_theme_constant_override("separation", 2)
	var lbl := Label.new()
	lbl.text = label_txt
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.modulate = Color(0.78, 0.85, 0.94)
	col_v.add_child(lbl)

	var pb := ProgressBar.new()
	pb.max_value = max_val
	pb.value = clampf(val, 0.0, max_val)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 8)
	pb.add_theme_stylebox_override("background", _sb(Color(0.14, 0.17, 0.22), Color(0.22, 0.27, 0.34), 1, 4, 0, 0))
	pb.add_theme_stylebox_override("fill", _sb(bar_col, bar_col, 0, 4, 0, 0))
	col_v.add_child(pb)
	parent.add_child(col_v)


func _refresh_shop_list() -> void:
	if _shop_grid_box == null:
		return
	if _shop_dialog:
		_shop_dialog.title = "MOTO LIFE Dealership Showroom (%d Motorcycles)" % _bike_ids.size()
	if _shop_balance_lbl:
		_shop_balance_lbl.text = "Wallet: %d MOTO CASH   ·   Garage Ride: %s   ·   Owned: %d / %d" % [
			GarageManager.local_mc_balance,
			GarageManager.get_base_spec().display_name if GarageManager.get_base_spec() else GarageManager.active_bike_id,
			GarageManager.owned_bikes.size(),
			_bike_ids.size(),
		]
	for cid in _shop_cat_btns.keys():
		var cb: Button = _shop_cat_btns[cid]
		if str(cid) == _shop_category_filter:
			_style_button(cb, Color(0.92, 0.44, 0.10), Color(1.0, 0.68, 0.28), Color(1, 1, 1))
		else:
			_style_button(cb, Color(0.13, 0.16, 0.22), Color(0.28, 0.35, 0.46), Color(0.82, 0.88, 0.96))

	for c in _shop_grid_box.get_children():
		c.queue_free()

	for b_id in _bike_ids:
		var base: Dictionary = PartsCatalog.base_bikes.get(b_id, {})
		var spec: MotorcycleSpec = base.get("spec") as MotorcycleSpec
		if spec == null:
			continue
		if not _matches_shop_category(int(spec.category)):
			continue
		var price_mc: int = int(base.get("price_mc", 0))
		var stats: Dictionary = spec.compute_estimated_stats()
		var owned: bool = GarageManager.is_bike_owned(b_id)
		var is_active: bool = (GarageManager.active_bike_id == b_id)
		var swatch_col: Color = base.get("default_color", Color(0.86, 0.14, 0.14))

		var panel := PanelContainer.new()
		var border_col := Color(0.24, 0.84, 0.48) if is_active else (Color(0.24, 0.64, 0.96) if owned else Color(0.28, 0.34, 0.44))
		var bg_col := Color(0.08, 0.14, 0.12, 0.96) if is_active else Color(0.09, 0.11, 0.16, 0.96)
		_style_panel(panel, bg_col, border_col, 10, 12, 10)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		panel.add_child(hbox)

		# Factory Livery Color Swatch Strip
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(10, 58)
		swatch.color = swatch_col
		hbox.add_child(swatch)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 5)
		hbox.add_child(info_v)

		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 8)
		info_v.add_child(top_row)

		var name_lbl := Label.new()
		name_lbl.text = spec.display_name
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
		top_row.add_child(name_lbl)

		var cat_lbl := Label.new()
		var trans_txt := "CVT Auto" if spec.transmission == MotorcycleSpec.TransmissionType.CVT_AUTOMATIC else "Manual"
		cat_lbl.text = "%s · %s · %.0fcc" % [MotorcycleSpec.get_category_label(int(spec.category)), trans_txt, float(stats["displacement_cc"])]
		cat_lbl.add_theme_font_size_override("font_size", 12)
		cat_lbl.modulate = Color(0.55, 0.82, 0.98)
		top_row.add_child(cat_lbl)

		var bars_row := HBoxContainer.new()
		bars_row.add_theme_constant_override("separation", 12)
		info_v.add_child(bars_row)

		var hp_v: float = float(stats["horsepower"])
		var spd_v: float = float(stats["top_speed_kmh"])
		var wt_v: float = float(stats["weight_kg"])
		var z60_v: float = float(stats["zero_to_60_s"])
		_add_shop_stat_bar(bars_row, "Power: %.1f HP" % hp_v, hp_v, 125.0, Color(0.96, 0.48, 0.16))
		_add_shop_stat_bar(bars_row, "Top: %.0f km/h" % spd_v, spd_v, 265.0, Color(0.24, 0.78, 0.98))
		_add_shop_stat_bar(bars_row, "0-60: %.2fs · %.0fkg" % [z60_v, wt_v], clampf(210.0 - wt_v, 20.0, 120.0), 120.0, Color(0.32, 0.88, 0.56))

		var btn_col := VBoxContainer.new()
		btn_col.add_theme_constant_override("separation", 6)
		hbox.add_child(btn_col)

		var bid_copy: String = b_id
		var prev_btn := Button.new()
		prev_btn.text = "Preview 3D"
		prev_btn.custom_minimum_size = Vector2(156, 32)
		_style_button(prev_btn, Color(0.10, 0.28, 0.42), Color(0.24, 0.72, 0.96))
		prev_btn.pressed.connect(func() -> void:
			_shop_dialog.hide()
			_start_3d_preview("bike", bid_copy, true)
		)
		btn_col.add_child(prev_btn)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(156, 38)
		if is_active:
			btn.text = "RIDING NOW ✓"
			btn.disabled = true
			_style_button(btn, Color(0.14, 0.34, 0.22), Color(0.28, 0.86, 0.48))
		elif owned:
			btn.text = "Select & Ride"
			_style_button(btn, Color(0.14, 0.34, 0.58), Color(0.30, 0.70, 0.98))
			btn.pressed.connect(func() -> void:
				_exit_3d_preview(false)
				GarageManager.set_active_bike(bid_copy)
				_refresh_shop_list()
			)
		else:
			btn.text = "Preview & Buy (%d)" % price_mc
			_style_button(btn, Color(0.62, 0.28, 0.08), Color(0.98, 0.56, 0.14))
			btn.pressed.connect(func() -> void:
				_prompt_buy_bike(bid_copy, true)
			)
		btn_col.add_child(btn)
		_shop_grid_box.add_child(panel)


# ==============================================================================
# PRE-PURCHASE 3D TURNTABLE & SPEC + "HOW BUYING WORKS" PREVIEW CONTROLS
# ==============================================================================
func _build_purchase_preview_controls() -> void:
	var root_ctrl := get_node_or_null("RootControl")
	if root_ctrl == null:
		root_ctrl = warning_banner.get_parent()

	_showroom_preview_bar = PanelContainer.new()
	_showroom_preview_bar.name = "ShowroomPreviewBar"
	_showroom_preview_bar.visible = false
	_showroom_preview_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_showroom_preview_bar.offset_left = -305.0
	_showroom_preview_bar.offset_top = 72.0
	_showroom_preview_bar.offset_right = 305.0
	_showroom_preview_bar.offset_bottom = 128.0
	_style_panel(_showroom_preview_bar, Color(0.06, 0.09, 0.14, 0.96), Color(0.98, 0.62, 0.16), 10, 12, 8)
	root_ctrl.add_child(_showroom_preview_bar)

	var bar_h := HBoxContainer.new()
	bar_h.add_theme_constant_override("separation", 8)
	_showroom_preview_bar.add_child(bar_h)

	_showroom_preview_lbl = Label.new()
	_showroom_preview_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_showroom_preview_lbl.add_theme_font_size_override("font_size", 13)
	_showroom_preview_lbl.add_theme_color_override("font_color", Color(0.99, 0.82, 0.36))
	_showroom_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bar_h.add_child(_showroom_preview_lbl)

	_showroom_preview_rev_btn = Button.new()
	_showroom_preview_rev_btn.text = "REV"
	_showroom_preview_rev_btn.custom_minimum_size = Vector2(64, 36)
	_style_button(_showroom_preview_rev_btn, Color(0.48, 0.16, 0.12), Color(0.94, 0.34, 0.22))
	_showroom_preview_rev_btn.button_down.connect(func() -> void:
		if _workshop:
			_workshop.set_revving(true)
	)
	_showroom_preview_rev_btn.button_up.connect(func() -> void:
		if _workshop:
			_workshop.set_revving(false)
	)
	bar_h.add_child(_showroom_preview_rev_btn)

	_showroom_preview_buy_btn = Button.new()
	_showroom_preview_buy_btn.text = "Details & Buy"
	_showroom_preview_buy_btn.custom_minimum_size = Vector2(132, 36)
	_style_button(_showroom_preview_buy_btn, Color(0.62, 0.28, 0.08), Color(0.98, 0.56, 0.14))
	_showroom_preview_buy_btn.pressed.connect(func() -> void:
		if _preview_mode_kind == "bike" and _preview_mode_id != "":
			if GarageManager.is_bike_owned(_preview_mode_id):
				var bid := _preview_mode_id
				_exit_3d_preview(false)
				GarageManager.set_active_bike(bid)
			else:
				_prompt_buy_bike(_preview_mode_id, _preview_return_to_shop)
		elif _preview_mode_kind == "part" and _preview_mode_id != "":
			if GarageManager.is_part_owned(_preview_mode_id):
				var pid := _preview_mode_id
				_exit_3d_preview(false)
				var res: Dictionary = GarageManager.equip_part(pid)
				if not res["ok"]:
					_show_warning(res["reason"])
			else:
				_prompt_buy_part(_preview_mode_id)
	)
	bar_h.add_child(_showroom_preview_buy_btn)

	_showroom_preview_back_btn = Button.new()
	_showroom_preview_back_btn.text = "Exit Preview"
	_showroom_preview_back_btn.custom_minimum_size = Vector2(116, 36)
	_style_button(_showroom_preview_back_btn, Color(0.16, 0.20, 0.28), Color(0.36, 0.46, 0.62))
	_showroom_preview_back_btn.pressed.connect(func() -> void:
		var reopen_shop := _preview_return_to_shop
		_exit_3d_preview(reopen_shop)
	)
	bar_h.add_child(_showroom_preview_back_btn)

	_preview_buy_dialog = AcceptDialog.new()
	_preview_buy_dialog.name = "PurchasePreviewDialog"
	_preview_buy_dialog.title = "Item Purchase Preview"
	_preview_buy_dialog.size = Vector2i(700, 560)
	_preview_buy_dialog.ok_button_text = "Confirm Buy"

	var dlg_v := VBoxContainer.new()
	dlg_v.add_theme_constant_override("separation", 10)
	_preview_buy_dialog.add_child(dlg_v)

	var summary_panel := PanelContainer.new()
	summary_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_panel(summary_panel, Color(0.06, 0.08, 0.13, 0.98), Color(0.24, 0.36, 0.54), 10, 14, 12)
	dlg_v.add_child(summary_panel)

	_preview_buy_summary = RichTextLabel.new()
	_preview_buy_summary.bbcode_enabled = true
	_preview_buy_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_buy_summary.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_buy_summary.custom_minimum_size = Vector2(620, 390)
	_preview_buy_summary.scroll_following = false
	summary_panel.add_child(_preview_buy_summary)
	TouchScrollHelper.attach(_preview_buy_summary)

	_preview_buy_confirm_btn = _preview_buy_dialog.get_ok_button()
	_preview_inspect_btn = _preview_buy_dialog.add_button("Preview 3D on Turntable", false, "inspect_3d")
	_preview_cancel_btn = _preview_buy_dialog.add_cancel_button("Cancel")

	_preview_buy_dialog.confirmed.connect(_on_purchase_confirmed)
	_preview_buy_dialog.canceled.connect(_on_purchase_preview_canceled)
	_preview_buy_dialog.close_requested.connect(_on_purchase_preview_canceled)
	_preview_buy_dialog.custom_action.connect(func(action: StringName) -> void:
		if action == &"inspect_3d":
			_preview_keep_on_hide = true
			_preview_buy_dialog.hide()
			if _preview_mode_kind == "bike" and _preview_mode_id != "":
				_start_3d_preview("bike", _preview_mode_id, _preview_return_to_shop)
			elif _preview_mode_kind == "part" and _preview_mode_id != "":
				_start_3d_preview("part", _preview_mode_id, false)
	)
	add_child(_preview_buy_dialog)


func _open_purchase_preview_dialog(title_txt: String, bbcode_txt: String, confirm_txt: String, can_confirm: bool, allow_3d_btn: bool) -> void:
	if _preview_buy_dialog == null:
		return
	_preview_keep_on_hide = false
	_preview_buy_dialog.title = title_txt
	_preview_buy_summary.text = bbcode_txt
	_preview_buy_summary.scroll_to_line(0)
	if _preview_buy_confirm_btn:
		_preview_buy_confirm_btn.text = confirm_txt
		_preview_buy_confirm_btn.disabled = not can_confirm
		if can_confirm:
			_style_button(_preview_buy_confirm_btn, Color(0.62, 0.28, 0.08), Color(0.98, 0.56, 0.14))
		else:
			_style_button(_preview_buy_confirm_btn, Color(0.14, 0.16, 0.20), Color(0.32, 0.36, 0.42))
	if _preview_inspect_btn:
		_preview_inspect_btn.visible = allow_3d_btn
		_style_button(_preview_inspect_btn, Color(0.10, 0.30, 0.45), Color(0.26, 0.72, 0.98))
	if _preview_cancel_btn:
		_style_button(_preview_cancel_btn, Color(0.16, 0.19, 0.25), Color(0.34, 0.42, 0.54))
	var vp := get_viewport().get_visible_rect().size
	_preview_buy_dialog.size = Vector2i(mini(720, int(vp.x * 0.94)), mini(580, int(vp.y * 0.92)))
	_preview_buy_dialog.popup_centered()


func _on_purchase_preview_canceled() -> void:
	if _preview_keep_on_hide:
		_preview_keep_on_hide = false
		return
	var reopen_shop := _preview_return_to_shop
	_pending_buy_bike_id = ""
	_pending_buy_part_id = ""
	_exit_3d_preview(reopen_shop)


func _start_3d_preview(kind: String, item_id: String, from_shop: bool) -> void:
	_preview_mode_kind = kind
	_preview_mode_id = item_id
	_preview_return_to_shop = from_shop
	if kind == "part":
		if _workshop:
			_workshop.preview_part(item_id)
		_refresh_specs_for_part_preview(item_id)
	elif kind == "bike":
		if _workshop:
			_workshop.preview_bike(item_id)
		_refresh_specs_for_bike_preview(item_id)
	_update_showroom_preview_bar(true)


func _update_showroom_preview_bar(visible_flag: bool) -> void:
	if _showroom_preview_bar == null:
		return
	_showroom_preview_bar.visible = visible_flag
	if not visible_flag:
		return
	if _preview_mode_kind == "bike" and _preview_mode_id != "":
		var base: Dictionary = PartsCatalog.base_bikes.get(_preview_mode_id, {})
		var spec: MotorcycleSpec = base.get("spec") as MotorcycleSpec
		var price_mc: int = int(base.get("price_mc", 0))
		var b_name := spec.display_name if spec else _preview_mode_id
		if GarageManager.is_bike_owned(_preview_mode_id):
			_showroom_preview_lbl.text = "3D SHOWROOM PREVIEW: %s (OWNED) — Drag to spin 360°" % b_name
			_showroom_preview_buy_btn.text = "Select & Ride"
		else:
			_showroom_preview_lbl.text = "3D SHOWROOM PREVIEW: %s (%d MC) — Drag to spin 360°" % [b_name, price_mc]
			_showroom_preview_buy_btn.text = "Details & Buy"
		_showroom_preview_back_btn.text = "Back to Shop" if _preview_return_to_shop else "Exit Preview"
	elif _preview_mode_kind == "part" and _preview_mode_id != "":
		var part: BikePart = PartsCatalog.get_part(_preview_mode_id)
		var p_name := part.display_name if part else _preview_mode_id
		var p_price := part.price_mc if part else 0
		if GarageManager.is_part_owned(_preview_mode_id):
			_showroom_preview_lbl.text = "3D PART PREVIEW: %s (OWNED) — Drag to inspect" % p_name
			_showroom_preview_buy_btn.text = "Install Now"
		else:
			_showroom_preview_lbl.text = "3D PART PREVIEW: %s (%d MC) — Drag to inspect" % [p_name, p_price]
			_showroom_preview_buy_btn.text = "Details & Buy"
		_showroom_preview_back_btn.text = "Exit Preview"


func _exit_3d_preview(reopen_shop: bool) -> void:
	_preview_mode_kind = ""
	_preview_mode_id = ""
	_preview_return_to_shop = false
	if _showroom_preview_bar:
		_showroom_preview_bar.visible = false
	if _workshop:
		_workshop.clear_preview()
	_refresh_bike_dropdown()
	_refresh_specs_comparison()
	if reopen_shop and _shop_dialog:
		_refresh_shop_list()
		var vp := get_viewport().get_visible_rect().size
		_shop_dialog.size = Vector2i(mini(840, int(vp.x * 0.94)), mini(580, int(vp.y * 0.92)))
		_shop_dialog.popup_centered()


func _refresh_specs_for_part_preview(part_id: String) -> void:
	var part: BikePart = PartsCatalog.get_part(part_id)
	var cur_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	var prev_cfg: Dictionary = GarageManager.build_preview_config_with_part(part_id, GarageManager.active_bike_id)
	var prev_spec: MotorcycleSpec = GarageManager.build_modified_spec_with_config(GarageManager.active_bike_id, prev_cfg)
	if cur_spec == null or prev_spec == null:
		return
	var s: Dictionary = cur_spec.compute_estimated_stats()
	var m: Dictionary = prev_spec.compute_estimated_stats()
	var text: String = "[color=#fbbf24][b]PREVIEW: +%s[/b][/color]\n" % (part.display_name if part else part_id)
	text += _fmt_stat("Displacement", s["displacement_cc"], m["displacement_cc"], "cc", 1, true)
	text += _fmt_stat("Power", s["horsepower"], m["horsepower"], "HP", 1, true)
	text += _fmt_stat("Torque", s["torque_nm"], m["torque_nm"], "Nm", 1, true)
	text += _fmt_stat("Dry Weight", s["weight_kg"], m["weight_kg"], "kg", 1, false)
	text += _fmt_stat("Power/Weight", s["power_to_weight"], m["power_to_weight"], "HP/t", 1, true)
	text += _fmt_stat("Top Speed", s["top_speed_kmh"], m["top_speed_kmh"], "km/h", 1, true)
	var s60: String = "%.2fs" % s["zero_to_60_s"] if s["zero_to_60_s"] > 0 else "—"
	var m60: String = "%.2fs" % m["zero_to_60_s"] if m["zero_to_60_s"] > 0 else "—"
	text += "0–60 km/h: %s -> [b]%s[/b]\n" % [s60, m60]
	text += _fmt_stat("Handling", s["handling"], m["handling"], "pts", 0, true)
	text += _fmt_stat("Braking", s["braking"], m["braking"], "pts", 0, true)
	specs_label.text = text


func _refresh_specs_for_bike_preview(bike_id: String) -> void:
	var base: Dictionary = PartsCatalog.base_bikes.get(bike_id, {})
	var base_spec: MotorcycleSpec = base.get("spec") as MotorcycleSpec
	var cur_spec: MotorcycleSpec = GarageManager.build_modified_spec()
	var prev_cfg: Dictionary = GarageManager.bike_configs.get(bike_id, GarageManager._create_default_config(bike_id))
	var prev_spec: MotorcycleSpec = GarageManager.build_modified_spec_with_config(bike_id, prev_cfg)
	if base_spec == null or cur_spec == null or prev_spec == null:
		return
	var s: Dictionary = cur_spec.compute_estimated_stats()
	var m: Dictionary = prev_spec.compute_estimated_stats()
	var text: String = "[color=#fbbf24][b]SHOWROOM: %s[/b][/color] (%s)\n" % [base_spec.display_name, MotorcycleSpec.get_category_label(int(base_spec.category))]
	text += _fmt_stat("Displacement", s["displacement_cc"], m["displacement_cc"], "cc", 1, true)
	text += _fmt_stat("Power", s["horsepower"], m["horsepower"], "HP", 1, true)
	text += _fmt_stat("Torque", s["torque_nm"], m["torque_nm"], "Nm", 1, true)
	text += _fmt_stat("Dry Weight", s["weight_kg"], m["weight_kg"], "kg", 1, false)
	text += _fmt_stat("Power/Weight", s["power_to_weight"], m["power_to_weight"], "HP/t", 1, true)
	text += _fmt_stat("Top Speed", s["top_speed_kmh"], m["top_speed_kmh"], "km/h", 1, true)
	var s60: String = "%.2fs" % s["zero_to_60_s"] if s["zero_to_60_s"] > 0 else "—"
	var m60: String = "%.2fs" % m["zero_to_60_s"] if m["zero_to_60_s"] > 0 else "—"
	text += "0–60 km/h: %s -> [b]%s[/b]\n" % [s60, m60]
	text += _fmt_stat("Handling", s["handling"], m["handling"], "pts", 0, true)
	text += _fmt_stat("Braking", s["braking"], m["braking"], "pts", 0, true)
	specs_label.text = text


# ==============================================================================
# IN-GAME WALLET, PHP LOAD REQUESTS & RIDER ACCOUNT DIALOG
# ==============================================================================
func _build_account_controls() -> void:
	var top_bar: Node = mc_label.get_parent()
	_account_btn = Button.new()
	_account_btn.name = "AccountBtn"
	_account_btn.custom_minimum_size = Vector2(128, 44)
	_account_btn.pressed.connect(func() -> void:
		_refresh_account_ui()
		if FirebaseClient.has_cloud_session():
			FirebaseClient.sync_all()
		var vp := get_viewport().get_visible_rect().size
		_account_dialog.size = Vector2i(mini(680, int(vp.x * 0.94)), mini(620, int(vp.y * 0.92)))
		_account_dialog.popup_centered()
	)
	top_bar.add_child(_account_btn)
	top_bar.move_child(_account_btn, mc_label.get_index())

	_account_dialog = AcceptDialog.new()
	_account_dialog.title = "MOTO LIFE Wallet, PHP Load & Rider Account"
	_account_dialog.size = Vector2i(680, 620)
	_account_dialog.ok_button_text = "Close"

	var acc_scroll := ScrollContainer.new()
	acc_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acc_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	acc_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_account_dialog.add_child(acc_scroll)
	TouchScrollHelper.attach(acc_scroll)

	var root_v := VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 8)
	acc_scroll.add_child(root_v)

	_account_status_lbl = Label.new()
	_account_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_v.add_child(_account_status_lbl)

	# Rider tag & Cloud actions bar
	var top_actions := HBoxContainer.new()
	top_actions.add_theme_constant_override("separation", 6)
	root_v.add_child(top_actions)

	_rider_tag_input = LineEdit.new()
	_rider_tag_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rider_tag_input.placeholder_text = "Rider Callsign (3-24 chars)"
	top_actions.add_child(_rider_tag_input)

	var save_tag_btn := Button.new()
	save_tag_btn.text = "Save Tag"
	save_tag_btn.pressed.connect(func() -> void:
		FirebaseClient.update_public_profile(_rider_tag_input.text, GarageManager.active_bike_id)
	)
	top_actions.add_child(save_tag_btn)

	var daily_btn := Button.new()
	daily_btn.text = "+2,500 MC Daily Bonus"
	daily_btn.pressed.connect(func() -> void:
		FirebaseClient.claim_daily_bonus()
	)
	top_actions.add_child(daily_btn)

	var sync_btn := Button.new()
	sync_btn.text = "Sync Cloud"
	sync_btn.pressed.connect(func() -> void:
		if not FirebaseClient.has_cloud_session():
			_account_feedback_lbl.text = "Offline Mode: Click 'Connect Cloud' first to link your Google Cloud tokens."
			_account_feedback_lbl.modulate = Color(0.98, 0.72, 0.30)
			return
		FirebaseClient.sync_all()
	)
	top_actions.add_child(sync_btn)

	var connect_cloud_btn := Button.new()
	connect_cloud_btn.name = "ConnectCloudBtn"
	connect_cloud_btn.text = "Connect Cloud"
	connect_cloud_btn.modulate = Color(1.0, 0.65, 0.25)
	connect_cloud_btn.pressed.connect(func() -> void:
		_account_dialog.hide()
		get_tree().change_scene_to_file("res://scenes/ui/login_screen.tscn")
	)
	top_actions.add_child(connect_cloud_btn)

	var logout_btn := Button.new()
	logout_btn.text = "Sign Out"
	logout_btn.pressed.connect(func() -> void:
		AccountManager.sign_out_to_guest()
		_account_dialog.hide()
		get_tree().change_scene_to_file("res://scenes/ui/login_screen.tscn")
	)
	top_actions.add_child(logout_btn)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.custom_minimum_size = Vector2(0, 390)
	root_v.add_child(tabs)

	# --- TAB 1: PHP Load Request ---
	var load_tab := VBoxContainer.new()
	load_tab.name = "PHP Load MC"
	load_tab.add_theme_constant_override("separation", 8)
	tabs.add_child(load_tab)

	_rate_info_lbl = Label.new()
	_rate_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rate_info_lbl.modulate = Color(0.55, 0.88, 0.68)
	load_tab.add_child(_rate_info_lbl)

	var form_row := HBoxContainer.new()
	form_row.add_theme_constant_override("separation", 6)
	load_tab.add_child(form_row)

	_load_method_opt = OptionButton.new()
	_load_method_opt.add_item("GCASH", 0)
	_load_method_opt.add_item("MAYA", 1)
	_load_method_opt.add_item("BANK_TRANSFER", 2)
	form_row.add_child(_load_method_opt)

	_load_ref_input = LineEdit.new()
	_load_ref_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_load_ref_input.placeholder_text = "Payment Reference # (4-48 chars)"
	form_row.add_child(_load_ref_input)

	_load_php_input = LineEdit.new()
	_load_php_input.custom_minimum_size = Vector2(110, 0)
	_load_php_input.text = "100"
	_load_php_input.placeholder_text = "PHP"
	_load_php_input.text_changed.connect(func(_t: String) -> void: _refresh_rate_preview())
	form_row.add_child(_load_php_input)

	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 6)
	load_tab.add_child(preset_row)
	for amt in [50, 100, 300, 500, 1000]:
		var amt_i: int = amt
		var pbtn := Button.new()
		pbtn.text = "%d PHP" % amt_i
		pbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pbtn.pressed.connect(func() -> void:
			_load_php_input.text = str(amt_i)
			_refresh_rate_preview()
		)
		preset_row.add_child(pbtn)

	var submit_row := HBoxContainer.new()
	submit_row.add_theme_constant_override("separation", 8)
	load_tab.add_child(submit_row)

	_load_preview_lbl = Label.new()
	_load_preview_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_load_preview_lbl.modulate = Color(0.98, 0.72, 0.25)
	submit_row.add_child(_load_preview_lbl)

	var submit_load_btn := Button.new()
	submit_load_btn.text = "Submit Load Request"
	submit_load_btn.custom_minimum_size = Vector2(180, 38)
	submit_load_btn.pressed.connect(func() -> void:
		var method_txt := _load_method_opt.get_item_text(_load_method_opt.selected)
		var php_val := int(_load_php_input.text.strip_edges())
		FirebaseClient.submit_load_request(method_txt, _load_ref_input.text, php_val)
	)
	submit_row.add_child(submit_load_btn)

	var req_hdr := Label.new()
	req_hdr.text = "My PHP Load Requests (Admin Approval Status)"
	req_hdr.modulate = Color(0.78, 0.84, 0.94)
	load_tab.add_child(req_hdr)

	_load_requests_lbl = RichTextLabel.new()
	_load_requests_lbl.bbcode_enabled = true
	_load_requests_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_load_requests_lbl.custom_minimum_size = Vector2(0, 160)
	load_tab.add_child(_load_requests_lbl)
	TouchScrollHelper.attach(_load_requests_lbl)

	# --- TAB 2: Ledger ---
	var ledger_tab := VBoxContainer.new()
	ledger_tab.name = "MC Ledger"
	ledger_tab.add_theme_constant_override("separation", 6)
	tabs.add_child(ledger_tab)

	_wallet_ledger_lbl = RichTextLabel.new()
	_wallet_ledger_lbl.bbcode_enabled = true
	_wallet_ledger_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wallet_ledger_lbl.custom_minimum_size = Vector2(0, 320)
	ledger_tab.add_child(_wallet_ledger_lbl)
	TouchScrollHelper.attach(_wallet_ledger_lbl)

	# --- TAB 3: Offline JSON Fallback ---
	var backup_tab := VBoxContainer.new()
	backup_tab.name = "Offline Sync"
	backup_tab.add_theme_constant_override("separation", 8)
	tabs.add_child(backup_tab)

	var hint := Label.new()
	hint.text = "Optional offline backup: Export your garage JSON to clipboard or import a manual Rider Account JSON."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate = Color(0.75, 0.80, 0.88)
	backup_tab.add_child(hint)

	_account_json_input = LineEdit.new()
	_account_json_input.placeholder_text = "Paste manual Account Sync JSON..."
	backup_tab.add_child(_account_json_input)

	var backup_row := HBoxContainer.new()
	backup_row.add_theme_constant_override("separation", 8)
	backup_tab.add_child(backup_row)

	var link_btn := Button.new()
	link_btn.text = "Import JSON"
	link_btn.pressed.connect(func() -> void:
		var res: Dictionary = AccountManager.link_from_web_json(_account_json_input.text)
		_account_feedback_lbl.text = str(res["reason"])
		_account_feedback_lbl.modulate = Color(0.35, 0.92, 0.55) if res["ok"] else Color(0.95, 0.4, 0.4)
		if res["ok"]:
			_account_json_input.text = ""
	)
	backup_row.add_child(link_btn)

	var copy_btn := Button.new()
	copy_btn.text = "Copy Garage JSON Backup"
	copy_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(AccountManager.build_sync_export_json())
		_account_feedback_lbl.text = "Copied local Garage & Ledger JSON to clipboard."
		_account_feedback_lbl.modulate = Color(0.55, 0.82, 1.0)
	)
	backup_row.add_child(copy_btn)

	_account_feedback_lbl = Label.new()
	_account_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_v.add_child(_account_feedback_lbl)

	add_child(_account_dialog)
	_refresh_rate_preview()
	_refresh_load_requests_ui()


func _refresh_rate_preview() -> void:
	var cfg := FirebaseClient.active_rate_config
	var rate := int(cfg.get("phpToMcRate", 100))
	var min_p := int(cfg.get("minLoadPhp", 50))
	var max_p := int(cfg.get("maxLoadPhp", 5000))
	if _rate_info_lbl:
		_rate_info_lbl.text = "Published Rate: 1 PHP = %d MC  (Min %d PHP · Max %d PHP · %s)" % [
			rate, min_p, max_p, str(cfg.get("activeVersionId", "rate_v1"))
		]
	if _load_preview_lbl and _load_php_input:
		var php_val := maxi(0, int(_load_php_input.text.strip_edges()))
		_load_preview_lbl.text = "Preview: %d PHP -> %d MOTO CASH" % [php_val, php_val * rate]


func _refresh_load_requests_ui() -> void:
	if _load_requests_lbl == null:
		return
	if FirebaseClient.my_load_requests.is_empty():
		_load_requests_lbl.text = "[color=#94a3b8]No PHP Load requests submitted yet.[/color]"
		return
	var out := ""
	for req in FirebaseClient.my_load_requests:
		var st := str(req.get("status", "PENDING"))
		var col := "#fbbf24"
		if st == "APPROVED":
			col = "#4ade80"
		elif st == "REJECTED":
			col = "#f87171"
		var note := str(req.get("reviewNote", ""))
		var note_part := (" · Note: %s" % note) if note != "" else ""
		out += "[color=%s][%s][/color] %s · %d PHP -> %d MC (Ref: %s)%s\n" % [
			col,
			st,
			str(req.get("paymentMethod", "GCASH")),
			int(req.get("phpAmount", 0)),
			int(req.get("expectedMcAmount", 0)),
			str(req.get("referenceNumber", "")),
			note_part,
		]
	_load_requests_lbl.text = out


func _refresh_account_ui() -> void:
	if _account_btn == null:
		return
	if AccountManager.is_signed_in:
		_account_btn.text = "%s" % AccountManager.rider_tag
	else:
		_account_btn.text = "SIGN IN"
	if _rider_tag_input and _rider_tag_input.text == "":
		_rider_tag_input.text = AccountManager.rider_tag
	if _friend_my_pid_lbl:
		_friend_my_pid_lbl.text = "Your Player ID: %s  (%s)" % [AccountManager.player_id, AccountManager.rider_tag]
	if _account_status_lbl:
		var has_cloud := FirebaseClient.has_cloud_session()
		var cloud_str := "Cloud Active" if has_cloud else "Offline Mode (Click 'Connect Cloud' to link Google)"
		_account_status_lbl.text = "Player ID: %s  |  %s  |  Balance: %d MC  |  %s" % [
			AccountManager.player_id,
			AccountManager.email if AccountManager.email != "" else "Google Account",
			GarageManager.local_mc_balance,
			cloud_str
		]
	var ccb := _account_dialog.find_child("ConnectCloudBtn", true, false) as Button
	if ccb:
		ccb.visible = not FirebaseClient.has_cloud_session()
	if _wallet_ledger_lbl:
		var lines := ""
		if not FirebaseClient.cloud_ledger.is_empty():
			lines += "[b]Cloud Firestore Ledger[/b]\n"
			for tx in FirebaseClient.cloud_ledger:
				var amt: int = int(tx.get("amount", 0))
				var sign_s: String = "+" if amt > 0 else ""
				var col: String = "#4ade80" if amt > 0 else "#f87171"
				lines += "[color=%s]%s%d MC[/color]  %s  [color=#94a3b8](%d -> %d MC · %s)[/color]\n" % [
					col, sign_s, amt, str(tx.get("description", "Activity")),
					int(tx.get("balanceBefore", 0)), int(tx.get("balanceAfter", 0)), str(tx.get("txType", ""))
				]
		var pending := WalletManager.get_pending_offline_transactions()
		if not pending.is_empty():
			lines += "\n[b]Local Queued / Recent Transactions[/b]\n"
			for tx in pending:
				var amt2: int = int(tx.get("amount", 0))
				var sign2: String = "+" if amt2 > 0 else ""
				var col2: String = "#4ade80" if amt2 > 0 else "#f87171"
				lines += "[color=%s]%s%d MC[/color]  %s  [color=#fbbf24](LOCAL)[/color]\n" % [
					col2, sign2, amt2, str(tx.get("description", "Activity"))
				]
		elif FirebaseClient.cloud_ledger.is_empty():
			var recent := WalletManager.get_recent_transactions(10)
			if recent.is_empty():
				lines = "[color=#94a3b8]No workshop or race MC transactions recorded yet.[/color]"
			else:
				for tx in recent:
					var amt3: int = int(tx.get("amount", 0))
					var sign3: String = "+" if amt3 > 0 else ""
					var col3: String = "#4ade80" if amt3 > 0 else "#f87171"
					lines += "[color=%s]%s%d MC[/color]  %s  [color=#94a3b8](%d -> %d MC)[/color]\n" % [
						col3, sign3, amt3, str(tx.get("description", "Activity")),
						int(tx.get("balanceBefore", 0)), int(tx.get("balanceAfter", 0))
					]
		_wallet_ledger_lbl.text = lines


# ==============================================================================
# IN-GAME MULTIPLAYER & ADD FRIENDS HUB DIALOG
# ==============================================================================
func _build_multiplayer_controls() -> void:
	var top_bar: Node = mc_label.get_parent()
	_mp_btn = Button.new()
	_mp_btn.name = "MultiplayerBtn"
	_mp_btn.text = "Online & Friends"
	_mp_btn.custom_minimum_size = Vector2(132, 44)
	_mp_btn.pressed.connect(func() -> void:
		if NetworkManager.transport_mode != NetworkManager.TransportMode.ENET:
			NetworkManager.ensure_cloud_connected()
		if FirebaseClient.has_cloud_session():
			FirebaseClient.refresh_friends()
		_open_mp_modal(-1)
	)
	top_bar.add_child(_mp_btn)
	top_bar.move_child(_mp_btn, _account_btn.get_index())

	# Viewport-clamped, mouse+touch resizable modal overlay (prevents bottom cutoff on laptop & mobile)
	_mp_overlay = ColorRect.new()
	_mp_overlay.name = "MultiplayerOverlay"
	_mp_overlay.visible = false
	_mp_overlay.color = Color(0.02, 0.03, 0.06, 0.72)
	_mp_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_mp_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_mp_overlay)

	_mp_window = PanelContainer.new()
	_mp_window.name = "MultiplayerWindow"
	_mp_window.clip_contents = true
	_mp_window.mouse_filter = Control.MOUSE_FILTER_STOP
	_mp_overlay.add_child(_mp_window)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	_mp_window.add_child(vbox)

	# --- DRAGGABLE TOP HEADER BAR (Always pinned on-screen with Size Presets + Close) ---
	_mp_modal_header = PanelContainer.new()
	_mp_modal_header.mouse_filter = Control.MOUSE_FILTER_STOP
	_mp_modal_header.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_style_panel(_mp_modal_header, Color(0.10, 0.14, 0.21, 0.98), Color(0.28, 0.56, 0.90, 0.75), 8, 10, 6)
	_mp_modal_header.gui_input.connect(_on_mp_header_gui_input)
	vbox.add_child(_mp_modal_header)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 6)
	_mp_modal_header.add_child(hdr_row)

	var title_lbl := Label.new()
	title_lbl.text = "MOTO LIFE Multiplayer Hub  (Drag bar to move)"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.clip_text = true
	title_lbl.add_theme_font_size_override("font_size", 14)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	hdr_row.add_child(title_lbl)

	var btn_compact := Button.new()
	btn_compact.text = "Compact"
	btn_compact.custom_minimum_size = Vector2(72, 28)
	_style_button(btn_compact, Color(0.14, 0.20, 0.28), Color(0.32, 0.44, 0.58))
	btn_compact.pressed.connect(func() -> void: _apply_mp_preset("COMPACT"))
	hdr_row.add_child(btn_compact)

	var btn_fit := Button.new()
	btn_fit.text = "Fit"
	btn_fit.custom_minimum_size = Vector2(48, 28)
	_style_button(btn_fit, Color(0.14, 0.26, 0.40), Color(0.30, 0.60, 0.88))
	btn_fit.pressed.connect(func() -> void: _apply_mp_preset("FIT"))
	hdr_row.add_child(btn_fit)

	var btn_max := Button.new()
	btn_max.text = "Max"
	btn_max.custom_minimum_size = Vector2(52, 28)
	_style_button(btn_max, Color(0.14, 0.20, 0.28), Color(0.32, 0.44, 0.58))
	btn_max.pressed.connect(func() -> void: _apply_mp_preset("MAX"))
	hdr_row.add_child(btn_max)

	var btn_close_top := Button.new()
	btn_close_top.text = "✕ Close"
	btn_close_top.custom_minimum_size = Vector2(76, 28)
	_style_button(btn_close_top, Color(0.38, 0.14, 0.16), Color(0.88, 0.32, 0.34))
	btn_close_top.pressed.connect(_close_mp_modal)
	hdr_row.add_child(btn_close_top)

	var status_card := PanelContainer.new()
	_style_panel(status_card, Color(0.08, 0.11, 0.16, 0.98), Color(0.24, 0.52, 0.86, 0.70), 8, 10, 5)
	vbox.add_child(status_card)

	_mp_status_lbl = Label.new()
	_mp_status_lbl.text = "Ready to Host or Join LAN / Cloud Race"
	_mp_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mp_status_lbl.add_theme_font_size_override("font_size", 13)
	_mp_status_lbl.modulate = Color(0.95, 0.72, 0.30)
	status_card.add_child(_mp_status_lbl)

	# Shared Mode / Track / Laps / Bet selector panel (auto-hidden on Friends/Match Logs tabs)
	_mp_cfg_panel = PanelContainer.new()
	_style_panel(_mp_cfg_panel, Color(0.07, 0.09, 0.14, 0.94), Color(0.20, 0.28, 0.40), 8, 8, 6)
	vbox.add_child(_mp_cfg_panel)

	var cfg_vbox := VBoxContainer.new()
	cfg_vbox.add_theme_constant_override("separation", 5)
	_mp_cfg_panel.add_child(cfg_vbox)

	var cfg_row := HFlowContainer.new()
	cfg_row.add_theme_constant_override("h_separation", 6)
	cfg_row.add_theme_constant_override("v_separation", 4)
	cfg_vbox.add_child(cfg_row)

	_mp_mode_opt = OptionButton.new()
	_mp_mode_opt.add_item("1v1 Drag Race", 0)
	_mp_mode_opt.add_item("Drag Room (4P)", 1)
	_mp_mode_opt.add_item("Motocross Lobby", 2)
	_mp_mode_opt.add_item("Circuit GP Lobby", 3)
	_mp_mode_opt.item_selected.connect(func(_i: int) -> void:
		_sync_mp_selectors()
		_update_bet_preview_label()
		_push_mp_room_settings_if_host()
	)
	cfg_row.add_child(_mp_mode_opt)

	_mp_dist_opt = OptionButton.new()
	_mp_dist_opt.item_selected.connect(func(_i: int) -> void:
		_push_mp_room_settings_if_host()
	)
	cfg_row.add_child(_mp_dist_opt)

	_mp_laps_opt = OptionButton.new()
	_mp_laps_opt.add_item("2 Laps", 2)
	_mp_laps_opt.add_item("3 Laps", 3)
	_mp_laps_opt.add_item("5 Laps", 5)
	_mp_laps_opt.selected = 1
	_mp_laps_opt.item_selected.connect(func(_i: int) -> void:
		_push_mp_room_settings_if_host()
	)
	cfg_row.add_child(_mp_laps_opt)

	_mp_private_chk = CheckBox.new()
	_mp_private_chk.text = "Private Room"
	cfg_row.add_child(_mp_private_chk)

	# Bet Stake & Multi-Winner Prize Split selector row
	var bet_row := HFlowContainer.new()
	bet_row.add_theme_constant_override("h_separation", 6)
	bet_row.add_theme_constant_override("v_separation", 4)
	cfg_vbox.add_child(bet_row)

	var bet_lbl := Label.new()
	bet_lbl.text = "Bet:"
	bet_lbl.modulate = Color(0.98, 0.78, 0.25)
	bet_row.add_child(bet_lbl)

	_mp_bet_opt = OptionButton.new()
	_mp_bet_opt.add_item("0 MC (Free)", 0)
	_mp_bet_opt.add_item("200 MC", 200)
	_mp_bet_opt.add_item("500 MC", 500)
	_mp_bet_opt.add_item("1,000 MC", 1000)
	_mp_bet_opt.add_item("2,500 MC", 2500)
	_mp_bet_opt.add_item("5,000 MC", 5000)
	_mp_bet_opt.add_item("10,000 MC", 10000)
	_mp_bet_opt.add_item("25,000 MC", 25000)
	_mp_bet_opt.add_item("50,000 MC", 50000)
	_mp_bet_opt.selected = 0
	_mp_bet_opt.item_selected.connect(func(_i: int) -> void:
		_update_bet_preview_label()
		_push_mp_room_settings_if_host()
	)
	bet_row.add_child(_mp_bet_opt)

	var split_lbl := Label.new()
	split_lbl.text = "Prize:"
	split_lbl.modulate = Color(0.75, 0.85, 0.96)
	bet_row.add_child(split_lbl)

	_mp_payout_opt = OptionButton.new()
	_mp_payout_opt.add_item("1st Only (100%)", 0)
	_mp_payout_opt.add_item("Top 2 (70/30%)", 1)
	_mp_payout_opt.add_item("Top 3 (60/30/10%)", 2)
	_mp_payout_opt.add_item("Top 4 (50/25/15/10%)", 3)
	_mp_payout_opt.selected = 2
	_mp_payout_opt.item_selected.connect(func(_i: int) -> void:
		_update_bet_preview_label()
		_push_mp_room_settings_if_host()
	)
	bet_row.add_child(_mp_payout_opt)

	_mp_pot_preview_lbl = Label.new()
	_mp_pot_preview_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_pot_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mp_pot_preview_lbl.custom_minimum_size = Vector2(180, 0)
	_mp_pot_preview_lbl.text = "No Bet (Standard Match)"
	_mp_pot_preview_lbl.modulate = Color(0.55, 0.92, 0.68)
	bet_row.add_child(_mp_pot_preview_lbl)

	_mp_tabs = TabContainer.new()
	_mp_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mp_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_tabs.custom_minimum_size = Vector2(0, 120)
	_mp_tabs.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.08, 0.12, 0.96), Color(0.22, 0.30, 0.42), 1, 8, 8, 8))
	_mp_tabs.tab_changed.connect(func(tab_i: int) -> void:
		_sync_mp_tab_visibility()
		if tab_i == 0 and _mp_overlay and _mp_overlay.visible:
			NetworkManager.refresh_cloud_rooms()
	)
	vbox.add_child(_mp_tabs)

	# --- TAB 1: Cloud Online (Responsive Split: Top Controls + Roster & Live Open Rooms with Host Badges) ---
	var cloud_tab := VBoxContainer.new()
	cloud_tab.name = "Cloud Online"
	cloud_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cloud_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cloud_tab.add_theme_constant_override("separation", 6)
	_mp_tabs.add_child(cloud_tab)

	var ws_actions := HFlowContainer.new()
	ws_actions.add_theme_constant_override("h_separation", 6)
	ws_actions.add_theme_constant_override("v_separation", 4)
	cloud_tab.add_child(ws_actions)

	var qm_btn := Button.new()
	qm_btn.text = "Quick Match"
	_style_button(qm_btn, Color(0.14, 0.38, 0.62), Color(0.30, 0.72, 0.98))
	qm_btn.pressed.connect(func() -> void:
		var sel := _read_mp_selection()
		NetworkManager.cloud_quick_match(sel["mode_id"], sel["distance_m"], sel["layout_idx"], sel["laps"], sel["bet_mc"], sel["payout_mode"])
	)
	ws_actions.add_child(qm_btn)

	var create_ws_btn := Button.new()
	create_ws_btn.text = "Create Cloud Room"
	_style_button(create_ws_btn, Color(0.56, 0.26, 0.08), Color(0.98, 0.56, 0.14))
	create_ws_btn.pressed.connect(func() -> void:
		var sel := _read_mp_selection()
		NetworkManager.cloud_create_room(sel["mode_id"], sel["distance_m"], sel["layout_idx"], sel["laps"], _mp_private_chk.button_pressed, sel["bet_mc"], sel["payout_mode"])
	)
	ws_actions.add_child(create_ws_btn)

	_mp_code_input = LineEdit.new()
	_mp_code_input.custom_minimum_size = Vector2(108, 0)
	_mp_code_input.placeholder_text = "Room Code"
	_style_line_edit(_mp_code_input)
	ws_actions.add_child(_mp_code_input)

	var join_ws_btn := Button.new()
	join_ws_btn.text = "Join Code"
	_style_button(join_ws_btn, Color(0.14, 0.32, 0.52), Color(0.28, 0.64, 0.96))
	join_ws_btn.pressed.connect(func() -> void:
		NetworkManager.cloud_join_code(_mp_code_input.text)
	)
	ws_actions.add_child(join_ws_btn)

	var refresh_rooms_btn := Button.new()
	refresh_rooms_btn.text = "Refresh Rooms"
	_style_button(refresh_rooms_btn, Color(0.16, 0.20, 0.28), Color(0.36, 0.44, 0.56))
	refresh_rooms_btn.pressed.connect(func() -> void:
		NetworkManager.ensure_cloud_connected()
		NetworkManager.refresh_cloud_rooms()
	)
	ws_actions.add_child(refresh_rooms_btn)

	# TOP LAUNCH & READY BAR (Always pinned above Roster & Open Rooms)
	var launch_row := HFlowContainer.new()
	launch_row.add_theme_constant_override("h_separation", 6)
	launch_row.add_theme_constant_override("v_separation", 4)
	cloud_tab.add_child(launch_row)

	_mp_ready_btn = Button.new()
	_mp_ready_btn.text = "Click READY"
	_mp_ready_btn.custom_minimum_size = Vector2(150, 36)
	_mp_ready_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_ready_btn.pressed.connect(func() -> void:
		_mp_ready_state = not _mp_ready_state
		NetworkManager.cloud_toggle_ready(_mp_ready_state)
	)
	launch_row.add_child(_mp_ready_btn)

	_mp_start_btn = Button.new()
	_mp_start_btn.text = "Force Start (Host)"
	_mp_start_btn.custom_minimum_size = Vector2(142, 36)
	_style_button(_mp_start_btn, Color(0.16, 0.32, 0.52), Color(0.30, 0.68, 0.98))
	_mp_start_btn.pressed.connect(func() -> void:
		if NetworkManager.is_cloud_transport():
			NetworkManager.cloud_start_race()
	)
	launch_row.add_child(_mp_start_btn)

	_mp_copy_code_btn = Button.new()
	_mp_copy_code_btn.text = "Copy Code"
	_mp_copy_code_btn.custom_minimum_size = Vector2(96, 36)
	_style_button(_mp_copy_code_btn, Color(0.18, 0.22, 0.30), Color(0.42, 0.52, 0.68))
	_mp_copy_code_btn.pressed.connect(func() -> void:
		if NetworkManager.room_code != "":
			DisplayServer.clipboard_set(NetworkManager.room_code)
			_mp_status_lbl.text = "Copied Cloud Room Code %s! Share it with friends." % NetworkManager.room_code
			_mp_status_lbl.modulate = Color(0.35, 0.92, 0.55)
	)
	launch_row.add_child(_mp_copy_code_btn)

	_mp_leave_btn = Button.new()
	_mp_leave_btn.text = "Leave Room"
	_mp_leave_btn.custom_minimum_size = Vector2(104, 36)
	_style_button(_mp_leave_btn, Color(0.36, 0.14, 0.16), Color(0.84, 0.30, 0.32))
	_mp_leave_btn.pressed.connect(func() -> void:
		_mp_ready_state = false
		NetworkManager.leave_cloud_room()
	)
	launch_row.add_child(_mp_leave_btn)

	# Scrollable body so both Active Roster and Live Open Rooms (Hosts) remain accessible at ANY window size
	var cloud_scroll := ScrollContainer.new()
	cloud_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cloud_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cloud_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cloud_tab.add_child(cloud_scroll)
	TouchScrollHelper.attach(cloud_scroll)

	_mp_cloud_split = BoxContainer.new()
	_mp_cloud_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_cloud_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mp_cloud_split.add_theme_constant_override("separation", 8)
	cloud_scroll.add_child(_mp_cloud_split)

	var cloud_roster_panel := PanelContainer.new()
	cloud_roster_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cloud_roster_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cloud_roster_panel.size_flags_stretch_ratio = 0.90
	cloud_roster_panel.custom_minimum_size = Vector2(180, 145)
	_style_panel(cloud_roster_panel, Color(0.08, 0.10, 0.14, 0.95), Color(0.20, 0.28, 0.38), 8, 10, 8)
	_mp_cloud_split.add_child(cloud_roster_panel)

	var roster_vbox := VBoxContainer.new()
	roster_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_vbox.add_theme_constant_override("separation", 4)
	cloud_roster_panel.add_child(roster_vbox)

	var roster_hdr := Label.new()
	roster_hdr.text = "ACTIVE ROOM & RIDERS"
	roster_hdr.add_theme_font_size_override("font_size", 12)
	roster_hdr.modulate = Color(0.98, 0.72, 0.28)
	roster_vbox.add_child(roster_hdr)

	_mp_roster_lbl = RichTextLabel.new()
	_mp_roster_lbl.bbcode_enabled = true
	_mp_roster_lbl.scroll_active = true
	_mp_roster_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_roster_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_vbox.add_child(_mp_roster_lbl)
	TouchScrollHelper.attach(_mp_roster_lbl)

	# LIVE OPEN ROOMS & HOSTS PANEL (Prominent side-by-side on Laptop, stacked on Mobile)
	var rooms_panel := PanelContainer.new()
	rooms_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rooms_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rooms_panel.size_flags_stretch_ratio = 1.20
	rooms_panel.custom_minimum_size = Vector2(200, 165)
	_style_panel(rooms_panel, Color(0.07, 0.10, 0.15, 0.97), Color(0.26, 0.56, 0.88, 0.75), 8, 10, 8)
	_mp_cloud_split.add_child(rooms_panel)

	var rooms_vbox := VBoxContainer.new()
	rooms_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rooms_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rooms_vbox.add_theme_constant_override("separation", 6)
	rooms_panel.add_child(rooms_vbox)

	var rooms_top := HBoxContainer.new()
	rooms_top.add_theme_constant_override("separation", 6)
	rooms_vbox.add_child(rooms_top)

	var rooms_hdr := Label.new()
	rooms_hdr.text = "LIVE OPEN ROOMS — WHO'S HOSTING"
	rooms_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rooms_hdr.add_theme_font_size_override("font_size", 12)
	rooms_hdr.modulate = Color(0.45, 0.86, 1.0)
	rooms_top.add_child(rooms_hdr)

	_mp_rooms_count_lbl = Label.new()
	_mp_rooms_count_lbl.text = "0 Open"
	_mp_rooms_count_lbl.add_theme_font_size_override("font_size", 12)
	_mp_rooms_count_lbl.modulate = Color(0.45, 0.94, 0.65)
	rooms_top.add_child(_mp_rooms_count_lbl)

	var rooms_scroll := ScrollContainer.new()
	rooms_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rooms_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rooms_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rooms_vbox.add_child(rooms_scroll)
	TouchScrollHelper.attach(rooms_scroll)

	_mp_rooms_box = VBoxContainer.new()
	_mp_rooms_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_rooms_box.add_theme_constant_override("separation", 6)
	rooms_scroll.add_child(_mp_rooms_box)

	# --- TAB 2: LAN / Wi-Fi (ENet) inside full ScrollContainer + wrapped rows ---
	var lan_scroll := ScrollContainer.new()
	lan_scroll.name = "LAN / Wi-Fi (ENet)"
	lan_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lan_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lan_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_mp_tabs.add_child(lan_scroll)
	TouchScrollHelper.attach(lan_scroll)

	var lan_tab := VBoxContainer.new()
	lan_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lan_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lan_tab.add_theme_constant_override("separation", 6)
	lan_scroll.add_child(lan_tab)

	var enet_hdr := Label.new()
	enet_hdr.text = "1) Host picks mode & taps Create LAN Room  2) Friends enter Host Wi-Fi IP & Join  3) Everyone taps READY!"
	enet_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	enet_hdr.add_theme_font_size_override("font_size", 12)
	enet_hdr.modulate = Color(0.75, 0.86, 1.0)
	lan_tab.add_child(enet_hdr)

	var ip_row := HBoxContainer.new()
	ip_row.add_theme_constant_override("separation", 8)
	lan_tab.add_child(ip_row)

	_mp_enet_ip_hint_lbl = Label.new()
	_mp_enet_ip_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_enet_ip_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var init_ips := NetworkManager.get_local_lan_ips()
	_mp_enet_ip_hint_lbl.text = "Your Wi-Fi LAN IP(s): %s  (Port %d)" % [", ".join(init_ips) if not init_ips.is_empty() else "Not on Wi-Fi", NetworkManager.DEFAULT_ENET_PORT]
	_mp_enet_ip_hint_lbl.modulate = Color(0.45, 0.94, 0.70)
	ip_row.add_child(_mp_enet_ip_hint_lbl)

	var copy_ip_btn := Button.new()
	copy_ip_btn.text = "Copy IP"
	copy_ip_btn.custom_minimum_size = Vector2(88, 30)
	_style_button(copy_ip_btn, Color(0.16, 0.22, 0.30), Color(0.38, 0.50, 0.66))
	copy_ip_btn.pressed.connect(func() -> void:
		var ips := NetworkManager.get_local_lan_ips()
		if not ips.is_empty():
			DisplayServer.clipboard_set(ips[0])
			_mp_status_lbl.text = "Copied LAN IP %s! Share with riders on same Wi-Fi." % ips[0]
			_mp_status_lbl.modulate = Color(0.35, 0.92, 0.55)
	)
	ip_row.add_child(copy_ip_btn)

	var enet_row := HFlowContainer.new()
	enet_row.add_theme_constant_override("h_separation", 6)
	enet_row.add_theme_constant_override("v_separation", 4)
	lan_tab.add_child(enet_row)

	_mp_enet_host_btn = Button.new()
	_mp_enet_host_btn.text = "Create LAN Room"
	_style_button(_mp_enet_host_btn, Color(0.56, 0.26, 0.08), Color(0.98, 0.56, 0.14))
	_mp_enet_host_btn.pressed.connect(func() -> void:
		_mp_enet_ready_state = false
		var sel := _read_mp_selection()
		var res := NetworkManager.host_enet_room(sel["mode_id"], sel["distance_m"], sel["layout_idx"], sel["laps"], sel["bet_mc"], sel["payout_mode"])
		if not res["ok"]:
			_mp_status_lbl.text = str(res["reason"])
			_mp_status_lbl.modulate = Color(0.96, 0.40, 0.40)
		else:
			var lan_ips := NetworkManager.get_local_lan_ips()
			var ip_hint := ", ".join(lan_ips) if not lan_ips.is_empty() else "127.0.0.1"
			var bet_hint: String = (" · Bet: %d MC" % int(sel["bet_mc"])) if int(sel["bet_mc"]) > 0 else ""
			_mp_status_lbl.text = "Hosting LAN Room %s%s · Friends join IP: %s (Port %d)" % [str(res["room_code"]), bet_hint, ip_hint, int(res["port"])]
			_mp_status_lbl.modulate = Color(0.35, 0.92, 0.55)
		_refresh_mp_ui()
	)
	enet_row.add_child(_mp_enet_host_btn)

	_mp_ip_input = LineEdit.new()
	_mp_ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_ip_input.custom_minimum_size = Vector2(180, 0)
	_mp_ip_input.text = ""
	_mp_ip_input.placeholder_text = "Host Wi-Fi IP (e.g. 192.168.1.42)"
	_style_line_edit(_mp_ip_input)
	enet_row.add_child(_mp_ip_input)

	_mp_enet_join_btn = Button.new()
	_mp_enet_join_btn.text = "Join LAN Room"
	_style_button(_mp_enet_join_btn, Color(0.14, 0.34, 0.56), Color(0.28, 0.68, 0.98))
	_mp_enet_join_btn.pressed.connect(func() -> void:
		_mp_enet_ready_state = false
		var res := NetworkManager.join_enet_room(_mp_ip_input.text)
		if not res["ok"]:
			_mp_status_lbl.text = str(res["reason"])
			_mp_status_lbl.modulate = Color(0.96, 0.40, 0.40)
		_refresh_mp_ui()
	)
	enet_row.add_child(_mp_enet_join_btn)

	var lan_launch := HFlowContainer.new()
	lan_launch.add_theme_constant_override("h_separation", 6)
	lan_launch.add_theme_constant_override("v_separation", 4)
	lan_tab.add_child(lan_launch)

	_mp_enet_ready_btn = Button.new()
	_mp_enet_ready_btn.text = "Click READY"
	_mp_enet_ready_btn.custom_minimum_size = Vector2(150, 36)
	_mp_enet_ready_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_enet_ready_btn.pressed.connect(func() -> void:
		if NetworkManager.transport_mode != NetworkManager.TransportMode.ENET:
			return
		_mp_enet_ready_state = not _mp_enet_ready_state
		NetworkManager.enet_toggle_ready(_mp_enet_ready_state)
		_refresh_mp_ui()
	)
	lan_launch.add_child(_mp_enet_ready_btn)

	_mp_enet_start_btn = Button.new()
	_mp_enet_start_btn.text = "Force Start (Host)"
	_mp_enet_start_btn.custom_minimum_size = Vector2(142, 36)
	_style_button(_mp_enet_start_btn, Color(0.16, 0.32, 0.52), Color(0.30, 0.68, 0.98))
	_mp_enet_start_btn.pressed.connect(func() -> void:
		NetworkManager.start_enet_match()
	)
	lan_launch.add_child(_mp_enet_start_btn)

	var disc_lan_btn := Button.new()
	disc_lan_btn.text = "Leave LAN"
	disc_lan_btn.custom_minimum_size = Vector2(104, 36)
	_style_button(disc_lan_btn, Color(0.36, 0.14, 0.16), Color(0.84, 0.30, 0.32))
	disc_lan_btn.pressed.connect(func() -> void:
		_mp_enet_ready_state = false
		NetworkManager.disconnect_all()
		_refresh_mp_ui()
	)
	lan_launch.add_child(disc_lan_btn)

	var lan_roster_panel := PanelContainer.new()
	lan_roster_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lan_roster_panel.custom_minimum_size = Vector2(0, 120)
	_style_panel(lan_roster_panel, Color(0.08, 0.10, 0.14, 0.95), Color(0.20, 0.28, 0.38), 8, 10, 8)
	lan_tab.add_child(lan_roster_panel)

	_mp_enet_roster_lbl = RichTextLabel.new()
	_mp_enet_roster_lbl.bbcode_enabled = true
	_mp_enet_roster_lbl.scroll_active = true
	_mp_enet_roster_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lan_roster_panel.add_child(_mp_enet_roster_lbl)
	TouchScrollHelper.attach(_mp_enet_roster_lbl)

	# --- TAB 3: Friends & Invites ---
	var friends_tab := VBoxContainer.new()
	friends_tab.name = "Friends"
	friends_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	friends_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	friends_tab.add_theme_constant_override("separation", 6)
	_mp_tabs.add_child(friends_tab)

	var my_id_row := HFlowContainer.new()
	my_id_row.add_theme_constant_override("h_separation", 6)
	my_id_row.add_theme_constant_override("v_separation", 4)
	friends_tab.add_child(my_id_row)

	_friend_my_pid_lbl = Label.new()
	_friend_my_pid_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_friend_my_pid_lbl.modulate = Color(0.55, 0.90, 0.70)
	my_id_row.add_child(_friend_my_pid_lbl)

	var copy_pid_btn := Button.new()
	copy_pid_btn.text = "Copy My Player ID"
	_style_button(copy_pid_btn, Color(0.16, 0.24, 0.34), Color(0.36, 0.56, 0.80))
	copy_pid_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(AccountManager.player_id)
		_friend_feedback_lbl.text = "Copied Player ID %s to clipboard!" % AccountManager.player_id
		_friend_feedback_lbl.modulate = Color(0.55, 0.82, 1.0)
	)
	my_id_row.add_child(copy_pid_btn)

	var refresh_fr_btn := Button.new()
	refresh_fr_btn.text = "Refresh"
	_style_button(refresh_fr_btn, Color(0.16, 0.20, 0.28), Color(0.36, 0.44, 0.56))
	refresh_fr_btn.pressed.connect(func() -> void:
		FirebaseClient.refresh_friends()
		NetworkManager.identify_cloud_rider()
	)
	my_id_row.add_child(refresh_fr_btn)

	var search_row := HBoxContainer.new()
	search_row.add_theme_constant_override("separation", 6)
	friends_tab.add_child(search_row)

	_friend_search_input = LineEdit.new()
	_friend_search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_friend_search_input.placeholder_text = "Enter friend Player ID (e.g. ML-4A9C-7E12)"
	_style_line_edit(_friend_search_input)
	search_row.add_child(_friend_search_input)

	var search_btn := Button.new()
	search_btn.text = "Find Rider"
	_style_button(search_btn, Color(0.14, 0.34, 0.56), Color(0.28, 0.68, 0.98))
	search_btn.pressed.connect(func() -> void:
		_friend_result_panel.visible = false
		_friend_search_status_lbl.text = "Searching rider directory..."
		_friend_search_status_lbl.modulate = Color(0.75, 0.82, 0.92)
		FirebaseClient.lookup_player_by_id(_friend_search_input.text)
	)
	search_row.add_child(search_btn)

	_friend_search_status_lbl = Label.new()
	_friend_search_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	friends_tab.add_child(_friend_search_status_lbl)

	_friend_result_panel = PanelContainer.new()
	_friend_result_panel.visible = false
	_style_panel(_friend_result_panel, Color(0.10, 0.15, 0.22), Color(0.32, 0.68, 0.98), 8, 10, 8)
	friends_tab.add_child(_friend_result_panel)

	var res_hbox := HBoxContainer.new()
	res_hbox.add_theme_constant_override("separation", 8)
	_friend_result_panel.add_child(res_hbox)

	_friend_result_lbl = Label.new()
	_friend_result_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_hbox.add_child(_friend_result_lbl)

	var send_req_btn := Button.new()
	send_req_btn.text = "Send Friend Request"
	_style_button(send_req_btn, Color(0.14, 0.42, 0.26), Color(0.28, 0.84, 0.48))
	send_req_btn.pressed.connect(func() -> void:
		if not _searched_profile.is_empty():
			FirebaseClient.send_friend_request(_searched_profile)
	)
	res_hbox.add_child(send_req_btn)

	var friends_scroll := ScrollContainer.new()
	friends_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	friends_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	friends_tab.add_child(friends_scroll)
	TouchScrollHelper.attach(friends_scroll)

	var friends_scroll_v := VBoxContainer.new()
	friends_scroll_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	friends_scroll_v.add_theme_constant_override("separation", 6)
	friends_scroll.add_child(friends_scroll_v)

	_friend_requests_box = VBoxContainer.new()
	_friend_requests_box.add_theme_constant_override("separation", 4)
	friends_scroll_v.add_child(_friend_requests_box)

	_friends_list_box = VBoxContainer.new()
	_friends_list_box.add_theme_constant_override("separation", 6)
	friends_scroll_v.add_child(_friends_list_box)

	_friend_feedback_lbl = Label.new()
	_friend_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	friends_tab.add_child(_friend_feedback_lbl)

	# --- TAB 4: Match Logs (Race History + Bet/Prize Ledger) ---
	var logs_tab := VBoxContainer.new()
	logs_tab.name = "Match Logs"
	logs_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logs_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	logs_tab.add_theme_constant_override("separation", 6)
	_mp_tabs.add_child(logs_tab)

	var logs_top := HBoxContainer.new()
	logs_top.add_theme_constant_override("separation", 6)
	logs_tab.add_child(logs_top)

	_match_logs_summary_lbl = Label.new()
	_match_logs_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_match_logs_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_match_logs_summary_lbl.add_theme_font_size_override("font_size", 13)
	_match_logs_summary_lbl.modulate = Color(0.98, 0.78, 0.28)
	logs_top.add_child(_match_logs_summary_lbl)

	var sync_logs_btn := Button.new()
	sync_logs_btn.text = "Sync Cloud Logs"
	_style_button(sync_logs_btn, Color(0.14, 0.30, 0.48), Color(0.28, 0.64, 0.96))
	sync_logs_btn.pressed.connect(func() -> void:
		if FirebaseClient.has_cloud_session():
			FirebaseClient.sync_all()
		_refresh_match_logs_ui()
	)
	logs_top.add_child(sync_logs_btn)

	var logs_filter_row := HFlowContainer.new()
	logs_filter_row.add_theme_constant_override("h_separation", 6)
	logs_filter_row.add_theme_constant_override("v_separation", 4)
	logs_tab.add_child(logs_filter_row)

	_match_logs_filter_btns.clear()
	for f_def in [
		{"id": "ALL", "label": "All Races"},
		{"id": "DRAG", "label": "Drag Races"},
		{"id": "TRACK", "label": "Circuit / MX"},
		{"id": "MP", "label": "Cloud & LAN"},
	]:
		var fid: String = str(f_def["id"])
		var fb := Button.new()
		fb.text = str(f_def["label"])
		fb.custom_minimum_size = Vector2(105, 32)
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.pressed.connect(func() -> void:
			_match_logs_filter = fid
			_refresh_match_logs_ui()
		)
		logs_filter_row.add_child(fb)
		_match_logs_filter_btns[fid] = fb

	var logs_scroll := ScrollContainer.new()
	logs_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	logs_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	logs_tab.add_child(logs_scroll)
	TouchScrollHelper.attach(logs_scroll)

	_match_logs_box = VBoxContainer.new()
	_match_logs_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_match_logs_box.add_theme_constant_override("separation", 6)
	logs_scroll.add_child(_match_logs_box)

	# --- PINNED BOTTOM FOOTER WITH RESIZE GRIP (Always visible inside viewport) ---
	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 8)
	vbox.add_child(footer_row)

	_mp_size_lbl = Label.new()
	_mp_size_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_size_lbl.clip_text = true
	_mp_size_lbl.add_theme_font_size_override("font_size", 11)
	_mp_size_lbl.modulate = Color(0.62, 0.72, 0.84)
	footer_row.add_child(_mp_size_lbl)

	var btn_close_btm := Button.new()
	btn_close_btm.text = "Close"
	btn_close_btm.custom_minimum_size = Vector2(88, 30)
	_style_button(btn_close_btm, Color(0.16, 0.22, 0.30), Color(0.38, 0.50, 0.66))
	btn_close_btm.pressed.connect(_close_mp_modal)
	footer_row.add_child(btn_close_btm)

	_mp_resize_btn = Button.new()
	_mp_resize_btn.text = "↘ Resize"
	_mp_resize_btn.custom_minimum_size = Vector2(88, 30)
	_mp_resize_btn.mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
	_style_button(_mp_resize_btn, Color(0.14, 0.26, 0.38), Color(0.32, 0.72, 0.98))
	_mp_resize_btn.gui_input.connect(_on_mp_resize_gui_input)
	footer_row.add_child(_mp_resize_btn)

	# Keep Live Open Rooms updated automatically while browsing Cloud Online
	_mp_poll_timer = Timer.new()
	_mp_poll_timer.wait_time = 5.0
	_mp_poll_timer.autostart = true
	_mp_poll_timer.timeout.connect(func() -> void:
		if _mp_overlay and _mp_overlay.visible and _mp_tabs and _mp_tabs.current_tab == 0 and NetworkManager.cloud_room_id == "":
			NetworkManager.refresh_cloud_rooms()
	)
	add_child(_mp_poll_timer)

	if get_viewport():
		get_viewport().size_changed.connect(func() -> void:
			if _mp_overlay and _mp_overlay.visible:
				_clamp_mp_window()
		)

	_sync_mp_selectors()
	_update_bet_preview_label()

	NetworkManager.connection_state_changed.connect(func(txt: String, ok: bool) -> void:
		if _mp_status_lbl:
			if NetworkManager.transport_mode == NetworkManager.TransportMode.ENET and txt.find("Cloud Relay") != -1:
				pass
			else:
				_mp_status_lbl.text = txt
				_mp_status_lbl.modulate = Color(0.35, 0.92, 0.55) if ok else Color(0.95, 0.72, 0.30)
		_refresh_mp_ui()
	)
	NetworkManager.network_error.connect(func(msg: String) -> void:
		if _mp_status_lbl:
			_mp_status_lbl.text = "Error: %s" % msg
			_mp_status_lbl.modulate = Color(0.96, 0.40, 0.40)
	)
	NetworkManager.roster_changed.connect(_refresh_mp_ui)
	NetworkManager.lobby_list_updated.connect(func(_rooms: Array) -> void: _refresh_public_rooms_ui())
	NetworkManager.friends_presence_updated.connect(func(_map: Dictionary) -> void: _refresh_friends_ui())
	NetworkManager.room_invite_status.connect(func(info: Dictionary) -> void:
		var ok_sent := bool(info.get("delivered", false))
		if _friend_feedback_lbl:
			_friend_feedback_lbl.text = "Cloud Invite sent for Room %s!" % str(info.get("roomCode", "")) if ok_sent else ("Invite failed: %s" % str(info.get("error", "Could not send invite.")))
			_friend_feedback_lbl.modulate = Color(0.35, 0.92, 0.55) if ok_sent else Color(0.98, 0.45, 0.40)
	)
	NetworkManager.match_launch_requested.connect(_on_mp_launch_requested)


func _open_mp_modal(tab_idx: int = -1) -> void:
	if _mp_overlay == null:
		return
	if _mp_tabs:
		if tab_idx >= 0:
			_mp_tabs.current_tab = tab_idx
		elif NetworkManager.transport_mode == NetworkManager.TransportMode.ENET:
			_mp_tabs.current_tab = 1
		elif FirebaseClient.has_cloud_session() or NetworkManager.is_cloud_transport():
			_mp_tabs.current_tab = 0
		else:
			_mp_tabs.current_tab = 1
	_sync_mp_tab_visibility()
	_refresh_mp_ui()
	_refresh_friends_ui()
	_refresh_match_logs_ui()
	_mp_overlay.visible = true
	if not _mp_has_custom_size:
		_apply_mp_preset("FIT")
	else:
		_clamp_mp_window()
	if _mp_tabs and _mp_tabs.current_tab == 0:
		NetworkManager.refresh_cloud_rooms()


func _close_mp_modal() -> void:
	_mp_dragging = false
	_mp_resizing = false
	if _mp_overlay:
		_mp_overlay.visible = false


func _sync_mp_tab_visibility() -> void:
	if _mp_cfg_panel and _mp_tabs:
		_mp_cfg_panel.visible = (_mp_tabs.current_tab <= 1)


func _apply_mp_preset(preset: String) -> void:
	if _mp_window == null or get_viewport() == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if preset == "COMPACT":
		_mp_window.size = Vector2(minf(600.0, vp.x - 16.0), minf(410.0, vp.y - 16.0))
		_mp_has_custom_size = true
	elif preset == "MAX":
		_mp_window.size = Vector2(maxf(320.0, vp.x - 20.0), maxf(300.0, vp.y - 20.0))
		_mp_has_custom_size = true
	else:
		_mp_window.size = Vector2(clampf(vp.x * 0.90, 340.0, 960.0), clampf(vp.y * 0.88, 320.0, 620.0))
		_mp_has_custom_size = false
	_mp_window.position = (vp - _mp_window.size) * 0.5
	_clamp_mp_window()


func _clamp_mp_window() -> void:
	if _mp_window == null or get_viewport() == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var min_w: float = minf(340.0, maxf(260.0, vp.x - 16.0))
	var min_h: float = minf(280.0, maxf(240.0, vp.y - 16.0))
	var max_w: float = maxf(min_w, vp.x - 12.0)
	var max_h: float = maxf(min_h, vp.y - 12.0)
	_mp_window.size = Vector2(
		clampf(_mp_window.size.x, min_w, max_w),
		clampf(_mp_window.size.y, min_h, max_h)
	)
	_mp_window.position = Vector2(
		clampf(_mp_window.position.x, 6.0, maxf(6.0, vp.x - _mp_window.size.x - 6.0)),
		clampf(_mp_window.position.y, 6.0, maxf(6.0, vp.y - _mp_window.size.y - 6.0))
	)
	if _mp_cloud_split:
		_mp_cloud_split.vertical = (_mp_window.size.x < 720.0)
	if _mp_size_lbl:
		_mp_size_lbl.text = "%dx%d px  ·  Resize handle ↘ works on mouse & touch" % [int(_mp_window.size.x), int(_mp_window.size.y)]


func _on_mp_header_gui_input(event: InputEvent) -> void:
	if _mp_window == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_mp_dragging = true
				_mp_drag_offset = mb.global_position - _mp_window.position
			else:
				_mp_dragging = false
	elif event is InputEventMouseMotion and _mp_dragging:
		var mm := event as InputEventMouseMotion
		_mp_window.position = mm.global_position - _mp_drag_offset
		_clamp_mp_window()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_mp_dragging = true
			_mp_drag_offset = st.position
		else:
			_mp_dragging = false
	elif event is InputEventScreenDrag and _mp_dragging:
		var sd := event as InputEventScreenDrag
		_mp_window.position += sd.relative
		_clamp_mp_window()


func _on_mp_resize_gui_input(event: InputEvent) -> void:
	if _mp_window == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_mp_resizing = true
				_mp_resize_start_mouse = mb.global_position
				_mp_resize_start_size = _mp_window.size
				_mp_has_custom_size = true
			else:
				_mp_resizing = false
	elif event is InputEventMouseMotion and _mp_resizing:
		var mm := event as InputEventMouseMotion
		_mp_window.size = _mp_resize_start_size + (mm.global_position - _mp_resize_start_mouse)
		_clamp_mp_window()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_mp_resizing = true
			_mp_has_custom_size = true
		else:
			_mp_resizing = false
	elif event is InputEventScreenDrag and _mp_resizing:
		var sd := event as InputEventScreenDrag
		_mp_window.size += sd.relative
		_clamp_mp_window()


func _build_invite_dialog() -> void:
	_invite_dialog = ConfirmationDialog.new()
	_invite_dialog.title = "Incoming Race Invite!"
	_invite_dialog.ok_button_text = "Join Friend's Room"
	_invite_dialog.cancel_button_text = "Ignore"
	_invite_dialog.confirmed.connect(func() -> void:
		if not _pending_invite.is_empty():
			NetworkManager.accept_room_invite(_pending_invite)
			_pending_invite.clear()
			_open_mp_modal(0)
	)
	_invite_dialog.canceled.connect(func() -> void:
		if not _pending_invite.is_empty():
			NetworkManager.decline_room_invite(_pending_invite)
			_pending_invite.clear()
	)
	add_child(_invite_dialog)

	NetworkManager.room_invite_received.connect(func(invite: Dictionary) -> void:
		_pending_invite = invite
		_invite_dialog.dialog_text = "%s (%s) invited you to race:\n%s · Room Code: %s\n\nJoin their online lobby now?" % [
			str(invite.get("fromRiderTag", "Friend")),
			str(invite.get("fromPlayerId", "")),
			str(invite.get("trackLabel", "Online Race")),
			str(invite.get("roomCode", "")),
		]
		_invite_dialog.popup_centered()
	)


func _on_friend_lookup_result(found: bool, profile: Dictionary, message: String) -> void:
	if _friend_search_status_lbl:
		_friend_search_status_lbl.text = message
		_friend_search_status_lbl.modulate = Color(0.35, 0.92, 0.55) if found else Color(0.96, 0.42, 0.42)
	if found:
		_searched_profile = profile
		_friend_result_lbl.text = "%s (%s) · Ride: %s" % [
			str(profile.get("riderTag", "Rider")),
			str(profile.get("playerId", "")),
			str(profile.get("activeBikeId", "kalye_125")),
		]
		_friend_result_panel.visible = true
	else:
		_searched_profile.clear()
		_friend_result_panel.visible = false


func _refresh_friends_ui() -> void:
	if _friends_list_box == null or _friend_requests_box == null:
		return
	for c in _friend_requests_box.get_children():
		c.queue_free()
	for c in _friends_list_box.get_children():
		c.queue_free()

	if not FirebaseClient.incoming_friend_requests.is_empty():
		var req_hdr := Label.new()
		req_hdr.text = "Incoming Friend Requests (%d)" % FirebaseClient.incoming_friend_requests.size()
		req_hdr.modulate = Color(0.98, 0.72, 0.25)
		_friend_requests_box.add_child(req_hdr)
		for raw_req in FirebaseClient.incoming_friend_requests:
			var req: Dictionary = raw_req
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.text = "%s (%s) wants to add you" % [str(req.get("fromRiderTag", "Rider")), str(req.get("fromPlayerId", ""))]
			row.add_child(lbl)
			var acc_btn := Button.new()
			acc_btn.text = "Accept"
			acc_btn.pressed.connect(func() -> void: FirebaseClient.respond_friend_request(req, true))
			row.add_child(acc_btn)
			var dec_btn := Button.new()
			dec_btn.text = "Decline"
			dec_btn.pressed.connect(func() -> void: FirebaseClient.respond_friend_request(req, false))
			row.add_child(dec_btn)
			_friend_requests_box.add_child(row)

	var fr_hdr := Label.new()
	fr_hdr.text = "Friends (%d) — Online Presence & Direct Invites" % FirebaseClient.friends_list.size()
	fr_hdr.modulate = Color(0.68, 0.82, 0.98)
	_friends_list_box.add_child(fr_hdr)

	if FirebaseClient.friends_list.is_empty():
		var empty := Label.new()
		empty.text = "No friends added yet. Search by Player ID (ML-XXXX-XXXX) above to race together online!"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.modulate = Color(0.62, 0.68, 0.78)
		_friends_list_box.add_child(empty)
		return

	for raw_f in FirebaseClient.friends_list:
		var f: Dictionary = raw_f
		var f_uid := str(f.get("friendUid", ""))
		var pres: Dictionary = NetworkManager.friends_presence.get(f_uid, {})
		var st := str(pres.get("status", "OFFLINE"))
		var r_code := str(pres.get("roomCode", ""))
		var r_id := str(pres.get("roomId", ""))
		var trk := str(pres.get("trackLabel", ""))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if st == "IN_ROOM":
			lbl.text = "%s (%s) — IN ROOM [%s · %s]" % [str(f.get("riderTag", "Rider")), str(f.get("playerId", "")), r_code, trk]
			lbl.modulate = Color(0.45, 0.82, 1.0)
		elif st == "ONLINE":
			lbl.text = "%s (%s) — ONLINE" % [str(f.get("riderTag", "Rider")), str(f.get("playerId", ""))]
			lbl.modulate = Color(0.35, 0.92, 0.55)
		else:
			lbl.text = "%s (%s) — Cloud Ready" % [str(f.get("riderTag", "Rider")), str(f.get("playerId", ""))]
			lbl.modulate = Color(0.75, 0.82, 0.92)
		row.add_child(lbl)

		if st == "IN_ROOM" and r_id != "":
			var join_btn := Button.new()
			join_btn.text = "Join Room"
			var rid_copy := r_id
			join_btn.pressed.connect(func() -> void:
				NetworkManager.cloud_join_room_id(rid_copy)
				if _mp_tabs:
					_mp_tabs.current_tab = 0
			)
			row.add_child(join_btn)

		var inv_btn := Button.new()
		inv_btn.text = "Invite"
		var uid_copy := f_uid
		inv_btn.pressed.connect(func() -> void:
			if NetworkManager.room_code == "" or not NetworkManager.is_cloud_transport():
				_friend_feedback_lbl.text = "Create or join a Cloud Online room first (Tab 1), then tap Invite!"
				_friend_feedback_lbl.modulate = Color(0.98, 0.72, 0.30)
				return
			NetworkManager.send_room_invite(uid_copy)
		)
		row.add_child(inv_btn)

		var rem_btn := Button.new()
		rem_btn.text = "Remove"
		var uid_rem := f_uid
		rem_btn.pressed.connect(func() -> void:
			FirebaseClient.remove_friend(uid_rem)
		)
		row.add_child(rem_btn)
		_friends_list_box.add_child(row)


func _refresh_public_rooms_ui() -> void:
	if _mp_rooms_box == null:
		return
	for c in _mp_rooms_box.get_children():
		c.queue_free()

	var rooms: Array = NetworkManager.public_rooms
	if _mp_rooms_count_lbl:
		var open_cnt := 0
		for raw_r in rooms:
			if typeof(raw_r) == TYPE_DICTIONARY and str((raw_r as Dictionary).get("status", "OPEN")) == "OPEN":
				open_cnt += 1
		_mp_rooms_count_lbl.text = "%d Open (%d Total)" % [open_cnt, rooms.size()]

	if rooms.is_empty():
		var empty := Label.new()
		empty.text = "No open rooms right now — tap 'Create Cloud Room' to host one or tap 'Refresh Rooms'!"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.modulate = Color(0.66, 0.74, 0.84)
		_mp_rooms_box.add_child(empty)
		return

	for raw_r in rooms:
		if typeof(raw_r) != TYPE_DICTIONARY:
			continue
		var rm: Dictionary = raw_r
		var rid := str(rm.get("roomId", ""))
		var r_code := str(rm.get("roomCode", ""))
		var host_name := str(rm.get("hostRiderTag", "Host"))
		var r_status := str(rm.get("status", "OPEN"))
		var r_cnt := int(rm.get("playerCount", 1))
		var r_max := int(rm.get("maxPlayers", 4))
		var r_bet := int(rm.get("betAmountMc", 0))
		var is_current := (NetworkManager.cloud_room_id != "" and rid == NetworkManager.cloud_room_id)
		var can_join := (r_status == "OPEN" and r_cnt < r_max and not is_current)

		var border_col := Color(0.24, 0.86, 0.50) if is_current else (Color(0.28, 0.62, 0.98) if r_status == "OPEN" else Color(0.32, 0.36, 0.44))
		var bg_col := Color(0.08, 0.14, 0.13, 0.96) if is_current else Color(0.09, 0.13, 0.19, 0.96)
		var card := PanelContainer.new()
		_style_panel(card, bg_col, border_col, 8, 10, 7)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		# Line 1: HOST NAME + ROOM CODE + STATUS BADGE
		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 6)
		cv.add_child(top_r)

		var host_lbl := Label.new()
		host_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		host_lbl.clip_text = true
		host_lbl.text = "HOST: %s" % host_name
		host_lbl.add_theme_font_size_override("font_size", 14)
		host_lbl.add_theme_color_override("font_color", Color(0.45, 0.88, 1.0) if not is_current else Color(0.40, 0.96, 0.60))
		top_r.add_child(host_lbl)

		var code_lbl := Label.new()
		code_lbl.text = "[%s]" % r_code
		code_lbl.add_theme_font_size_override("font_size", 13)
		code_lbl.add_theme_color_override("font_color", Color(0.98, 0.72, 0.24))
		top_r.add_child(code_lbl)

		var st_lbl := Label.new()
		st_lbl.text = "IN ROOM" if is_current else r_status
		st_lbl.add_theme_font_size_override("font_size", 12)
		st_lbl.add_theme_color_override("font_color", Color(0.36, 0.94, 0.56) if (r_status == "OPEN" or is_current) else Color(0.96, 0.66, 0.28))
		top_r.add_child(st_lbl)

		# Line 2: Mode / Track / Bet / Rider count + Join button
		var btm_r := HBoxContainer.new()
		btm_r.add_theme_constant_override("separation", 8)
		cv.add_child(btm_r)

		var bet_tag := ("Bet %d MC" % r_bet) if r_bet > 0 else "Free Match"
		var det_lbl := Label.new()
		det_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		det_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		det_lbl.add_theme_font_size_override("font_size", 12)
		det_lbl.modulate = Color(0.80, 0.86, 0.94)
		det_lbl.text = "%s · %s · %s · %d/%d riders" % [
			str(rm.get("mode", "")),
			str(rm.get("trackLabel", "")),
			bet_tag,
			r_cnt,
			r_max,
		]
		btm_r.add_child(det_lbl)

		var join_btn := Button.new()
		join_btn.custom_minimum_size = Vector2(92, 32)
		if is_current:
			join_btn.text = "Joined ✓"
			join_btn.disabled = true
			_style_button(join_btn, Color(0.14, 0.36, 0.22), Color(0.30, 0.84, 0.48))
		elif can_join:
			join_btn.text = "Join Room"
			_style_button(join_btn, Color(0.14, 0.38, 0.62), Color(0.28, 0.72, 0.98))
		else:
			join_btn.text = "Full" if r_cnt >= r_max else "Racing"
			join_btn.disabled = true
			_style_button(join_btn, Color(0.16, 0.18, 0.24), Color(0.28, 0.32, 0.40))
		var rid_copy := rid
		join_btn.pressed.connect(func() -> void:
			NetworkManager.cloud_join_room_id(rid_copy)
		)
		btm_r.add_child(join_btn)
		_mp_rooms_box.add_child(card)


func _sync_mp_selectors() -> void:
	if _mp_mode_opt == null or _mp_dist_opt == null:
		return
	var idx := _mp_mode_opt.selected
	_mp_dist_opt.clear()
	if idx <= 1:
		_mp_dist_opt.add_item("201m (1/8 Mile)", 201)
		_mp_dist_opt.add_item("402m (1/4 Mile)", 402)
		_mp_dist_opt.add_item("805m (1/2 Mile)", 805)
		_mp_dist_opt.add_item("1000m (1 KM)", 1000)
		_mp_dist_opt.add_item("2000m (2 KM)", 2000)
		_mp_dist_opt.selected = 1
		_mp_laps_opt.visible = false
	elif idx == 2:
		_mp_dist_opt.add_item("Pampanga Lahar MX Park", 0)
		_mp_dist_opt.add_item("Cordillera Ridge Scramble", 1)
		_mp_laps_opt.visible = true
	else:
		_mp_dist_opt.add_item("Clark International GP", 0)
		_mp_dist_opt.add_item("Batangas Speed Circuit", 1)
		_mp_laps_opt.visible = true


func _payout_id_to_mode(idx: int) -> String:
	if idx == 0:
		return "WINNER_ALL"
	if idx == 1:
		return "TOP_2"
	if idx == 3:
		return "TOP_4"
	return "TOP_3"


func _payout_mode_to_id(mode: String) -> int:
	if mode == "WINNER_ALL":
		return 0
	if mode == "TOP_2":
		return 1
	if mode == "TOP_4":
		return 3
	return 2


func _read_mp_selection() -> Dictionary:
	var idx := _mp_mode_opt.selected
	var mode_id := "DRAG_1V1"
	var dist_m := 402
	var layout_idx := 0
	var laps := _mp_laps_opt.get_selected_id()
	if idx == 0:
		mode_id = "DRAG_1V1"
		dist_m = _mp_dist_opt.get_selected_id()
	elif idx == 1:
		mode_id = "DRAG_ROOM"
		dist_m = _mp_dist_opt.get_selected_id()
	elif idx == 2:
		mode_id = "MOTOCROSS"
		layout_idx = _mp_dist_opt.get_selected_id()
	else:
		mode_id = "CIRCUIT_GP"
		layout_idx = _mp_dist_opt.get_selected_id()
	var bet_mc := _mp_bet_opt.get_selected_id() if _mp_bet_opt else 0
	var payout_mode := _payout_id_to_mode(_mp_payout_opt.get_selected_id()) if _mp_payout_opt else "TOP_3"
	return {
		"mode_id": mode_id,
		"distance_m": dist_m,
		"layout_idx": layout_idx,
		"laps": laps,
		"bet_mc": bet_mc,
		"payout_mode": payout_mode,
	}


func _push_mp_room_settings_if_host() -> void:
	if not NetworkManager.is_host:
		return
	var sel := _read_mp_selection()
	if NetworkManager.transport_mode == NetworkManager.TransportMode.ENET:
		NetworkManager.enet_update_room_settings(sel["mode_id"], sel["distance_m"], sel["layout_idx"], sel["laps"], sel["bet_mc"], sel["payout_mode"])
	elif NetworkManager.is_cloud_transport():
		NetworkManager.cloud_update_room_settings(sel["mode_id"], sel["distance_m"], sel["layout_idx"], sel["laps"], sel["bet_mc"], sel["payout_mode"])


func _sync_dropdowns_to_network_config() -> void:
	if _mp_mode_opt == null or _mp_dist_opt == null or _mp_laps_opt == null:
		return
	var target_mode := 0
	if NetworkManager.active_mode_id == "DRAG_ROOM":
		target_mode = 1
	elif NetworkManager.active_mode_id == "MOTOCROSS":
		target_mode = 2
	elif NetworkManager.active_mode_id == "CIRCUIT_GP":
		target_mode = 3
	if _mp_mode_opt.selected != target_mode:
		_mp_mode_opt.selected = target_mode
		_sync_mp_selectors()
	if target_mode <= 1:
		for i in range(_mp_dist_opt.item_count):
			if _mp_dist_opt.get_item_id(i) == NetworkManager.selected_distance_m:
				_mp_dist_opt.selected = i
				break
	else:
		for i in range(_mp_dist_opt.item_count):
			if _mp_dist_opt.get_item_id(i) == NetworkManager.selected_layout_index:
				_mp_dist_opt.selected = i
				break
		for i in range(_mp_laps_opt.item_count):
			if _mp_laps_opt.get_item_id(i) == NetworkManager.selected_laps:
				_mp_laps_opt.selected = i
				break
	if _mp_bet_opt:
		var matched_bet := false
		for i in range(_mp_bet_opt.item_count):
			if _mp_bet_opt.get_item_id(i) == NetworkManager.selected_bet_mc:
				_mp_bet_opt.selected = i
				matched_bet = true
				break
		if not matched_bet:
			_mp_bet_opt.selected = 0
	if _mp_payout_opt:
		var target_pid := _payout_mode_to_id(NetworkManager.selected_payout_mode)
		for i in range(_mp_payout_opt.item_count):
			if _mp_payout_opt.get_item_id(i) == target_pid:
				_mp_payout_opt.selected = i
				break
	_update_bet_preview_label()


func _update_bet_preview_label() -> void:
	if _mp_pot_preview_lbl == null:
		return
	var sel := _read_mp_selection()
	var bet_mc: int = int(sel["bet_mc"])
	if bet_mc <= 0:
		_mp_pot_preview_lbl.text = "No Bet (Standard Match)"
		_mp_pot_preview_lbl.modulate = Color(0.68, 0.78, 0.88)
		return
	var n_players: int = NetworkManager.peers.size()
	var est_tag := ""
	if n_players <= 0:
		n_players = 2 if sel["mode_id"] == "DRAG_1V1" else (4 if sel["payout_mode"] == "TOP_4" else 3)
		est_tag = "Est "
	var pot: int = bet_mc * n_players
	var brk: Array[Dictionary] = NetworkManager.compute_payout_breakdown(pot, n_players, str(sel["payout_mode"]))
	var parts: Array[String] = []
	for row in brk:
		var rnk := int(row["rank"])
		var suffix := "st" if rnk == 1 else ("nd" if rnk == 2 else ("rd" if rnk == 3 else "th"))
		parts.append("%d%s %d (%d%%)" % [rnk, suffix, int(row["mc"]), int(row["pct"])])
	var low_mc := (bet_mc > GarageManager.local_mc_balance)
	_mp_pot_preview_lbl.text = "%s%dP Pot %d MC -> %s%s" % [
		est_tag, n_players, pot, " · ".join(parts), " [LOW MC!]" if low_mc else ""
	]
	_mp_pot_preview_lbl.modulate = Color(0.96, 0.40, 0.40) if low_mc else Color(0.45, 0.95, 0.60)


func _format_payout_summary_bbcode(bet_mc: int, player_count: int, payout_mode: String) -> String:
	if bet_mc <= 0:
		return "[color=#94a3b8]Free Match (No Bet Stake)[/color]"
	var n_players := maxi(1, player_count)
	var pot := bet_mc * n_players
	var brk := NetworkManager.compute_payout_breakdown(pot, n_players, payout_mode)
	var parts: Array[String] = []
	for row in brk:
		var rnk := int(row["rank"])
		var suffix := "st" if rnk == 1 else ("nd" if rnk == 2 else ("rd" if rnk == 3 else "th"))
		parts.append("[b]%d%s:[/b] %d MC (%d%%)" % [rnk, suffix, int(row["mc"]), int(row["pct"])])
	var bal_warn := "  [color=#f87171](Insufficient MC: You have %d MC)[/color]" % GarageManager.local_mc_balance if GarageManager.local_mc_balance < bet_mc else ""
	return "[color=#fbbf24]Bet: %d MC/rider · Total Pot (%dP): %d MC[/color] -> [color=#4ade80]%s[/color]%s" % [
		bet_mc, n_players, pot, "  |  ".join(parts), bal_warn
	]


func _format_mp_room_summary() -> String:
	var mode_id := NetworkManager.active_mode_id
	if mode_id == "DRAG_1V1":
		return "1v1 Drag Race (%dm)" % NetworkManager.selected_distance_m
	if mode_id == "DRAG_ROOM":
		return "Drag Room 4P (%dm)" % NetworkManager.selected_distance_m
	if mode_id == "MOTOCROSS":
		var mx_name := "Cordillera Ridge" if NetworkManager.selected_layout_index == 1 else "Pampanga Lahar MX"
		return "Motocross · %s (%d Laps)" % [mx_name, NetworkManager.selected_laps]
	var gp_name := "Batangas Speed Circuit" if NetworkManager.selected_layout_index == 1 else "Clark International GP"
	return "Circuit GP · %s (%d Laps)" % [gp_name, NetworkManager.selected_laps]


func _refresh_mp_ui() -> void:
	_refresh_public_rooms_ui()
	if _mp_roster_lbl == null:
		return
	var in_enet := (NetworkManager.transport_mode == NetworkManager.TransportMode.ENET)
	var in_cloud := NetworkManager.is_cloud_transport()
	var in_room_guest := (in_enet or in_cloud) and not NetworkManager.is_host
	if in_room_guest or in_cloud:
		_sync_dropdowns_to_network_config()
	else:
		_update_bet_preview_label()
	if _mp_mode_opt:
		_mp_mode_opt.disabled = in_room_guest
	if _mp_dist_opt:
		_mp_dist_opt.disabled = in_room_guest
	if _mp_laps_opt:
		_mp_laps_opt.disabled = in_room_guest
	if _mp_bet_opt:
		_mp_bet_opt.disabled = in_room_guest
	if _mp_payout_opt:
		_mp_payout_opt.disabled = in_room_guest

	if _mp_enet_ip_hint_lbl:
		var lan_ips := NetworkManager.get_local_lan_ips()
		_mp_enet_ip_hint_lbl.text = "Your Wi-Fi LAN IP(s): %s  (Port %d)" % [", ".join(lan_ips) if not lan_ips.is_empty() else "Not on Wi-Fi", NetworkManager.DEFAULT_ENET_PORT]

	var code_txt: String = NetworkManager.room_code if NetworkManager.room_code != "" else "—"
	var host_tag := ""
	if not NetworkManager.peers.is_empty():
		var host_key := "1" if in_enet else str(NetworkManager.cloud_room_state.get("hostUid", ""))
		if host_key != "" and NetworkManager.peers.has(host_key):
			host_tag = "  |  [b]Host:[/b] [color=#38bdf8]%s[/color]" % str(NetworkManager.peers[host_key].get("riderTag", "Host"))
	var header := "[b]Room:[/b] [color=#f97316]%s[/color]%s  |  [b]Event:[/b] %s  |  [b]Riders:[/b] %d\n" % [
		code_txt, host_tag, _format_mp_room_summary(), NetworkManager.peers.size()
	]
	var bet_summary := _format_payout_summary_bbcode(
		NetworkManager.selected_bet_mc,
		maxi(1, NetworkManager.peers.size()),
		NetworkManager.selected_payout_mode
	)
	if NetworkManager.peers.is_empty():
		var cloud_hint := "\n[color=#94a3b8]Pick mode, track & bet above, then tap Quick Match, Create Cloud Room, or enter a 6-char Room Code![/color]"
		var lan_hint := "\n[color=#94a3b8]Pick a race mode & bet above, then tap Create LAN Room (Host) or enter Host IP & Join LAN Room.[/color]"
		_mp_roster_lbl.text = header + bet_summary + cloud_hint
		if _mp_enet_roster_lbl:
			_mp_enet_roster_lbl.text = header + bet_summary + lan_hint
		_mp_enet_ready_state = false
		_mp_ready_state = false
	else:
		var my_key := NetworkManager.get_my_peer_key()
		var ready_count := 0
		var lines := header + bet_summary + "\n\n"
		for k in NetworkManager.peers.keys():
			var p: Dictionary = NetworkManager.peers[k]
			var is_p_ready := bool(p.get("ready", false))
			if is_p_ready:
				ready_count += 1
			if str(k) == my_key:
				if in_enet:
					_mp_enet_ready_state = is_p_ready
				elif in_cloud:
					_mp_ready_state = is_p_ready
			var r_badge := "[color=#4ade80]READY ✓[/color]" if is_p_ready else "[color=#fbbf24]NOT READY[/color]"
			var is_host_row := (str(k) == "1") if in_enet else (str(k) == str(NetworkManager.cloud_room_state.get("hostUid", "")))
			var role_tag := " [color=#38bdf8](HOST)[/color]" if is_host_row else ""
			lines += "• %s%s · Bike: %s · %s\n" % [
				str(p.get("riderTag", "Rider")),
				role_tag,
				str(p.get("bikeId", "kalye_125")),
				r_badge
			]
		if in_enet or in_cloud:
			if NetworkManager.peers.size() < 2:
				lines += "\n[color=#94a3b8]Waiting for at least 1 friend to join...[/color]"
			elif ready_count < NetworkManager.peers.size():
				lines += "\n[color=#fbbf24]Waiting for all riders to tap READY (%d/%d ready)...[/color]" % [ready_count, NetworkManager.peers.size()]
			else:
				lines += "\n[color=#4ade80]All riders READY! Launching race...[/color]"
		_mp_roster_lbl.text = lines
		if _mp_enet_roster_lbl:
			_mp_enet_roster_lbl.text = lines
	if _mp_ready_btn:
		_mp_ready_btn.disabled = (not in_cloud or NetworkManager.peers.is_empty())
		if _mp_ready_btn.disabled:
			_mp_ready_btn.text = "Click READY"
			_style_button(_mp_ready_btn, Color(0.16, 0.20, 0.28), Color(0.28, 0.34, 0.44))
		elif _mp_ready_state:
			_mp_ready_btn.text = "READY ✓ (Tap to Cancel)"
			_style_button(_mp_ready_btn, Color(0.14, 0.44, 0.26), Color(0.32, 0.90, 0.52))
		else:
			_mp_ready_btn.text = "Click READY to Start"
			_style_button(_mp_ready_btn, Color(0.62, 0.32, 0.06), Color(0.98, 0.64, 0.16))
	if _mp_start_btn:
		_mp_start_btn.disabled = (not in_cloud or not NetworkManager.is_host)
	if _mp_copy_code_btn:
		_mp_copy_code_btn.disabled = (not in_cloud or NetworkManager.room_code == "")
	if _mp_leave_btn:
		_mp_leave_btn.disabled = not in_cloud
	if _mp_enet_ready_btn:
		_mp_enet_ready_btn.disabled = (not in_enet or NetworkManager.peers.is_empty())
		if _mp_enet_ready_btn.disabled:
			_mp_enet_ready_btn.text = "Click READY"
			_style_button(_mp_enet_ready_btn, Color(0.16, 0.20, 0.28), Color(0.28, 0.34, 0.44))
		elif _mp_enet_ready_state:
			_mp_enet_ready_btn.text = "READY ✓ (Tap to Cancel)"
			_style_button(_mp_enet_ready_btn, Color(0.14, 0.44, 0.26), Color(0.32, 0.90, 0.52))
		else:
			_mp_enet_ready_btn.text = "Click READY to Start"
			_style_button(_mp_enet_ready_btn, Color(0.62, 0.32, 0.06), Color(0.98, 0.64, 0.16))
	if _mp_enet_start_btn:
		_mp_enet_start_btn.disabled = (not in_enet or not NetworkManager.is_host)


func _on_mp_launch_requested(cfg: Dictionary) -> void:
	_close_mp_modal()
	var mode_id := str(cfg.get("mode_id", "DRAG_1V1"))
	if mode_id == "DRAG_1V1" or mode_id == "DRAG_ROOM":
		get_tree().change_scene_to_file("res://scenes/drag/drag_strip.tscn")
	else:
		RaceSession.active_mode = RaceSession.RaceMode.MOTOCROSS if mode_id == "MOTOCROSS" else RaceSession.RaceMode.CIRCUIT_GP
		RaceSession.selected_layout_index = int(cfg.get("layout_idx", 0))
		RaceSession.selected_laps = int(cfg.get("laps", 3))
		get_tree().change_scene_to_file("res://scenes/racing/race_track.tscn")


func _format_part_stat_badges(part: BikePart) -> String:
	var tags: Array[String] = []
	if absf(part.displacement_delta_cc) >= 0.5:
		tags.append("%+.0fcc" % part.displacement_delta_cc)
	if absf(part.torque_delta_nm) >= 0.05:
		tags.append("%+.1f Nm" % part.torque_delta_nm)
	if absf(part.max_rpm_delta) >= 50.0:
		tags.append("%+.0f RPM" % part.max_rpm_delta)
	if absf(part.mass_delta_kg) >= 0.05:
		tags.append("%+.1f kg" % part.mass_delta_kg)
	if absf(part.grip_delta) >= 0.01:
		tags.append("%+.2f Grip" % part.grip_delta)
	if absf(part.brake_torque_delta_nm) >= 1.0:
		tags.append("%+.0f Nm Brake" % part.brake_torque_delta_nm)
	if absf(part.max_lean_delta_deg) >= 0.5:
		tags.append("%+.0f° Lean" % part.max_lean_delta_deg)
	if absf(part.final_drive_delta) >= 0.01:
		tags.append("%+.2f Ratio" % part.final_drive_delta)
	if absf(part.cvt_min_ratio_delta) >= 0.01:
		tags.append("%+.2f CVT" % part.cvt_min_ratio_delta)
	if absf(part.drag_cda_delta) >= 0.005:
		tags.append("%+.3f CdA" % part.drag_cda_delta)
	return " · ".join(tags)


# ==============================================================================
# MATCH LOGS TAB, GARAGE QUICK BUTTON & MOTORSPORT STUDIO THEME STYLING
# ==============================================================================
func _build_specs_match_logs_button() -> void:
	var specs_vbox := specs_label.get_parent()
	if specs_vbox == null:
		return
	_logs_quick_btn = Button.new()
	_logs_quick_btn.name = "MatchLogsQuickBtn"
	_logs_quick_btn.text = "Match Logs & History"
	_logs_quick_btn.custom_minimum_size = Vector2(0, 38)
	_logs_quick_btn.pressed.connect(func() -> void:
		_open_mp_modal(3)
	)
	specs_vbox.add_child(_logs_quick_btn)


func _refresh_match_logs_ui() -> void:
	if _match_logs_box == null:
		return
	for fid in _match_logs_filter_btns.keys():
		var fb: Button = _match_logs_filter_btns[fid]
		if str(fid) == _match_logs_filter:
			_style_button(fb, Color(0.92, 0.44, 0.10), Color(1.0, 0.68, 0.28))
		else:
			_style_button(fb, Color(0.13, 0.16, 0.22), Color(0.28, 0.35, 0.46))

	for c in _match_logs_box.get_children():
		c.queue_free()

	var all_logs := WalletManager.get_recent_match_logs(80)
	var total_cnt := all_logs.size()
	var win_cnt := 0
	var total_net := 0
	for item in all_logs:
		if bool(item.get("won", false)):
			win_cnt += 1
		total_net += int(item.get("netMc", 0))
	var win_pct := int(round(float(win_cnt) / float(maxi(1, total_cnt)) * 100.0)) if total_cnt > 0 else 0
	var net_s := ("+%d MC" % total_net) if total_net >= 0 else ("%d MC" % total_net)
	if _match_logs_summary_lbl:
		_match_logs_summary_lbl.text = "Races: %d   ·   Wins: %d (%d%%)   ·   Net Earnings: %s" % [total_cnt, win_cnt, win_pct, net_s]

	var filtered: Array[Dictionary] = []
	for item in all_logs:
		var m := str(item.get("mode", ""))
		if _match_logs_filter == "DRAG" and not m.begins_with("DRAG"):
			continue
		if _match_logs_filter == "TRACK" and m.begins_with("DRAG"):
			continue
		if _match_logs_filter == "MP" and m.ends_with("_SOLO"):
			continue
		filtered.append(item)

	if filtered.is_empty():
		var empty := Label.new()
		empty.text = "No races logged in this filter yet. Finish a Drag, Motocross, or Circuit GP race to record your telemetry & payouts!"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.modulate = Color(0.68, 0.76, 0.86)
		_match_logs_box.add_child(empty)
		return

	for entry in filtered:
		var won := bool(entry.get("won", false))
		var dq := bool(entry.get("falseStart", false))
		var rnk := int(entry.get("rank", 1))
		var p_cnt := int(entry.get("playerCount", 1))
		var border_col := Color(0.88, 0.28, 0.28) if dq else (Color(0.24, 0.84, 0.48) if won else Color(0.32, 0.42, 0.56))
		var bg_col := Color(0.08, 0.14, 0.12, 0.96) if won else Color(0.09, 0.11, 0.16, 0.96)
		var card := PanelContainer.new()
		_style_panel(card, bg_col, border_col, 8, 12, 8)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 3)
		card.add_child(cv)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 8)
		cv.add_child(top_r)

		var mode_txt := str(entry.get("mode", "DRAG_SOLO")).replace("_", " ")
		var rm_code := str(entry.get("roomCode", ""))
		var rm_tag := (" · Room %s" % rm_code) if rm_code != "" else ""
		var title_l := Label.new()
		title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_l.text = "%s — %s%s" % [mode_txt, str(entry.get("trackLabel", "Track")), rm_tag]
		title_l.add_theme_font_size_override("font_size", 14)
		title_l.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
		top_r.add_child(title_l)

		var badge_l := Label.new()
		badge_l.add_theme_font_size_override("font_size", 13)
		if dq:
			badge_l.text = "DQ (FALSE START)"
			badge_l.modulate = Color(0.98, 0.36, 0.36)
		elif won:
			badge_l.text = "WIN #1 / %d" % p_cnt
			badge_l.modulate = Color(0.32, 0.95, 0.55)
		else:
			badge_l.text = "P%d / %d" % [rnk, p_cnt]
			badge_l.modulate = Color(0.96, 0.72, 0.28)
		top_r.add_child(badge_l)

		var b_id := str(entry.get("bikeId", "kalye_125"))
		var b_spec: MotorcycleSpec = PartsCatalog.base_bikes.get(b_id, {}).get("spec") as MotorcycleSpec
		var bike_nm := b_spec.display_name if b_spec else b_id
		var et_s := float(entry.get("elapsedTimeS", 0.0))
		var spd := float(entry.get("trapSpeedKmh", 0.0))
		var time_str := ("%.3fs @ %.1f km/h" % [et_s, spd]) if not dq else "DQ"
		var bet_mc := int(entry.get("betMc", 0))
		var prize_mc := int(entry.get("prizeMc", 0))
		var net_mc := int(entry.get("netMc", 0))
		var net_tag := ("+%d" % net_mc) if net_mc >= 0 else str(net_mc)
		var econ_str := ("Bet %d MC -> Prize %d MC (Net %s)" % [bet_mc, prize_mc, net_tag]) if bet_mc > 0 else ("Reward +%d MC" % prize_mc)

		var sub_l := Label.new()
		sub_l.text = "Ride: %s  |  %s  |  %s\n%s" % [bike_nm, time_str, econ_str, str(entry.get("opponentsSummary", ""))]
		sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub_l.add_theme_font_size_override("font_size", 12)
		sub_l.modulate = Color(0.76, 0.84, 0.94)
		cv.add_child(sub_l)

		_match_logs_box.add_child(card)


func _sb(bg: Color, border: Color, bw: int = 1, cr: int = 8, px: int = 10, py: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(cr)
	s.content_margin_left = px
	s.content_margin_right = px
	s.content_margin_top = py
	s.content_margin_bottom = py
	return s


func _style_panel(panel: PanelContainer, bg: Color, border: Color, cr: int = 10, px: int = 12, py: int = 10) -> void:
	if panel == null:
		return
	panel.add_theme_stylebox_override("panel", _sb(bg, border, 1, cr, px, py))


func _style_button(btn: Button, bg: Color, border: Color, txt_col: Color = Color(0.96, 0.98, 1.0)) -> void:
	if btn == null:
		return
	btn.add_theme_stylebox_override("normal", _sb(bg, border, 1, 8, 12, 6))
	btn.add_theme_stylebox_override("hover", _sb(bg.lightened(0.10), border.lightened(0.12), 1, 8, 12, 6))
	btn.add_theme_stylebox_override("pressed", _sb(bg.darkened(0.12), border, 2, 8, 12, 6))
	btn.add_theme_stylebox_override("disabled", _sb(Color(0.10, 0.12, 0.16, 0.65), Color(0.20, 0.24, 0.30, 0.55), 1, 8, 12, 6))
	btn.add_theme_color_override("font_color", txt_col)
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	btn.add_theme_color_override("font_disabled_color", Color(0.50, 0.56, 0.66))


func _style_line_edit(le: LineEdit) -> void:
	if le == null:
		return
	le.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.10, 0.15), Color(0.26, 0.34, 0.46), 1, 7, 10, 6))
	le.add_theme_stylebox_override("focus", _sb(Color(0.10, 0.14, 0.20), Color(0.32, 0.72, 0.98), 2, 7, 10, 6))


func _style_option_btn(opt: OptionButton) -> void:
	if opt == null:
		return
	_style_button(opt, Color(0.12, 0.16, 0.22), Color(0.28, 0.36, 0.48))


func _apply_studio_theme() -> void:
	var specs_panel := get_node_or_null("RootControl/SpecsPanel") as PanelContainer
	var workshop_panel := get_node_or_null("RootControl/WorkshopPanel") as PanelContainer
	_style_panel(specs_panel, Color(0.06, 0.08, 0.12, 0.88), Color(0.24, 0.34, 0.48, 0.85), 12, 14, 12)
	_style_panel(workshop_panel, Color(0.06, 0.08, 0.12, 0.88), Color(0.24, 0.34, 0.48, 0.85), 12, 14, 12)
	_style_panel(warning_banner, Color(0.26, 0.08, 0.09, 0.95), Color(0.95, 0.32, 0.32), 10, 12, 8)

	_style_option_btn(bike_option)
	_style_option_btn(livery_option)
	_style_option_btn(_mp_mode_opt)
	_style_option_btn(_mp_dist_opt)
	_style_option_btn(_mp_laps_opt)
	_style_option_btn(_mp_bet_opt)
	_style_option_btn(_mp_payout_opt)
	_style_line_edit(preset_name_input)

	_style_button(_shop_btn, Color(0.56, 0.30, 0.08), Color(0.98, 0.62, 0.16))
	_style_button(_mp_btn, Color(0.12, 0.34, 0.58), Color(0.28, 0.72, 0.98))
	_style_button(_account_btn, Color(0.14, 0.22, 0.32), Color(0.32, 0.48, 0.68))
	_style_button(rev_btn, Color(0.48, 0.16, 0.12), Color(0.94, 0.34, 0.22))
	_style_button(drag_race_btn, Color(0.62, 0.28, 0.08), Color(0.98, 0.54, 0.14))
	_style_button(motocross_btn, Color(0.46, 0.28, 0.10), Color(0.88, 0.58, 0.20))
	_style_button(circuit_gp_btn, Color(0.12, 0.36, 0.56), Color(0.26, 0.76, 0.98))
	_style_button(test_ride_btn, Color(0.14, 0.38, 0.24), Color(0.28, 0.82, 0.46))

	_style_button(_logs_quick_btn, Color(0.14, 0.26, 0.40), Color(0.30, 0.62, 0.94))
	_style_button(stage_full_btn, Color(0.14, 0.18, 0.25), Color(0.30, 0.40, 0.54))
	_style_button(stage_partial_btn, Color(0.14, 0.18, 0.25), Color(0.30, 0.40, 0.54))
	_style_button(stage_stripped_btn, Color(0.14, 0.18, 0.25), Color(0.30, 0.40, 0.54))
	_style_button(zoom_in_btn, Color(0.14, 0.18, 0.24), Color(0.30, 0.38, 0.50))
	_style_button(zoom_out_btn, Color(0.14, 0.18, 0.24), Color(0.30, 0.38, 0.50))
	_style_button(reset_cam_btn, Color(0.14, 0.18, 0.24), Color(0.30, 0.38, 0.50))
	_style_button(save_preset_btn, Color(0.14, 0.34, 0.56), Color(0.28, 0.68, 0.98))
	_style_button(preset_drag_btn, Color(0.24, 0.18, 0.12), Color(0.78, 0.48, 0.18))
	_style_button(preset_mx_btn, Color(0.22, 0.18, 0.12), Color(0.74, 0.52, 0.20))
	_style_button(preset_circuit_btn, Color(0.12, 0.22, 0.32), Color(0.26, 0.62, 0.88))

	var touch_scroll_theme := TouchScrollHelper.build_touch_scrollbar_theme()
	var root_ctrl := get_node_or_null("RootControl") as Control
	if root_ctrl:
		root_ctrl.theme = touch_scroll_theme

	_style_button(slot_prev_btn, Color(0.14, 0.22, 0.34), Color(0.32, 0.60, 0.90))
	_style_button(slot_next_btn, Color(0.14, 0.22, 0.34), Color(0.32, 0.60, 0.90))
	_refresh_slot_button_styles()

	for dlg in [_shop_dialog, _account_dialog, _preview_buy_dialog]:
		if dlg:
			dlg.theme = touch_scroll_theme
			dlg.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.08, 0.12, 0.98), Color(0.24, 0.34, 0.48), 2, 12, 14, 12))
	if _mp_window:
		_mp_window.theme = touch_scroll_theme
		_style_panel(_mp_window, Color(0.05, 0.07, 0.11, 0.98), Color(0.26, 0.44, 0.68), 12, 12, 10)

