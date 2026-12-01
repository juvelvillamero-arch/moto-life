class_name LoginScreen
extends Control
## Simple Google Sign-In Screen for MOTO LIFE.
## Opens the Shared App URL in the user's browser and listens on 127.0.0.1
## so Google Sign-In returns directly to Godot without AI Studio proxy cookies
## blocking desktop/mobile HTTPRequest polling.

const WEB_PORTAL_URL: String = "https://ais-pre-lef5yvdvogwhifpikjmkz2-31543915213.asia-east1.run.app"
const GARAGE_SCENE_PATH: String = "res://scenes/garage/garage_workshop.tscn"
const LOOPBACK_PORTS: Array[int] = [48912, 48913, 48914, 48915, 48916, 48917]

var _signed_out_box: VBoxContainer
var _signed_in_box: VBoxContainer
var _google_signin_btn: Button
var _cancel_poll_btn: Button
var _offline_guest_btn: Button
var _manual_box: VBoxContainer
var _manual_toggle_btn: Button
var _json_input: LineEdit
var _feedback_lbl: Label
var _welcome_rider_lbl: Label
var _welcome_meta_lbl: Label
var _upgrade_cloud_btn: Button
var _enter_btn: Button
var _file_dialog: FileDialog

var _cta_style: StyleBoxFlat
var _cta_hover: StyleBoxFlat

var _loopback_server: TCPServer = null
var _loopback_clients: Array[Dictionary] = []
var _active_port: int = 0
var _auth_nonce: String = ""
var _waiting_browser_auth: bool = false


func _ready() -> void:
	_build_ui()
	AccountManager.account_changed.connect(_refresh_state)
	_refresh_state()


func _exit_tree() -> void:
	_stop_loopback_server()


