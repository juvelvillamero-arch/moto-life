extends Node
## Phase 5 Rider Account Manager for MOTO LIFE.
## Manages persistent Rider Identity (Player ID, Rider Callsign, Google Account Link),
## and exports/imports account & garage sync payloads with the Web Account Portal.

signal account_changed

const ACCOUNT_PATH: String = "user://moto_life_account.json"

var is_signed_in: bool = false
var uid: String = ""
var player_id: String = ""
var rider_tag: String = "Manila Rider"
var email: String = ""
var provider: String = "guest"
var id_token: String = ""
var refresh_token: String = ""
var token_expires_unix: int = 0


func _ready() -> void:
	load_account()
	if player_id == "":
		player_id = _generate_guest_id()
		save_account()


func _generate_guest_id() -> String:
	var chars := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var part1 := ""
	var part2 := ""
	for _i in range(4):
		part1 += chars[rng.randi_range(0, chars.length() - 1)]
		part2 += chars[rng.randi_range(0, chars.length() - 1)]
	return "ML-%s-%s" % [part1, part2]


func link_from_web_json(raw_text: String) -> Dictionary:
	var trimmed: String = raw_text.strip_edges()
	if trimmed == "":
		return {"ok": false, "reason": "Paste your Rider Account JSON from the MOTO LIFE Web Account tab."}
	var parsed: Variant = JSON.parse_string(trimmed)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "reason": "Invalid account JSON format."}
	var data: Dictionary = parsed
	var p_id: String = str(data.get("playerId", "")).strip_edges()
	var u_id: String = str(data.get("uid", "")).strip_edges()
	var r_tag: String = str(data.get("riderTag", "")).strip_edges()
	var mail: String = str(data.get("email", "")).strip_edges()
	if p_id == "" or u_id == "" or r_tag == "":
		return {"ok": false, "reason": "Missing uid, playerId, or riderTag in account payload."}

	is_signed_in = true
	uid = u_id
	player_id = p_id
	rider_tag = r_tag.substr(0, 24)
	email = mail
	provider = "google"

	var tok_id: String = str(data.get("idToken", "")).strip_edges()
	var tok_ref: String = str(data.get("refreshToken", "")).strip_edges()
	var has_cloud_tokens: bool = (tok_id != "" or tok_ref != "")
	if tok_id != "":
		id_token = tok_id
		token_expires_unix = int(Time.get_unix_time_from_system()) + 3300
	if tok_ref != "":
		refresh_token = tok_ref

	var changed_garage: bool = false
	if data.has("ownedBikes") and typeof(data["ownedBikes"]) == TYPE_ARRAY:
		for b_item in data["ownedBikes"]:
			var b_str: String = str(b_item)
			if PartsCatalog.base_bikes.has(b_str) and not GarageManager.owned_bikes.has(b_str):
				GarageManager.owned_bikes.append(b_str)
				if not GarageManager.bike_configs.has(b_str):
					GarageManager.bike_configs[b_str] = GarageManager._create_default_config(b_str)
				changed_garage = true
	if data.has("ownedParts") and typeof(data["ownedParts"]) == TYPE_ARRAY:
		for p_item in data["ownedParts"]:
			var p_str: String = str(p_item)
			if PartsCatalog.parts.has(p_str) and not GarageManager.owned_parts.has(p_str):
				GarageManager.owned_parts.append(p_str)
				changed_garage = true
	if data.has("activeBikeId"):
		var bike_id: String = str(data["activeBikeId"])
		if GarageManager.owned_bikes.has(bike_id):
			GarageManager.set_active_bike(bike_id)
	if data.has("syncedTxIds") and typeof(data["syncedTxIds"]) == TYPE_ARRAY:
		WalletManager.mark_synced_ids(data["syncedTxIds"])
	if data.has("mcBalance"):
		var cloud_mc: int = int(data["mcBalance"])
		if cloud_mc >= 0 and (has_cloud_tokens or WalletManager.get_pending_offline_transactions().is_empty()):
			if cloud_mc != GarageManager.local_mc_balance:
				GarageManager.local_mc_balance = cloud_mc
				changed_garage = true
	if changed_garage:
		GarageManager.save_garage()
		GarageManager.garage_changed.emit()

	save_account()
	account_changed.emit()
	if has_cloud_tokens:
		FirebaseClient.sync_all()
		return {"ok": true, "reason": "Cloud Connected: %s (%s)" % [rider_tag, player_id]}
	return {"ok": true, "reason": "Linked locally as %s (%s) — missing Cloud tokens (use Connect Cloud for Firestore)." % [rider_tag, player_id]}