func _process(_delta: float) -> void:
	if _waiting_browser_auth:
		_process_loopback_server()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		if _waiting_browser_auth:
			_process_loopback_server()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.043, 0.055, 0.078, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	TouchScrollHelper.attach(scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	center.add_child(margin)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 0)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.071, 0.090, 0.133, 1.0)
	card_style.border_color = Color(0.16, 0.20, 0.28, 1.0)
	card_style.border_width_left = 1
	card_style.border_width_top = 1
	card_style.border_width_right = 1
	card_style.border_width_bottom = 1
	card_style.corner_radius_top_left = 14
	card_style.corner_radius_top_right = 14
	card_style.corner_radius_bottom_left = 14
	card_style.corner_radius_bottom_right = 14
	card_style.content_margin_left = 28
	card_style.content_margin_top = 26
	card_style.content_margin_right = 28
	card_style.content_margin_bottom = 26
	card.add_theme_stylebox_override("panel", card_style)
	margin.add_child(card)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 14)
	card.add_child(root_vbox)

	var kicker := Label.new()
	kicker.text = "PHILIPPINES MOTORCYCLE SIMULATOR"
	kicker.modulate = Color(0.98, 0.45, 0.09, 1.0)
	kicker.add_theme_font_size_override("font_size", 12)
	root_vbox.add_child(kicker)

	var title := Label.new()
	title.text = "MOTO LIFE"
	title.add_theme_font_size_override("font_size", 34)
	title.modulate = Color(0.97, 0.98, 0.99, 1.0)
	root_vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Sign in with Google to save your bikes, wallet, friends, and play online."
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.modulate = Color(0.68, 0.74, 0.84, 1.0)
	root_vbox.add_child(subtitle)

	var divider := HSeparator.new()
	root_vbox.add_child(divider)

	_cta_style = StyleBoxFlat.new()
	_cta_style.bg_color = Color(0.92, 0.35, 0.05, 1.0)
	_cta_style.corner_radius_top_left = 8
	_cta_style.corner_radius_top_right = 8
	_cta_style.corner_radius_bottom_left = 8
	_cta_style.corner_radius_bottom_right = 8
	_cta_hover = _cta_style.duplicate() as StyleBoxFlat
	_cta_hover.bg_color = Color(0.98, 0.44, 0.12, 1.0)

	# --- STATE A: Clean 1-Button Google Sign-In ---
	_signed_out_box = VBoxContainer.new()
	_signed_out_box.add_theme_constant_override("separation", 12)
	root_vbox.add_child(_signed_out_box)

	_google_signin_btn = Button.new()
	_google_signin_btn.text = "SIGN IN WITH GOOGLE"
	_google_signin_btn.custom_minimum_size = Vector2(0, 54)
	_google_signin_btn.add_theme_font_size_override("font_size", 16)
	_google_signin_btn.add_theme_stylebox_override("normal", _cta_style)
	_google_signin_btn.add_theme_stylebox_override("hover", _cta_hover)
	_google_signin_btn.pressed.connect(_start_one_tap_google_signin)
	_signed_out_box.add_child(_google_signin_btn)

	_cancel_poll_btn = Button.new()
	_cancel_poll_btn.text = "Cancel"
	_cancel_poll_btn.custom_minimum_size = Vector2(0, 38)
	_cancel_poll_btn.visible = false
	_cancel_poll_btn.pressed.connect(func() -> void: _cancel_google_signin(true))
	_signed_out_box.add_child(_cancel_poll_btn)

	_offline_guest_btn = Button.new()
	_offline_guest_btn.text = "Play Offline (Local Garage & LAN Only)"
	_offline_guest_btn.custom_minimum_size = Vector2(0, 40)
	_offline_guest_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file(GARAGE_SCENE_PATH)
	)
	_signed_out_box.add_child(_offline_guest_btn)

	_manual_toggle_btn = Button.new()
	_manual_toggle_btn.text = "Advanced: Import Account File / JSON"
	_manual_toggle_btn.flat = true
	_manual_toggle_btn.modulate = Color(0.55, 0.62, 0.72, 1.0)
	_manual_toggle_btn.custom_minimum_size = Vector2(0, 28)
	_manual_toggle_btn.pressed.connect(func() -> void:
		_manual_box.visible = not _manual_box.visible
	)
	_signed_out_box.add_child(_manual_toggle_btn)

	_manual_box = VBoxContainer.new()
	_manual_box.add_theme_constant_override("separation", 8)
	_manual_box.visible = false
	_signed_out_box.add_child(_manual_box)

	_json_input = LineEdit.new()
	_json_input.placeholder_text = "Paste backup JSON here..."
	_json_input.custom_minimum_size = Vector2(0, 38)
	_manual_box.add_child(_json_input)

	var helper_row := HBoxContainer.new()
	helper_row.add_theme_constant_override("separation", 8)
	_manual_box.add_child(helper_row)

	var paste_btn := Button.new()
	paste_btn.text = "Paste"
	paste_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paste_btn.pressed.connect(func() -> void:
		var clip := DisplayServer.clipboard_get().strip_edges()
		if clip != "":
			_json_input.text = clip
	)
	helper_row.add_child(paste_btn)

	var import_file_btn := Button.new()
	import_file_btn.text = "Open .json File"
	import_file_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	import_file_btn.pressed.connect(func() -> void:
		_file_dialog.popup_centered_ratio(0.65)
	)
	helper_row.add_child(import_file_btn)

	var sign_in_btn := Button.new()
	sign_in_btn.text = "Import & Enter"
	sign_in_btn.pressed.connect(_on_manual_json_pressed)
	helper_row.add_child(sign_in_btn)

	# --- STATE B: Signed In ---
	_signed_in_box = VBoxContainer.new()
	_signed_in_box.add_theme_constant_override("separation", 12)
	root_vbox.add_child(_signed_in_box)

	var account_panel := PanelContainer.new()
	var acc_style := StyleBoxFlat.new()
	acc_style.bg_color = Color(0.043, 0.055, 0.078, 1.0)
	acc_style.border_color = Color(0.18, 0.45, 0.30, 0.8)
	acc_style.border_width_left = 1
	acc_style.border_width_top = 1
	acc_style.border_width_right = 1
	acc_style.border_width_bottom = 1
	acc_style.corner_radius_top_left = 8
	acc_style.corner_radius_top_right = 8
	acc_style.corner_radius_bottom_left = 8
	acc_style.corner_radius_bottom_right = 8
	acc_style.content_margin_left = 16
	acc_style.content_margin_top = 14
	acc_style.content_margin_right = 16
	acc_style.content_margin_bottom = 14
	account_panel.add_theme_stylebox_override("panel", acc_style)
	_signed_in_box.add_child(account_panel)

	var acc_vbox := VBoxContainer.new()
	acc_vbox.add_theme_constant_override("separation", 4)
	account_panel.add_child(acc_vbox)

	_welcome_rider_lbl = Label.new()
	_welcome_rider_lbl.add_theme_font_size_override("font_size", 18)
	_welcome_rider_lbl.modulate = Color(0.96, 0.98, 1.0, 1.0)
	acc_vbox.add_child(_welcome_rider_lbl)

	_welcome_meta_lbl = Label.new()
	_welcome_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_welcome_meta_lbl.modulate = Color(0.55, 0.88, 0.68, 1.0)
	acc_vbox.add_child(_welcome_meta_lbl)

	_upgrade_cloud_btn = Button.new()
	_upgrade_cloud_btn.text = "SIGN IN WITH GOOGLE (ENABLE CLOUD)"
	_upgrade_cloud_btn.custom_minimum_size = Vector2(0, 50)
	_upgrade_cloud_btn.add_theme_stylebox_override("normal", _cta_style)
	_upgrade_cloud_btn.add_theme_stylebox_override("hover", _cta_hover)
	_upgrade_cloud_btn.visible = false
	_upgrade_cloud_btn.pressed.connect(func() -> void:
		_signed_in_box.visible = false
		_signed_out_box.visible = true
		_start_one_tap_google_signin()
	)
	_signed_in_box.add_child(_upgrade_cloud_btn)

	_enter_btn = Button.new()
	_enter_btn.text = "ENTER GARAGE"
	_enter_btn.custom_minimum_size = Vector2(0, 50)
	_enter_btn.pressed.connect(_enter_garage)
	_signed_in_box.add_child(_enter_btn)

	var switch_btn := Button.new()
	switch_btn.text = "Switch Google Account"
	switch_btn.custom_minimum_size = Vector2(0, 38)
	switch_btn.pressed.connect(func() -> void:
		AccountManager.sign_out_to_guest()
		_set_feedback("Signed out.", Color(0.95, 0.76, 0.35))
	)
	_signed_in_box.add_child(switch_btn)

	_feedback_lbl = Label.new()
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_vbox.add_child(_feedback_lbl)

	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.filters = PackedStringArray(["*.json ; Rider Account JSON"])
	_file_dialog.file_selected.connect(_on_account_file_selected)
	add_child(_file_dialog)


func _start_one_tap_google_signin() -> void:
	_cancel_google_signin(false)
	_loopback_server = TCPServer.new()
	_active_port = 0
	for p in LOOPBACK_PORTS:
		if _loopback_server.listen(p, "127.0.0.1") == OK:
			_active_port = p
			break

	if _active_port == 0:
		_stop_loopback_server()
		_set_feedback("Could not start local sign-in listener. Please try again.", Color(0.96, 0.42, 0.42))
		return

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_auth_nonce = "%d_%d" % [int(Time.get_unix_time_from_system()), rng.randi_range(100000, 999999)]
	_waiting_browser_auth = true

	var portal_base := FirebaseClient.web_base_url if FirebaseClient.backend_reachable and FirebaseClient.web_base_url != "" else WEB_PORTAL_URL
	var login_url := "%s/?godot_port=%d&state=%s" % [portal_base, _active_port, _auth_nonce.uri_encode()]

	_google_signin_btn.disabled = true
	_google_signin_btn.text = "Waiting for Google Sign-In..."
	_cancel_poll_btn.visible = true
	_set_feedback("Sign in with Google in your browser, then return to this app — it will unlock automatically.", Color(0.45, 0.90, 0.65))
	OS.shell_open(login_url)


func _process_loopback_server() -> void:
	if _loopback_server == null:
		return

	while _loopback_server.is_connection_available():
		var peer: StreamPeerTCP = _loopback_server.take_connection()
		if peer != null:
			_loopback_clients.append({
				"peer": peer,
				"buf": PackedByteArray(),
				"created_ms": Time.get_ticks_msec(),
			})

	var keep: Array[Dictionary] = []
	var now_ms := Time.get_ticks_msec()
	for entry in _loopback_clients:
		var peer: StreamPeerTCP = entry["peer"]
		peer.poll()
		var st := peer.get_status()
		if st == StreamPeerTCP.STATUS_ERROR or st == StreamPeerTCP.STATUS_NONE:
			continue
		var avail := peer.get_available_bytes()
		if avail > 0:
			var chunk := peer.get_data(mini(avail, 65536))
			if int(chunk[0]) == OK:
				var bytes: PackedByteArray = chunk[1]
				var buf: PackedByteArray = entry["buf"]
				buf.append_array(bytes)
				entry["buf"] = buf

		var raw_str: String = (entry["buf"] as PackedByteArray).get_string_from_utf8()
		var header_end := raw_str.find("\r\n\r\n")
		if header_end == -1:
			if now_ms - int(entry["created_ms"]) < 4000:
				keep.append(entry)
			else:
				peer.disconnect_from_host()
			continue

		var head_block := raw_str.substr(0, header_end)
		var body_str := raw_str.substr(header_end + 4)
		var first_line := head_block.split("\r\n")[0]
		var parts := first_line.split(" ")
		var method := parts[0] if parts.size() >= 1 else "GET"
		var target := parts[1] if parts.size() >= 2 else "/"

		if method == "OPTIONS":
			_send_http_response(peer, "204 No Content", "text/plain", "")
			peer.disconnect_from_host()
			continue

		if method == "POST":
			var content_len := _extract_content_length(head_block)
			if body_str.to_utf8_buffer().size() < content_len and now_ms - int(entry["created_ms"]) < 4000:
				keep.append(entry)
				continue
			_handle_post_auth(peer, body_str)
			peer.disconnect_from_host()
			continue

		if method == "GET":
			_handle_get_auth(peer, target)
			peer.disconnect_from_host()
			continue

		_send_http_response(peer, "405 Method Not Allowed", "text/plain", "Method Not Allowed")
		peer.disconnect_from_host()

	_loopback_clients = keep