func set_session_from_auth_handoff(data: Dictionary) -> Dictionary:
	var p_id: String = str(data.get("playerId", "")).strip_edges()
	var u_id: String = str(data.get("uid", "")).strip_edges()
	var r_tag: String = str(data.get("riderTag", "")).strip_edges()
	var mail: String = str(data.get("email", "")).strip_edges()
	var tok_id: String = str(data.get("idToken", "")).strip_edges()
	var tok_ref: String = str(data.get("refreshToken", "")).strip_edges()
	if p_id == "" or u_id == "" or tok_id == "" or tok_ref == "":
		return {"ok": false, "reason": "Incomplete Google sign-in credentials returned from portal."}
	if r_tag == "":
		r_tag = "Manila Rider"

	is_signed_in = true
	uid = u_id
	player_id = p_id
	rider_tag = r_tag.substr(0, 24)
	email = mail
	provider = "google"
	id_token = tok_id
	refresh_token = tok_ref
	token_expires_unix = int(Time.get_unix_time_from_system()) + 3300

	var changed_garage: bool = false
	if data.has("ownedBikes") and typeof(data["ownedBikes"]) == TYPE_ARRAY:
		for b_item in data["ownedBikes"]:
			var b_str: String = str(b_item)
			if PartsCatalog.base_bikes.has(b_str) and not GarageManager.owned_bikes.has(b_str):
				GarageManager.owned_bikes.append(b_str)
				if not GarageManager.bike_configs.has(b_str):
					GarageManager.bike_configs[b_str] = GarageManager._create_default_config(b_str)
				changed_garage = true
	if data.has("ownedParts") and typeof(data["ownedParts"]) == TYPE_ARRAY:
		for p_item in data["ownedParts"]:
			var p_str: String = str(p_item)
			if PartsCatalog.parts.has(p_str) and not GarageManager.owned_parts.has(p_str):
				GarageManager.owned_parts.append(p_str)
				changed_garage = true
	if data.has("activeBikeId"):
		var bike_id: String = str(data["activeBikeId"])
		if GarageManager.owned_bikes.has(bike_id):
			GarageManager.active_bike_id = bike_id
			changed_garage = true
	if data.has("mcBalance"):
		var cloud_mc: int = int(data["mcBalance"])
		if cloud_mc >= 0:
			GarageManager.local_mc_balance = cloud_mc
			changed_garage = true
	if changed_garage:
		GarageManager.save_garage()
		GarageManager.garage_changed.emit()

	save_account()
	account_changed.emit()
	FirebaseClient.sync_all()
	return {"ok": true, "reason": "Signed in as %s (%s)" % [rider_tag, player_id]}


func link_from_file_path(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {"ok": false, "reason": "Selected account file does not exist."}
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		return {"ok": false, "reason": "Unable to read selected account file."}
	var content := f.get_as_text()
	f.close()
	return link_from_web_json(content)


func build_sync_export_json() -> String:
	var best_402: Dictionary = DragRecords.get_best(402)
	var pending: Array[Dictionary] = WalletManager.get_pending_offline_transactions()
	var payload := {
		"playerId": player_id,
		"riderTag": rider_tag,
		"activeBikeId": GarageManager.active_bike_id,
		"mcBalance": GarageManager.local_mc_balance,
		"ownedBikes": GarageManager.owned_bikes,
		"ownedParts": GarageManager.owned_parts,
		"bestDrag402s": float(best_402.get("et_s", 0.0)),
		"dragRecords": DragRecords.best_by_distance,
		"pendingLedger": pending,
	}
	return JSON.stringify(payload)


func sign_out_to_guest() -> void:
	is_signed_in = false
	uid = ""
	email = ""
	provider = "guest"
	id_token = ""
	refresh_token = ""
	token_expires_unix = 0
	rider_tag = "Manila Rider"
	player_id = _generate_guest_id()
	save_account()
	NetworkManager.disconnect_all()
	account_changed.emit()


func save_account() -> void:
	var payload := {
		"is_signed_in": is_signed_in,
		"uid": uid,
		"player_id": player_id,
		"rider_tag": rider_tag,
		"email": email,
		"provider": provider,
		"id_token": id_token,
		"refresh_token": refresh_token,
		"token_expires_unix": token_expires_unix,
	}
	var f := FileAccess.open(ACCOUNT_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()


func load_account() -> void:
	if not FileAccess.file_exists(ACCOUNT_PATH):
		return
	var f := FileAccess.open(ACCOUNT_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	uid = str(data.get("uid", "")).strip_edges()
	player_id = str(data.get("player_id", "")).strip_edges()
	rider_tag = str(data.get("rider_tag", "Manila Rider")).strip_edges()
	email = str(data.get("email", "")).strip_edges()
	provider = str(data.get("provider", "guest")).strip_edges()
	id_token = str(data.get("id_token", "")).strip_edges()
	refresh_token = str(data.get("refresh_token", "")).strip_edges()
	token_expires_unix = int(data.get("token_expires_unix", 0))
	is_signed_in = bool(data.get("is_signed_in", false)) and uid != "" and player_id != "" and provider == "google"