func _extract_content_length(head_block: String) -> int:
	for line in head_block.split("\r\n"):
		var lower := line.to_lower()
		if lower.begins_with("content-length:"):
			return int(line.substr(15).strip_edges())
	return 0


func _handle_post_auth(peer: StreamPeerTCP, body_str: String) -> void:
	var parsed: Variant = JSON.parse_string(body_str)
	if typeof(parsed) != TYPE_DICTIONARY:
		_send_http_response(peer, "400 Bad Request", "application/json", "{\"ok\":false}")
		return
	var d: Dictionary = parsed
	var state_val := str(d.get("state", ""))
	if state_val != "" and _auth_nonce != "" and state_val != _auth_nonce:
		_send_http_response(peer, "403 Forbidden", "application/json", "{\"ok\":false}")
		return
	var account_val: Variant = d.get("account", d)
	if typeof(account_val) != TYPE_DICTIONARY:
		_send_http_response(peer, "400 Bad Request", "application/json", "{\"ok\":false}")
		return
	var res := AccountManager.set_session_from_auth_handoff(account_val)
	if bool(res.get("ok", false)):
		_send_http_response(peer, "200 OK", "application/json", "{\"ok\":true}")
		_cancel_google_signin(false)
		_set_feedback(str(res.get("reason", "Signed in!")), Color(0.35, 0.92, 0.55))
		_enter_garage()
	else:
		_send_http_response(peer, "400 Bad Request", "application/json", "{\"ok\":false}")
		_set_feedback(str(res.get("reason", "Sign-in failed.")), Color(0.96, 0.42, 0.42))


func _handle_get_auth(peer: StreamPeerTCP, target: String) -> void:
	var q_idx := target.find("?")
	var params: Dictionary = {}
	if q_idx != -1:
		var query_str := target.substr(q_idx + 1)
		for pair in query_str.split("&"):
			var eq := pair.find("=")
			if eq != -1:
				var k := pair.substr(0, eq).uri_decode()
				var v := pair.substr(eq + 1).uri_decode()
				params[k] = v

	var state_val := str(params.get("state", ""))
	var data_raw := str(params.get("data", ""))
	if data_raw == "" or (_auth_nonce != "" and state_val != "" and state_val != _auth_nonce):
		_send_http_response(peer, "400 Bad Request", "text/html", "<html><body style='background:#0B0E14;color:#f8fafc;font-family:sans-serif;padding:32px'><h2>Sign-In Incomplete</h2><p>Please return to MOTO LIFE and tap Sign In with Google again.</p></body></html>")
		return

	var parsed: Variant = JSON.parse_string(data_raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		_send_http_response(peer, "400 Bad Request", "text/html", "<html><body style='background:#0B0E14;color:#f8fafc;font-family:sans-serif;padding:32px'><h2>Invalid Sign-In Data</h2></body></html>")
		return

	var res := AccountManager.set_session_from_auth_handoff(parsed)
	if bool(res.get("ok", false)):
		var html := "<html><head><meta name='viewport' content='width=device-width,initial-scale=1'></head><body style='background:#0B0E14;color:#f8fafc;font-family:sans-serif;display:flex;align-items:center;justify-content:center;min-height:100vh;margin:0;padding:24px'><div style='max-width:420px;background:#121722;border:1px solid #1e293b;border-radius:16px;padding:28px;text-align:center'><h2 style='color:#4ade80;margin-top:0'>Signed in to MOTO LIFE!</h2><p style='color:#cbd5e1;font-size:15px'>You can close this tab and switch back to the MOTO LIFE game now.</p></div></body></html>"
		_send_http_response(peer, "200 OK", "text/html; charset=utf-8", html)
		_cancel_google_signin(false)
		_set_feedback(str(res.get("reason", "Signed in!")), Color(0.35, 0.92, 0.55))
		_enter_garage()
	else:
		_send_http_response(peer, "400 Bad Request", "text/html", "<html><body style='background:#0B0E14;color:#f87171;font-family:sans-serif;padding:32px'><h2>Sign-In Failed</h2></body></html>")
		_set_feedback(str(res.get("reason", "Sign-in failed.")), Color(0.96, 0.42, 0.42))


func _send_http_response(peer: StreamPeerTCP, status_line: String, content_type: String, body_txt: String) -> void:
	var body_bytes := body_txt.to_utf8_buffer()
	var hdr := "HTTP/1.1 %s\r\n" % status_line
	hdr += "Content-Type: %s\r\n" % content_type
	hdr += "Content-Length: %d\r\n" % body_bytes.size()
	hdr += "Access-Control-Allow-Origin: *\r\n"
	hdr += "Access-Control-Allow-Methods: GET, POST, OPTIONS\r\n"
	hdr += "Access-Control-Allow-Headers: Content-Type\r\n"
	hdr += "Access-Control-Allow-Private-Network: true\r\n"
	hdr += "Connection: close\r\n\r\n"
	peer.put_data(hdr.to_utf8_buffer())
	if body_bytes.size() > 0:
		peer.put_data(body_bytes)


func _stop_loopback_server() -> void:
	for entry in _loopback_clients:
		var p: StreamPeerTCP = entry["peer"]
		if p != null:
			p.disconnect_from_host()
	_loopback_clients.clear()
	if _loopback_server != null:
		_loopback_server.stop()
		_loopback_server = null
	_active_port = 0


func _cancel_google_signin(show_msg: bool = true, custom_msg: String = "Google sign-in cancelled.") -> void:
	_waiting_browser_auth = false
	_auth_nonce = ""
	_stop_loopback_server()
	if _google_signin_btn:
		_google_signin_btn.disabled = false
		_google_signin_btn.text = "SIGN IN WITH GOOGLE"
	if _cancel_poll_btn:
		_cancel_poll_btn.visible = false
	if show_msg:
		_set_feedback(custom_msg, Color(0.95, 0.76, 0.35))


func _on_manual_json_pressed() -> void:
	var res: Dictionary = AccountManager.link_from_web_json(_json_input.text)
	if res["ok"]:
		_json_input.text = ""
		_set_feedback(str(res["reason"]), Color(0.35, 0.92, 0.55))
		_enter_garage()
	else:
		_set_feedback(str(res["reason"]), Color(0.96, 0.42, 0.42))


func _on_account_file_selected(file_path: String) -> void:
	var res: Dictionary = AccountManager.link_from_file_path(file_path)
	if res["ok"]:
		_set_feedback(str(res["reason"]), Color(0.35, 0.92, 0.55))
		_enter_garage()
	else:
		_set_feedback(str(res["reason"]), Color(0.96, 0.42, 0.42))


func _enter_garage() -> void:
	get_tree().change_scene_to_file(GARAGE_SCENE_PATH)


func _refresh_state() -> void:
	var signed_in := AccountManager.is_signed_in
	var cloud_ready := FirebaseClient.has_cloud_session()
	_signed_out_box.visible = not signed_in
	_signed_in_box.visible = signed_in
	if signed_in:
		_welcome_rider_lbl.text = "Welcome back, %s" % AccountManager.rider_tag
		if cloud_ready:
			_welcome_meta_lbl.text = "Player ID: %s  ·  %s\nCloud Connected" % [AccountManager.player_id, AccountManager.email]
			_welcome_meta_lbl.modulate = Color(0.42, 0.92, 0.62, 1.0)
			_upgrade_cloud_btn.visible = false
			_enter_btn.text = "ENTER GARAGE"
			_enter_btn.add_theme_stylebox_override("normal", _cta_style)
			_enter_btn.add_theme_stylebox_override("hover", _cta_hover)
		else:
			_welcome_meta_lbl.text = "Player ID: %s  ·  %s\nOffline Save — Sign in with Google once to connect Cloud" % [AccountManager.player_id, AccountManager.email]
			_welcome_meta_lbl.modulate = Color(0.98, 0.75, 0.30, 1.0)
			_upgrade_cloud_btn.visible = true
			_enter_btn.text = "ENTER GARAGE (OFFLINE)"
			_enter_btn.remove_theme_stylebox_override("normal")
			_enter_btn.remove_theme_stylebox_override("hover")


func _set_feedback(msg: String, col: Color) -> void:
	if _feedback_lbl:
		_feedback_lbl.text = msg
		_feedback_lbl.modulate = col
