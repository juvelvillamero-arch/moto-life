extends Node
## Direct Firebase Auth Token & Cloud Firestore REST v1 Client for Godot 4.
## Enables Wallet, PHP Load Requests, Dealership/Parts Purchases, Daily Bonus,
## Exact-Key Player Directory, and Friends inside Godot 4 with full Firestore security rules enforcement.

signal cloud_synced(ok: bool, message: String)
signal rate_config_updated(cfg: Dictionary)
signal load_requests_updated(items: Array)
signal friends_updated
signal friend_lookup_result(found: bool, profile: Dictionary, message: String)
signal action_feedback(ok: bool, message: String)

const DEFAULT_PROJECT_ID: String = "tuned-tape-lv9wh"
const DEFAULT_DATABASE_ID: String = "ai-studio-motolifegodot4en-cdf4f0c2-45be-464e-ab76-7a03ed190ebf"
const DEFAULT_API_KEY: String = "AIzaSyDoFxoR9UIOwtJbMBGS2MnQ8xnK839qDS8"
const DEFAULT_WEB_URL: String = "https://ais-pre-lef5yvdvogwhifpikjmkz2-31543915213.asia-east1.run.app"
const CANDIDATE_WEB_URLS: Array[String] = [
	"https://ais-pre-lef5yvdvogwhifpikjmkz2-31543915213.asia-east1.run.app",
	"http://127.0.0.1:3000",
]

var project_id: String = DEFAULT_PROJECT_ID
var database_id: String = DEFAULT_DATABASE_ID
var api_key: String = DEFAULT_API_KEY
var web_base_url: String = DEFAULT_WEB_URL
var backend_reachable: bool = false

var active_rate_config: Dictionary = {
	"activeVersionId": "rate_v1",
	"versionNumber": 1,
	"phpToMcRate": 100,
	"minLoadPhp": 50,
	"maxLoadPhp": 5000,
}
var my_load_requests: Array[Dictionary] = []
var cloud_ledger: Array[Dictionary] = []
var friends_list: Array[Dictionary] = []
var incoming_friend_requests: Array[Dictionary] = []
var outgoing_friend_requests: Array[Dictionary] = []
var is_syncing: bool = false
var last_sync_unix: int = 0
var _wallet_queue: Array[Dictionary] = []
var _wallet_commit_busy: bool = false


func _ready() -> void:
	_fetch_public_config()
	if AccountManager.is_signed_in and (AccountManager.refresh_token != "" or AccountManager.id_token != ""):
		call_deferred("sync_all")


func _docs_base_url() -> String:
	return "https://firestore.googleapis.com/v1/projects/%s/databases/%s/documents" % [project_id, database_id]


func _doc_resource_path(rel_path: String) -> String:
	return "projects/%s/databases/%s/documents/%s" % [project_id, database_id, rel_path]


func _fetch_public_config() -> void:
	probe_reachable_web_url(func(_ok: bool, _url: String) -> void: pass)


func probe_reachable_web_url(cb: Callable) -> void:
	_probe_candidate_at(0, cb)


func _probe_candidate_at(idx: int, cb: Callable) -> void:
	if idx >= CANDIDATE_WEB_URLS.size():
		backend_reachable = false
		cb.call(false, "")
		return
	var candidate := CANDIDATE_WEB_URLS[idx]
	_http_raw(HTTPClient.METHOD_GET, "%s/api/config/public" % candidate, PackedStringArray(), "", func(res: Dictionary) -> void:
		if bool(res.get("ok", false)) and typeof(res.get("data")) == TYPE_DICTIONARY:
			var d: Dictionary = res["data"]
			if str(d.get("projectId", "")) != "":
				web_base_url = candidate
				backend_reachable = true
				project_id = str(d["projectId"])
				if str(d.get("firestoreDatabaseId", "")) != "":
					database_id = str(d["firestoreDatabaseId"])
				if str(d.get("apiKey", "")) != "":
					api_key = str(d["apiKey"])
				var ws_preset := str(d.get("wsPreset", ""))
				if ws_preset != "":
					NetworkManager.cloud_ws_url = ws_preset
				cb.call(true, candidate)
				return
		_probe_candidate_at(idx + 1, cb)
	, 5.0)


func has_cloud_session() -> bool:
	return AccountManager.is_signed_in and AccountManager.uid != "" and (AccountManager.id_token != "" or AccountManager.refresh_token != "")


func ensure_valid_token(cb: Callable) -> void:
	if not AccountManager.is_signed_in or AccountManager.uid == "":
		cb.call(false)
		return
	var now_s: int = int(Time.get_unix_time_from_system())
	if AccountManager.id_token != "" and now_s < AccountManager.token_expires_unix - 90:
		cb.call(true)
		return
	if AccountManager.refresh_token == "":
		cb.call(false)
		return

	var url := "https://securetoken.googleapis.com/v1/token?key=%s" % api_key
	var body := "grant_type=refresh_token&refresh_token=%s" % AccountManager.refresh_token.uri_encode()
	var headers := PackedStringArray(["Content-Type: application/x-www-form-urlencoded"])
	_http_raw(HTTPClient.METHOD_POST, url, headers, body, func(res: Dictionary) -> void:
		if not bool(res.get("ok", false)) or typeof(res.get("data")) != TYPE_DICTIONARY:
			cb.call(false)
			return
		var d: Dictionary = res["data"]
		var next_id := str(d.get("id_token", ""))
		var next_ref := str(d.get("refresh_token", AccountManager.refresh_token))
		var exp_sec := int(d.get("expires_in", 3600))
		if next_id == "":
			cb.call(false)
			return
		AccountManager.id_token = next_id
		AccountManager.refresh_token = next_ref
		AccountManager.token_expires_unix = int(Time.get_unix_time_from_system()) + exp_sec
		AccountManager.save_account()
		cb.call(true)
	)


func sync_all() -> void:
	if not has_cloud_session():
		cloud_synced.emit(false, "Sign in with Google to enable cloud sync.")
		return
	if is_syncing:
		return
	is_syncing = true

	ensure_valid_token(func(token_ok: bool) -> void:
		if not token_ok:
			is_syncing = false
			cloud_synced.emit(false, "Google session expired. Sign in again to refresh.")
			return

		var my_uid := AccountManager.uid
		# 1. Fetch players_private/{uid}
		_fs_get("players_private/%s" % my_uid, func(priv_res: Dictionary) -> void:
			if bool(priv_res.get("ok", false)) and typeof(priv_res.get("doc")) == TYPE_DICTIONARY:
				var pdata: Dictionary = priv_res["doc"]
				var cloud_mc: int = int(pdata.get("mcBalance", GarageManager.local_mc_balance))
				var changed_g := false
				if cloud_mc >= 0 and cloud_mc != GarageManager.local_mc_balance:
					GarageManager.local_mc_balance = cloud_mc
					changed_g = true
				var cbikes: Variant = pdata.get("ownedBikes", [])
				if typeof(cbikes) == TYPE_ARRAY:
					for b_raw in cbikes:
						var b_id := str(b_raw)
						if PartsCatalog.base_bikes.has(b_id) and not GarageManager.owned_bikes.has(b_id):
							GarageManager.owned_bikes.append(b_id)
							if not GarageManager.bike_configs.has(b_id):
								GarageManager.bike_configs[b_id] = GarageManager._create_default_config(b_id)
							changed_g = true
				if changed_g:
					GarageManager.save_garage()
					GarageManager.garage_changed.emit()

			# 2. Fetch players_public/{uid} & ensure player_directory
			_fs_get("players_public/%s" % my_uid, func(pub_res: Dictionary) -> void:
				if bool(pub_res.get("ok", false)) and typeof(pub_res.get("doc")) == TYPE_DICTIONARY:
					var pub_d: Dictionary = pub_res["doc"]
					var c_pid := str(pub_d.get("playerId", AccountManager.player_id))
					var c_tag := str(pub_d.get("riderTag", AccountManager.rider_tag))
					var c_bike := str(pub_d.get("activeBikeId", GarageManager.active_bike_id))
					var acc_dirty := false
					if c_pid != "" and c_pid != AccountManager.player_id:
						AccountManager.player_id = c_pid
						acc_dirty = true
					if c_tag != "" and c_tag != AccountManager.rider_tag:
						AccountManager.rider_tag = c_tag
						acc_dirty = true
					if acc_dirty:
						AccountManager.save_account()
						AccountManager.account_changed.emit()
					if PartsCatalog.base_bikes.has(c_bike) and GarageManager.owned_bikes.has(c_bike) and c_bike != GarageManager.active_bike_id:
						GarageManager.active_bike_id = c_bike
						GarageManager.save_garage()
						GarageManager.active_bike_changed.emit(c_bike)
						GarageManager.garage_changed.emit()
					_ensure_player_directory_entry(c_pid, c_tag, GarageManager.active_bike_id)

				# 3. Fetch inventory, active rate config, load requests, ledger, match logs, and friends
				_fetch_inventory()
				_fetch_active_rate_config()
				_fetch_my_load_requests()
				_fetch_cloud_ledger()
				_fetch_match_logs()
				refresh_friends()
				is_syncing = false
				last_sync_unix = int(Time.get_unix_time_from_system())
				cloud_synced.emit(true, "Synced with MOTO LIFE Cloud")
			)
		)
	)


func _ensure_player_directory_entry(p_id: String, r_tag: String, bike_id: String) -> void:
	if p_id == "" or not p_id.begins_with("ML-"):
		return
	_fs_get("player_directory/%s" % p_id, func(res: Dictionary) -> void:
		if bool(res.get("ok", false)):
			return
		if int(res.get("code", 0)) == 404:
			var write := {
				"update": {
					"name": _doc_resource_path("player_directory/%s" % p_id),
					"fields": {
						"playerId": _to_fs_value(p_id),
						"uid": _to_fs_value(AccountManager.uid),
						"riderTag": _to_fs_value(r_tag),
						"activeBikeId": _to_fs_value(bike_id),
					},
				},
				"updateTransforms": [
					{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"}
				],
			}
			_fs_commit([write], func(_r: Dictionary) -> void: pass)
	)


func _fetch_inventory() -> void:
	var uid := AccountManager.uid
	var sq := {
		"from": [{"collectionId": "inventory"}],
		"where": {
			"fieldFilter": {
				"field": {"fieldPath": "uid"},
				"op": "EQUAL",
				"value": _to_fs_value(uid),
			}
		},
		"limit": 300,
	}
	_fs_run_query("players_private/%s" % uid, sq, func(res: Dictionary) -> void:
		if not bool(res.get("ok", false)):
			return
		var rows: Array = res.get("docs", [])
		var changed := false
		for item in rows:
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var d: Dictionary = item
			var kind := str(d.get("itemKind", ""))
			var iid := str(d.get("itemId", ""))
			if kind == "BIKE" and PartsCatalog.base_bikes.has(iid) and not GarageManager.owned_bikes.has(iid):
				GarageManager.owned_bikes.append(iid)
				if not GarageManager.bike_configs.has(iid):
					GarageManager.bike_configs[iid] = GarageManager._create_default_config(iid)
				changed = true
			elif kind == "PART" and PartsCatalog.parts.has(iid) and not GarageManager.owned_parts.has(iid):
				GarageManager.owned_parts.append(iid)
				changed = true
		if changed:
			GarageManager.save_garage()
			GarageManager.garage_changed.emit()
	)


func _fetch_active_rate_config() -> void:
	_fs_get("economy_config/active", func(res: Dictionary) -> void:
		if not bool(res.get("ok", false)) or typeof(res.get("doc")) != TYPE_DICTIONARY:
			return
		active_rate_config = res["doc"]
		rate_config_updated.emit(active_rate_config)
	)


func _fetch_my_load_requests() -> void:
	var uid := AccountManager.uid
	var sq := {
		"from": [{"collectionId": "load_requests"}],
		"where": {
			"fieldFilter": {
				"field": {"fieldPath": "uid"},
				"op": "EQUAL",
				"value": _to_fs_value(uid),
			}
		},
		"limit": 30,
	}
	_fs_run_query("", sq, func(res: Dictionary) -> void:
		if not bool(res.get("ok", false)):
			return
		my_load_requests.clear()
		for item in res.get("docs", []):
			if typeof(item) == TYPE_DICTIONARY:
				my_load_requests.append(item)
		my_load_requests.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return str(a.get("createdAt", "")) > str(b.get("createdAt", ""))
		)
		load_requests_updated.emit(my_load_requests)
	)


func _fetch_cloud_ledger() -> void:
	var uid := AccountManager.uid
	var sq := {
		"from": [{"collectionId": "mc_ledger"}],
		"where": {
			"fieldFilter": {
				"field": {"fieldPath": "uid"},
				"op": "EQUAL",
				"value": _to_fs_value(uid),
			}
		},
		"limit": 30,
	}
	_fs_run_query("players_private/%s" % uid, sq, func(res: Dictionary) -> void:
		if not bool(res.get("ok", false)):
			return
		cloud_ledger.clear()
		var ack_ids: Array = []
		for item in res.get("docs", []):
			if typeof(item) == TYPE_DICTIONARY:
				cloud_ledger.append(item)
				ack_ids.append(str(item.get("txId", "")))
		cloud_ledger.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return str(a.get("createdAt", "")) > str(b.get("createdAt", ""))
		)
		if not ack_ids.is_empty():
			WalletManager.mark_synced_ids(ack_ids)
	)


func _fetch_match_logs() -> void:
	if not has_cloud_session():
		return
	var uid := AccountManager.uid
	var sq := {
		"from": [{"collectionId": "match_logs"}],
		"where": {
			"fieldFilter": {
				"field": {"fieldPath": "uid"},
				"op": "EQUAL",
				"value": _to_fs_value(uid),
			}
		},
		"limit": 45,
	}
	_fs_run_query("players_private/%s" % uid, sq, func(res: Dictionary) -> void:
		if not bool(res.get("ok", false)):
			return
		var docs: Array = res.get("docs", [])
		if not docs.is_empty():
			WalletManager.merge_cloud_match_logs(docs)
	)


func save_cloud_match_log(entry: Dictionary) -> void:
	if not has_cloud_session() or entry.is_empty():
		return
	var match_id := str(entry.get("matchId", "")).strip_edges()
	var player_id := AccountManager.player_id
	if match_id.length() < 4 or not player_id.begins_with("ML-"):
		return
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			return
		var uid := AccountManager.uid
		var bike_id := str(entry.get("bikeId", "kalye_125"))
		if not PartsCatalog.base_bikes.has(bike_id):
			bike_id = "kalye_125"
		var track_lbl := str(entry.get("trackLabel", "Drag Strip")).strip_edges().substr(0, 64)
		if track_lbl.length() < 2:
			track_lbl = "Race Track"
		var opp_sum := str(entry.get("opponentsSummary", "AI Field")).strip_edges().substr(0, 160)
		if opp_sum.is_empty():
			opp_sum = "AI Field"

		var writes: Array[Dictionary] = [
			{
				"currentDocument": {"exists": false},
				"update": {
					"name": _doc_resource_path("players_private/%s/match_logs/%s" % [uid, match_id]),
					"fields": {
						"matchId": _to_fs_value(match_id),
						"uid": _to_fs_value(uid),
						"playerId": _to_fs_value(player_id),
						"mode": _to_fs_value(str(entry.get("mode", "DRAG_SOLO")).substr(0, 24)),
						"trackLabel": _to_fs_value(track_lbl),
						"bikeId": _to_fs_value(bike_id),
						"roomCode": _to_fs_value(str(entry.get("roomCode", "")).substr(0, 16)),
						"rank": _to_fs_value(clampi(int(entry.get("rank", 1)), 1, 16)),
						"playerCount": _to_fs_value(clampi(int(entry.get("playerCount", 1)), 1, 16)),
						"won": _to_fs_value(bool(entry.get("won", false))),
						"falseStart": _to_fs_value(bool(entry.get("falseStart", false))),
						"elapsedTimeS": _to_fs_value(clampf(float(entry.get("elapsedTimeS", 0.0)), 0.0, 3600.0)),
						"trapSpeedKmh": _to_fs_value(clampf(float(entry.get("trapSpeedKmh", 0.0)), 0.0, 400.0)),
						"betMc": _to_fs_value(clampi(int(entry.get("betMc", 0)), 0, 500000)),
						"prizeMc": _to_fs_value(clampi(int(entry.get("prizeMc", 0)), 0, 2000000)),
						"netMc": _to_fs_value(clampi(int(entry.get("netMc", 0)), -500000, 2000000)),
						"opponentsSummary": _to_fs_value(opp_sum),
					},
				},
				"updateTransforms": [
					{"fieldPath": "createdAt", "setToServerValue": "REQUEST_TIME"},
				],
			}
		]
		_fs_commit(writes, func(c_res: Dictionary) -> void:
			if bool(c_res.get("ok", false)):
				WalletManager.mark_match_log_synced(match_id)
		)
	)


func patch_cloud_match_log_settlement(entry: Dictionary) -> void:
	if not has_cloud_session() or entry.is_empty():
		return
	var match_id := str(entry.get("matchId", "")).strip_edges()
	if match_id.length() < 4:
		return
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			return
		var uid := AccountManager.uid
		var opp_sum := str(entry.get("opponentsSummary", "Multiplayer Field")).strip_edges().substr(0, 160)
		if opp_sum.is_empty():
			opp_sum = "Multiplayer Field"
		var writes: Array[Dictionary] = [
			{
				"currentDocument": {"exists": true},
				"update": {
					"name": _doc_resource_path("players_private/%s/match_logs/%s" % [uid, match_id]),
					"fields": {
						"rank": _to_fs_value(clampi(int(entry.get("rank", 1)), 1, 16)),
						"won": _to_fs_value(bool(entry.get("won", false))),
						"prizeMc": _to_fs_value(clampi(int(entry.get("prizeMc", 0)), 0, 2000000)),
						"netMc": _to_fs_value(clampi(int(entry.get("netMc", 0)), -500000, 2000000)),
						"opponentsSummary": _to_fs_value(opp_sum),
					},
				},
				"updateMask": {"fieldPaths": ["rank", "won", "prizeMc", "netMc", "opponentsSummary"]},
			}
		]
		_fs_commit(writes, func(c_res: Dictionary) -> void:
			if bool(c_res.get("ok", false)):
				WalletManager.mark_match_log_synced(match_id)
		)
	)


# ------------------------------------------------------------------------------
# Daily Bonus, Load Requests & Atomic Wallet Mutations
# ------------------------------------------------------------------------------
func claim_daily_bonus() -> void:
	if not has_cloud_session():
		action_feedback.emit(false, "Sign in with Google to claim Daily Bonus.")
		return

	var dt := Time.get_date_dict_from_system()
	var yyyy := int(dt.get("year", 2026))
	var mm := int(dt.get("month", 1))
	var dd := int(dt.get("day", 1))
	var tx_id := "daily_%04d_%02d_%02d" % [yyyy, mm, dd]
	var date_label := "%04d-%02d-%02d" % [yyyy, mm, dd]

	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			action_feedback.emit(false, "Google session expired. Sign in again.")
			return
		var uid := AccountManager.uid
		_fs_get("players_private/%s/mc_ledger/%s" % [uid, tx_id], func(chk: Dictionary) -> void:
			if bool(chk.get("ok", false)):
				action_feedback.emit(false, "Today's +2,500 MC Daily Bonus was already claimed.")
				return
			commit_wallet_delta(tx_id, "DAILY_BONUS", 2500, "Daily Track Practice Bonus (%s)" % date_label)
		)
	)


func submit_load_request(payment_method: String, reference_number: String, php_amount: int) -> void:
	if not has_cloud_session():
		action_feedback.emit(false, "Sign in with Google before submitting a PHP Load request.")
		return
	var clean_ref := reference_number.strip_edges()
	var re := RegEx.new()
	re.compile("^[a-zA-Z0-9_-]{4,48}$")
	if re.search(clean_ref) == null:
		action_feedback.emit(false, "Reference number must be 4-48 characters (letters, numbers, _ or -).")
		return

	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			action_feedback.emit(false, "Google session expired. Sign in again.")
			return
		_fs_get("economy_config/active", func(rate_res: Dictionary) -> void:
			if not bool(rate_res.get("ok", false)) or typeof(rate_res.get("doc")) != TYPE_DICTIONARY:
				action_feedback.emit(false, "Active PHP-to-MC rate not published by Admin yet.")
				return
			active_rate_config = rate_res["doc"]
			rate_config_updated.emit(active_rate_config)
			var min_php := int(active_rate_config.get("minLoadPhp", 50))
			var max_php := int(active_rate_config.get("maxLoadPhp", 5000))
			var rate := int(active_rate_config.get("phpToMcRate", 100))
			var ver_id := str(active_rate_config.get("activeVersionId", "rate_v1"))
			if php_amount < min_php or php_amount > max_php:
				action_feedback.emit(false, "Load amount must be between %d and %d PHP." % [min_php, max_php])
				return
			var expected_mc := php_amount * rate
			if expected_mc > 500000:
				action_feedback.emit(false, "Single load request cannot exceed 500,000 MC.")
				return

			var rng := RandomNumberGenerator.new()
			rng.randomize()
			var req_id := "load_%d_%04d" % [int(Time.get_unix_time_from_system()), rng.randi_range(1000, 9999)]
			var clean_tag := AccountManager.rider_tag.strip_edges().substr(0, 24)
			if clean_tag.length() < 3:
				clean_tag = "Manila Rider"

			var write := {
				"currentDocument": {"exists": false},
				"update": {
					"name": _doc_resource_path("load_requests/%s" % req_id),
					"fields": {
						"requestId": _to_fs_value(req_id),
						"uid": _to_fs_value(AccountManager.uid),
						"playerId": _to_fs_value(AccountManager.player_id),
						"riderTag": _to_fs_value(clean_tag),
						"paymentMethod": _to_fs_value(payment_method),
						"referenceNumber": _to_fs_value(clean_ref),
						"phpAmount": _to_fs_value(php_amount),
						"rateVersionId": _to_fs_value(ver_id),
						"phpToMcRate": _to_fs_value(rate),
						"expectedMcAmount": _to_fs_value(expected_mc),
						"status": _to_fs_value("PENDING"),
						"reviewedByUid": _to_fs_value(""),
						"reviewNote": _to_fs_value(""),
					},
				},
				"updateTransforms": [
					{"fieldPath": "createdAt", "setToServerValue": "REQUEST_TIME"},
					{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
				],
			}
			_fs_commit([write], func(c_res: Dictionary) -> void:
				if bool(c_res.get("ok", false)):
					action_feedback.emit(true, "Submitted %d PHP -> %d MC (%s Ref: %s) for Admin approval." % [php_amount, expected_mc, payment_method, clean_ref])
					_fetch_my_load_requests()
				else:
					action_feedback.emit(false, "Load submit failed: %s" % str(c_res.get("error", "Unknown error")))
			)
		)
	)


func commit_wallet_delta(
	tx_id: String,
	tx_type: String,
	amount: int,
	desc: String,
	new_owned_bikes: Array = [],
	inv_create: Dictionary = {},
	inv_delete_id: String = ""
) -> void:
	if not has_cloud_session() or amount == 0:
		return
	_wallet_queue.append({
		"tx_id": tx_id,
		"tx_type": tx_type,
		"amount": amount,
		"desc": desc,
		"new_owned_bikes": new_owned_bikes.duplicate(),
		"inv_create": inv_create.duplicate(true),
		"inv_delete_id": inv_delete_id,
	})
	_process_next_wallet_commit()


func _process_next_wallet_commit() -> void:
	if _wallet_commit_busy or _wallet_queue.is_empty():
		return
	var job: Dictionary = _wallet_queue.pop_front()
	_wallet_commit_busy = true

	var tx_id := str(job.get("tx_id", ""))
	var tx_type := str(job.get("tx_type", "RACE_REWARD"))
	var amount := int(job.get("amount", 0))
	var desc := str(job.get("desc", "Activity"))
	var new_owned_bikes: Array = job.get("new_owned_bikes", [])
	var inv_create: Dictionary = job.get("inv_create", {})
	var inv_delete_id := str(job.get("inv_delete_id", ""))

	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			_wallet_commit_busy = false
			_process_next_wallet_commit()
			return
		var uid := AccountManager.uid
		_fs_get("players_private/%s" % uid, func(priv_res: Dictionary) -> void:
			if not bool(priv_res.get("ok", false)) or typeof(priv_res.get("doc")) != TYPE_DICTIONARY:
				_wallet_commit_busy = false
				_process_next_wallet_commit()
				return
			var pdata: Dictionary = priv_res["doc"]
			var bal_before := int(pdata.get("mcBalance", 0))
			var bal_after := bal_before + amount
			if bal_after < 0 or bal_after > 100000000:
				action_feedback.emit(false, "Cloud wallet rejected transaction: balance out of bounds.")
				_wallet_commit_busy = false
				_process_next_wallet_commit()
				return

			var writes: Array[Dictionary] = []
			var priv_fields := {
				"mcBalance": _to_fs_value(bal_after),
				"syncedFromDevice": _to_fs_value("godot-4-client"),
			}
			var update_paths: Array = ["mcBalance", "syncedFromDevice", "updatedAt"]
			if not new_owned_bikes.is_empty() and tx_type == "BIKE_PURCHASE" and amount < 0:
				var merged_bikes: Array = []
				var existing_b: Variant = pdata.get("ownedBikes", [])
				if typeof(existing_b) == TYPE_ARRAY:
					for eb in existing_b:
						if not merged_bikes.has(str(eb)):
							merged_bikes.append(str(eb))
				for nb in new_owned_bikes:
					if not merged_bikes.has(str(nb)):
						merged_bikes.append(str(nb))
				priv_fields["ownedBikes"] = _to_fs_value(merged_bikes.slice(0, 32))
				update_paths.append("ownedBikes")

			writes.append({
				"update": {
					"name": _doc_resource_path("players_private/%s" % uid),
					"fields": priv_fields,
				},
				"updateMask": {"fieldPaths": update_paths},
				"updateTransforms": [
					{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"}
				],
			})

			var clean_desc := desc.strip_edges().substr(0, 120)
			if clean_desc.length() < 2:
				clean_desc = "Workshop Activity"
			writes.append({
				"currentDocument": {"exists": false},
				"update": {
					"name": _doc_resource_path("players_private/%s/mc_ledger/%s" % [uid, tx_id]),
					"fields": {
						"txId": _to_fs_value(tx_id),
						"uid": _to_fs_value(uid),
						"playerId": _to_fs_value(str(pdata.get("playerId", AccountManager.player_id))),
						"txType": _to_fs_value(tx_type),
						"amount": _to_fs_value(amount),
						"balanceBefore": _to_fs_value(bal_before),
						"balanceAfter": _to_fs_value(bal_after),
						"description": _to_fs_value(clean_desc),
						"sourceDevice": _to_fs_value("godot-4-client"),
					},
				},
				"updateTransforms": [
					{"fieldPath": "createdAt", "setToServerValue": "REQUEST_TIME"}
				],
			})

			if not inv_create.is_empty():
				var item_id := str(inv_create.get("itemId", ""))
				writes.append({
					"currentDocument": {"exists": false},
					"update": {
						"name": _doc_resource_path("players_private/%s/inventory/%s" % [uid, item_id]),
						"fields": {
							"itemId": _to_fs_value(item_id),
							"uid": _to_fs_value(uid),
							"itemKind": _to_fs_value(str(inv_create.get("itemKind", "PART"))),
							"category": _to_fs_value(str(inv_create.get("category", "WORKSHOP")).substr(0, 32)),
							"displayName": _to_fs_value(str(inv_create.get("displayName", item_id)).substr(0, 80)),
							"priceMc": _to_fs_value(int(inv_create.get("priceMc", 0))),
							"acquiredVia": _to_fs_value(str(inv_create.get("acquiredVia", "WORKSHOP"))),
							"txId": _to_fs_value(tx_id),
						},
					},
					"updateTransforms": [
						{"fieldPath": "createdAt", "setToServerValue": "REQUEST_TIME"}
					],
				})

			if inv_delete_id != "":
				writes.append({
					"delete": _doc_resource_path("players_private/%s/inventory/%s" % [uid, inv_delete_id])
				})

			_fs_commit(writes, func(c_res: Dictionary) -> void:
				if bool(c_res.get("ok", false)):
					WalletManager.mark_synced_ids([tx_id])
					GarageManager.local_mc_balance = bal_after
					GarageManager.save_garage()
					GarageManager.garage_changed.emit()
					_fetch_cloud_ledger()
					if tx_type == "DAILY_BONUS":
						action_feedback.emit(true, "Claimed +2,500 MC Daily Bonus!")
				else:
					var err_txt := str(c_res.get("error", ""))
					if err_txt != "":
						action_feedback.emit(false, "Cloud sync note: %s" % err_txt)
				_wallet_commit_busy = false
				_process_next_wallet_commit()
			)
		)
	)


func update_public_profile(rider_tag: String, active_bike_id: String) -> void:
	if not has_cloud_session():
		return
	var clean_tag := rider_tag.strip_edges().substr(0, 24)
	if clean_tag.length() < 3:
		action_feedback.emit(false, "Rider Tag must be at least 3 characters.")
		return
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			return
		var uid := AccountManager.uid
		var p_id := AccountManager.player_id
		var writes: Array[Dictionary] = [
			{
				"update": {
					"name": _doc_resource_path("players_public/%s" % uid),
					"fields": {
						"riderTag": _to_fs_value(clean_tag),
						"activeBikeId": _to_fs_value(active_bike_id),
					},
				},
				"updateMask": {"fieldPaths": ["riderTag", "activeBikeId", "updatedAt"]},
				"updateTransforms": [{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"}],
			},
			{
				"update": {
					"name": _doc_resource_path("player_directory/%s" % p_id),
					"fields": {
						"playerId": _to_fs_value(p_id),
						"uid": _to_fs_value(uid),
						"riderTag": _to_fs_value(clean_tag),
						"activeBikeId": _to_fs_value(active_bike_id),
					},
				},
				"updateMask": {"fieldPaths": ["riderTag", "activeBikeId", "updatedAt"]},
				"updateTransforms": [{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"}],
			},
		]
		_fs_commit(writes, func(c_res: Dictionary) -> void:
			if bool(c_res.get("ok", false)):
				AccountManager.rider_tag = clean_tag
				AccountManager.save_account()
				AccountManager.account_changed.emit()
				action_feedback.emit(true, "Saved Rider Callsign & Garage Ride to Cloud.")
			else:
				action_feedback.emit(false, "Profile update failed: %s" % str(c_res.get("error", "")))
		)
	)


func submit_leaderboard_entry(
	board_key: String,
	bike_id: String,
	best_time_s: float,
	trap_kmh: float,
	reaction_s: float,
	source_mode: String = "GODOT_SYNC",
	room_code: String = ""
) -> void:
	if not has_cloud_session():
		return
	var clean_t := snappedf(best_time_s, 0.001)
	var clean_spd := clampf(snappedf(trap_kmh, 0.1), 20.0, 280.0)
	var clean_rx := clampf(snappedf(reaction_s, 0.001), 0.0, 10.0)
	if clean_t < 4.0 or clean_t > 900.0:
		return

	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			return
		var uid := AccountManager.uid
		var entry_id := "%s_%s" % [uid, board_key]
		_fs_get("leaderboard_entries/%s" % entry_id, func(get_res: Dictionary) -> void:
			var exists_already := bool(get_res.get("ok", false)) and typeof(get_res.get("doc")) == TYPE_DICTIONARY
			if exists_already:
				var prev: Dictionary = get_res["doc"]
				if clean_t >= float(prev.get("bestTimeS", 9999.0)):
					return

			var writes: Array[Dictionary] = []
			if exists_already:
				writes.append({
					"update": {
						"name": _doc_resource_path("leaderboard_entries/%s" % entry_id),
						"fields": {
							"riderTag": _to_fs_value(AccountManager.rider_tag),
							"bikeId": _to_fs_value(bike_id),
							"bestTimeS": _to_fs_value(clean_t),
							"trapSpeedKmh": _to_fs_value(clean_spd),
							"reactionTimeS": _to_fs_value(clean_rx),
							"sourceMode": _to_fs_value(source_mode),
							"verifiedRoomCode": _to_fs_value(room_code),
						},
					},
					"updateMask": {"fieldPaths": ["riderTag", "bikeId", "bestTimeS", "trapSpeedKmh", "reactionTimeS", "sourceMode", "verifiedRoomCode", "updatedAt"]},
					"updateTransforms": [{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"}],
				})
			else:
				writes.append({
					"currentDocument": {"exists": false},
					"update": {
						"name": _doc_resource_path("leaderboard_entries/%s" % entry_id),
						"fields": {
							"entryId": _to_fs_value(entry_id),
							"uid": _to_fs_value(uid),
							"playerId": _to_fs_value(AccountManager.player_id),
							"riderTag": _to_fs_value(AccountManager.rider_tag),
							"boardKey": _to_fs_value(board_key),
							"bikeId": _to_fs_value(bike_id),
							"bestTimeS": _to_fs_value(clean_t),
							"trapSpeedKmh": _to_fs_value(clean_spd),
							"reactionTimeS": _to_fs_value(clean_rx),
							"sourceMode": _to_fs_value(source_mode),
							"verifiedRoomCode": _to_fs_value(room_code),
						},
					},
					"updateTransforms": [
						{"fieldPath": "createdAt", "setToServerValue": "REQUEST_TIME"},
						{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
					],
				})
			if board_key == "DRAG_402":
				writes.append({
					"update": {
						"name": _doc_resource_path("players_public/%s" % uid),
						"fields": {"bestDrag402s": _to_fs_value(clean_t)},
					},
					"updateMask": {"fieldPaths": ["bestDrag402s", "updatedAt"]},
					"updateTransforms": [{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"}],
				})
			_fs_commit(writes, func(_c: Dictionary) -> void: pass)
		)
	)


# ------------------------------------------------------------------------------
# Friends & Exact-Key Player ID Lookup
# ------------------------------------------------------------------------------
func refresh_friends() -> void:
	if not has_cloud_session():
		return
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			return
		var uid := AccountManager.uid
		var f_sq := {
			"from": [{"collectionId": "friends"}],
			"where": {
				"fieldFilter": {
					"field": {"fieldPath": "uid"},
					"op": "EQUAL",
					"value": _to_fs_value(uid),
				}
			},
			"limit": 100,
		}
		_fs_run_query("players_public/%s" % uid, f_sq, func(f_res: Dictionary) -> void:
			if bool(f_res.get("ok", false)):
				friends_list.clear()
				var watch_uids: Array[String] = []
				for item in f_res.get("docs", []):
					if typeof(item) == TYPE_DICTIONARY:
						friends_list.append(item)
						var f_uid := str(item.get("friendUid", ""))
						if f_uid != "":
							watch_uids.append(f_uid)
				NetworkManager.watch_friends(watch_uids)

			var in_sq := {
				"from": [{"collectionId": "friend_requests"}],
				"where": {
					"fieldFilter": {
						"field": {"fieldPath": "toUid"},
						"op": "EQUAL",
						"value": _to_fs_value(uid),
					}
				},
				"limit": 40,
			}
			_fs_run_query("", in_sq, func(in_res: Dictionary) -> void:
				if bool(in_res.get("ok", false)):
					incoming_friend_requests.clear()
					for item in in_res.get("docs", []):
						if typeof(item) == TYPE_DICTIONARY and str(item.get("status", "")) == "PENDING":
							incoming_friend_requests.append(item)

				var out_sq := {
					"from": [{"collectionId": "friend_requests"}],
					"where": {
						"fieldFilter": {
							"field": {"fieldPath": "fromUid"},
							"op": "EQUAL",
							"value": _to_fs_value(uid),
						}
					},
					"limit": 40,
				}
				_fs_run_query("", out_sq, func(out_res: Dictionary) -> void:
					if bool(out_res.get("ok", false)):
						outgoing_friend_requests.clear()
						for item in out_res.get("docs", []):
							if typeof(item) == TYPE_DICTIONARY and str(item.get("status", "")) == "PENDING":
								outgoing_friend_requests.append(item)
					friends_updated.emit()
				)
			)
		)
	)


func lookup_player_by_id(raw_pid: String) -> void:
	if not has_cloud_session():
		friend_lookup_result.emit(false, {}, "Sign in with Google to search for friends.")
		return
	var pid := raw_pid.strip_edges().to_upper()
	var re := RegEx.new()
	re.compile("^ML-[A-Z0-9]{4}-[A-Z0-9]{4}$")
	if re.search(pid) == null:
		friend_lookup_result.emit(false, {}, "Enter a valid Player ID like ML-4A9C-7E12.")
		return
	if pid == AccountManager.player_id:
		friend_lookup_result.emit(false, {}, "That is your own Player ID.")
		return

	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			friend_lookup_result.emit(false, {}, "Session expired. Re-login first.")
			return
		_fs_get("player_directory/%s" % pid, func(res: Dictionary) -> void:
			if bool(res.get("ok", false)) and typeof(res.get("doc")) == TYPE_DICTIONARY:
				var prof: Dictionary = res["doc"]
				friend_lookup_result.emit(true, prof, "Found rider: %s (%s)" % [str(prof.get("riderTag", "Rider")), pid])
			else:
				friend_lookup_result.emit(false, {}, "No rider found with Player ID %s (ask them to sign in once)." % pid)
		)
	)


func send_friend_request(target_profile: Dictionary) -> void:
	if not has_cloud_session():
		action_feedback.emit(false, "Sign in with Google first.")
		return
	var to_uid := str(target_profile.get("uid", ""))
	var to_pid := str(target_profile.get("playerId", ""))
	var to_tag := str(target_profile.get("riderTag", "Rider")).substr(0, 24)
	if to_uid == "" or to_uid == AccountManager.uid:
		action_feedback.emit(false, "Invalid target rider.")
		return
	for f in friends_list:
		if str(f.get("friendUid", "")) == to_uid:
			action_feedback.emit(false, "%s is already on your Friends list." % to_tag)
			return

	var req_id := "%s_to_%s" % [AccountManager.uid, to_uid]
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			return
		var write := {
			"update": {
				"name": _doc_resource_path("friend_requests/%s" % req_id),
				"fields": {
					"reqId": _to_fs_value(req_id),
					"fromUid": _to_fs_value(AccountManager.uid),
					"fromPlayerId": _to_fs_value(AccountManager.player_id),
					"fromRiderTag": _to_fs_value(AccountManager.rider_tag.substr(0, 24)),
					"toUid": _to_fs_value(to_uid),
					"toPlayerId": _to_fs_value(to_pid),
					"toRiderTag": _to_fs_value(to_tag),
					"status": _to_fs_value("PENDING"),
				},
			},
			"updateTransforms": [
				{"fieldPath": "createdAt", "setToServerValue": "REQUEST_TIME"},
				{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
			],
		}
		_fs_commit([write], func(c_res: Dictionary) -> void:
			if bool(c_res.get("ok", false)):
				action_feedback.emit(true, "Friend request sent to %s (%s)!" % [to_tag, to_pid])
				refresh_friends()
			else:
				action_feedback.emit(false, "Could not send request: %s" % str(c_res.get("error", "")))
		)
	)


func respond_friend_request(req: Dictionary, accept: bool) -> void:
	if not has_cloud_session():
		return
	var req_id := str(req.get("reqId", ""))
	var from_uid := str(req.get("fromUid", ""))
	var from_pid := str(req.get("fromPlayerId", ""))
	var from_tag := str(req.get("fromRiderTag", "Rider")).substr(0, 24)
	if req_id == "" or from_uid == "":
		return

	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			return
		var my_uid := AccountManager.uid
		var writes: Array[Dictionary] = [
			{
				"update": {
					"name": _doc_resource_path("friend_requests/%s" % req_id),
					"fields": {"status": _to_fs_value("ACCEPTED" if accept else "DECLINED")},
				},
				"updateMask": {"fieldPaths": ["status", "updatedAt"]},
				"updateTransforms": [{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"}],
			}
		]
		if accept:
			writes.append({
				"currentDocument": {"exists": false},
				"update": {
					"name": _doc_resource_path("players_public/%s/friends/%s" % [my_uid, from_uid]),
					"fields": {
						"uid": _to_fs_value(my_uid),
						"friendUid": _to_fs_value(from_uid),
						"playerId": _to_fs_value(from_pid),
						"riderTag": _to_fs_value(from_tag),
						"activeBikeId": _to_fs_value("kalye_125"),
					},
				},
				"updateTransforms": [{"fieldPath": "createdAt", "setToServerValue": "REQUEST_TIME"}],
			})
			writes.append({
				"currentDocument": {"exists": false},
				"update": {
					"name": _doc_resource_path("players_public/%s/friends/%s" % [from_uid, my_uid]),
					"fields": {
						"uid": _to_fs_value(from_uid),
						"friendUid": _to_fs_value(my_uid),
						"playerId": _to_fs_value(AccountManager.player_id),
						"riderTag": _to_fs_value(AccountManager.rider_tag.substr(0, 24)),
						"activeBikeId": _to_fs_value(GarageManager.active_bike_id),
					},
				},
				"updateTransforms": [{"fieldPath": "createdAt", "setToServerValue": "REQUEST_TIME"}],
			})
		_fs_commit(writes, func(c_res: Dictionary) -> void:
			if bool(c_res.get("ok", false)):
				action_feedback.emit(true, "%s %s!" % ["Added friend" if accept else "Declined", from_tag])
				refresh_friends()
			else:
				action_feedback.emit(false, "Friend response error: %s" % str(c_res.get("error", "")))
		)
	)


func remove_friend(friend_uid: String) -> void:
	if not has_cloud_session() or friend_uid == "":
		return
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			return
		var my_uid := AccountManager.uid
		var writes: Array[Dictionary] = [
			{"delete": _doc_resource_path("players_public/%s/friends/%s" % [my_uid, friend_uid])},
			{"delete": _doc_resource_path("players_public/%s/friends/%s" % [friend_uid, my_uid])},
		]
		_fs_commit(writes, func(c_res: Dictionary) -> void:
			if bool(c_res.get("ok", false)):
				action_feedback.emit(true, "Removed friend.")
				refresh_friends()
			else:
				action_feedback.emit(false, "Remove friend failed: %s" % str(c_res.get("error", "")))
		)
	)


# ------------------------------------------------------------------------------
# Direct Cloud Firestore Multiplayer Rooms, Roster & Invites (Non-LAN Relay)
# ------------------------------------------------------------------------------
func sanitize_rider_tag(raw: String) -> String:
	var re := RegEx.new()
	re.compile("[^a-zA-Z0-9 _\\-]")
	var clean := re.sub(raw.strip_edges(), "", true).strip_edges().substr(0, 24)
	if clean.length() < 3:
		return "Manila Rider"
	return clean


func fs_list_public_rooms(cb: Callable) -> void:
	if not has_cloud_session():
		cb.call({"ok": false, "rooms": [], "error": "Sign in with Google first."})
		return
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			cb.call({"ok": false, "rooms": [], "error": "Session expired."})
			return
		var sq := {
			"from": [{"collectionId": "multiplayer_rooms"}],
			"where": {
				"fieldFilter": {
					"field": {"fieldPath": "isPrivate"},
					"op": "EQUAL",
					"value": _to_fs_value(false),
				}
			},
			"limit": 30,
		}
		_fs_run_query("", sq, func(res: Dictionary) -> void:
			if not bool(res.get("ok", false)):
				cb.call({"ok": false, "rooms": [], "error": str(res.get("error", "Query failed"))})
				return
			var open_rooms: Array = []
			for item in res.get("docs", []):
				if typeof(item) != TYPE_DICTIONARY:
					continue
				var rm: Dictionary = item
				var st := str(rm.get("status", "OPEN"))
				if st == "OPEN" or st == "COUNTDOWN" or st == "RACING":
					open_rooms.append(rm)
			open_rooms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				var ast := str(a.get("status", "OPEN"))
				var bst := str(b.get("status", "OPEN"))
				if ast != bst:
					return ast == "OPEN"
				return str(a.get("updatedAt", "")) > str(b.get("updatedAt", ""))
			)
			cb.call({"ok": true, "rooms": open_rooms})
		)
	)


func fs_get_room_bundle(room_id: String, cb: Callable) -> void:
	if not has_cloud_session() or room_id == "":
		cb.call({"ok": false, "error": "Missing session or roomId"})
		return
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			cb.call({"ok": false, "error": "Session expired."})
			return
		var state := {"done": 0, "rm_res": {}, "pl_res": {}}
		var finalize := func() -> void:
			if int(state["done"]) < 2:
				return
			var rm_res: Dictionary = state["rm_res"]
			var pl_res: Dictionary = state["pl_res"]
			if not bool(rm_res.get("ok", false)) or typeof(rm_res.get("doc")) != TYPE_DICTIONARY:
				cb.call({"ok": false, "code": int(rm_res.get("code", 0)), "error": str(rm_res.get("error", "Room not found"))})
				return
			if not bool(pl_res.get("ok", false)):
				cb.call({"ok": false, "error": str(pl_res.get("error", "Failed to read room roster"))})
				return
			cb.call({"ok": true, "room": rm_res["doc"], "players": pl_res.get("docs", [])})

		_fs_get("multiplayer_rooms/%s" % room_id, func(rm_res: Dictionary) -> void:
			state["rm_res"] = rm_res
			state["done"] = int(state["done"]) + 1
			finalize.call()
		)
		var sq := {
			"from": [{"collectionId": "players"}],
			"where": {
				"fieldFilter": {
					"field": {"fieldPath": "roomId"},
					"op": "EQUAL",
					"value": _to_fs_value(room_id),
				}
			},
			"limit": 8,
		}
		_fs_run_query("multiplayer_rooms/%s" % room_id, sq, func(pl_res: Dictionary) -> void:
			state["pl_res"] = pl_res
			state["done"] = int(state["done"]) + 1
			finalize.call()
		)
	)


func fs_find_room_by_code(room_code: String, cb: Callable) -> void:
	var clean_code := room_code.strip_edges().to_upper()
	if not has_cloud_session() or clean_code == "":
		cb.call({"ok": false, "error": "Invalid room code or session."})
		return
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			cb.call({"ok": false, "error": "Session expired."})
			return
		var direct_id := "rm_%s" % clean_code
		_fs_get("multiplayer_rooms/%s" % direct_id, func(res: Dictionary) -> void:
			if bool(res.get("ok", false)) and typeof(res.get("doc")) == TYPE_DICTIONARY:
				cb.call({"ok": true, "room": res["doc"]})
				return
			# Fallback for rooms created without rm_<CODE> document ID
			fs_list_public_rooms(func(list_res: Dictionary) -> void:
				for item in list_res.get("rooms", []):
					if typeof(item) == TYPE_DICTIONARY and str((item as Dictionary).get("roomCode", "")).to_upper() == clean_code:
						cb.call({"ok": true, "room": item})
						return
				cb.call({"ok": false, "error": "No Cloud room found with code %s." % clean_code})
			)
		)
	)


func fs_create_cloud_room(room_id: String, room_fields: Dictionary, player_fields: Dictionary, cb: Callable) -> void:
	if not has_cloud_session():
		cb.call({"ok": false, "error": "Sign in with Google to host Cloud Online rooms."})
		return
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			cb.call({"ok": false, "error": "Google session expired. Sign in again."})
			return
		var uid := AccountManager.uid
		var rm_fs_fields: Dictionary = {}
		for k in room_fields.keys():
			rm_fs_fields[str(k)] = _to_fs_value(room_fields[k])
		var pl_fs_fields: Dictionary = {}
		for k in player_fields.keys():
			pl_fs_fields[str(k)] = _to_fs_value(player_fields[k])

		var writes: Array[Dictionary] = [
			{
				"currentDocument": {"exists": false},
				"update": {
					"name": _doc_resource_path("multiplayer_rooms/%s" % room_id),
					"fields": rm_fs_fields,
				},
				"updateTransforms": [
					{"fieldPath": "createdAt", "setToServerValue": "REQUEST_TIME"},
					{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
				],
			},
			{
				"currentDocument": {"exists": false},
				"update": {
					"name": _doc_resource_path("multiplayer_rooms/%s/players/%s" % [room_id, uid]),
					"fields": pl_fs_fields,
				},
				"updateTransforms": [
					{"fieldPath": "joinedAt", "setToServerValue": "REQUEST_TIME"},
					{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
				],
			},
		]
		_fs_commit(writes, cb)
	)


func fs_update_cloud_room(room_id: String, fields: Dictionary, field_paths: Array, cb: Callable) -> void:
	if not has_cloud_session() or room_id == "":
		cb.call({"ok": false, "error": "No active Cloud session."})
		return
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			cb.call({"ok": false, "error": "Session expired."})
			return
		var fs_fields: Dictionary = {}
		for k in fields.keys():
			fs_fields[str(k)] = _to_fs_value(fields[k])
		var mask_paths: Array = field_paths.duplicate()
		if not mask_paths.has("updatedAt"):
			mask_paths.append("updatedAt")
		var writes: Array[Dictionary] = [
			{
				"currentDocument": {"exists": true},
				"update": {
					"name": _doc_resource_path("multiplayer_rooms/%s" % room_id),
					"fields": fs_fields,
				},
				"updateMask": {"fieldPaths": mask_paths},
				"updateTransforms": [
					{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
				],
			}
		]
		_fs_commit(writes, cb)
	)


func fs_join_cloud_room(room_id: String, player_fields: Dictionary, is_rejoin: bool, cb: Callable) -> void:
	if not has_cloud_session() or room_id == "":
		cb.call({"ok": false, "error": "Sign in with Google first."})
		return
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			cb.call({"ok": false, "error": "Session expired."})
			return
		var uid := AccountManager.uid
		var fs_fields: Dictionary = {}
		for k in player_fields.keys():
			fs_fields[str(k)] = _to_fs_value(player_fields[k])
		var writes: Array[Dictionary] = []
		if is_rejoin:
			var update_paths := [
				"riderTag", "bikeId", "primaryHex", "accentHex", "rimHex", "livery",
				"mcBalance", "ready", "mapLoaded", "progressM", "speedKmh", "rpm", "lap",
				"posX", "posY", "posZ", "yaw", "finishTimeS", "trapSpeedKmh",
				"reactionTimeS", "falseStart", "updatedAt"
			]
			var patch_fields: Dictionary = {}
			for p_key in update_paths:
				if p_key != "updatedAt" and fs_fields.has(p_key):
					patch_fields[p_key] = fs_fields[p_key]
			writes.append({
				"currentDocument": {"exists": true},
				"update": {
					"name": _doc_resource_path("multiplayer_rooms/%s/players/%s" % [room_id, uid]),
					"fields": patch_fields,
				},
				"updateMask": {"fieldPaths": update_paths},
				"updateTransforms": [
					{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
				],
			})
		else:
			writes.append({
				"currentDocument": {"exists": false},
				"update": {
					"name": _doc_resource_path("multiplayer_rooms/%s/players/%s" % [room_id, uid]),
					"fields": fs_fields,
				},
				"updateTransforms": [
					{"fieldPath": "joinedAt", "setToServerValue": "REQUEST_TIME"},
					{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
				],
			})
		_fs_commit(writes, cb)
	)


func fs_update_room_player(room_id: String, fields: Dictionary, field_paths: Array, cb: Callable) -> void:
	if not has_cloud_session() or room_id == "":
		cb.call({"ok": false})
		return
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			cb.call({"ok": false})
			return
		var uid := AccountManager.uid
		var fs_fields: Dictionary = {}
		for k in fields.keys():
			fs_fields[str(k)] = _to_fs_value(fields[k])
		var mask_paths: Array = field_paths.duplicate()
		if not mask_paths.has("updatedAt"):
			mask_paths.append("updatedAt")
		var writes: Array[Dictionary] = [
			{
				"currentDocument": {"exists": true},
				"update": {
					"name": _doc_resource_path("multiplayer_rooms/%s/players/%s" % [room_id, uid]),
					"fields": fs_fields,
				},
				"updateMask": {"fieldPaths": mask_paths},
				"updateTransforms": [
					{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
				],
			}
		]
		_fs_commit(writes, cb)
	)


func fs_leave_cloud_room(room_id: String, close_room_as_host: bool, cb: Callable) -> void:
	if not has_cloud_session() or room_id == "":
		cb.call({"ok": true})
		return
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			cb.call({"ok": false})
			return
		var uid := AccountManager.uid
		var writes: Array[Dictionary] = [
			{"delete": _doc_resource_path("multiplayer_rooms/%s/players/%s" % [room_id, uid])}
		]
		if close_room_as_host:
			writes.append({
				"currentDocument": {"exists": true},
				"update": {
					"name": _doc_resource_path("multiplayer_rooms/%s" % room_id),
					"fields": {
						"status": _to_fs_value("CLOSED"),
						"playerCount": _to_fs_value(1),
					},
				},
				"updateMask": {"fieldPaths": ["status", "playerCount", "updatedAt"]},
				"updateTransforms": [
					{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
				],
			})
		_fs_commit(writes, cb)
	)


func fs_send_room_invite(to_uid: String, room_id: String, room_code: String, track_label: String, mode_id: String, bet_mc: int, cb: Callable) -> void:
	if not has_cloud_session() or to_uid == "" or room_id == "" or room_code == "":
		cb.call({"ok": false, "error": "Missing Cloud room or target friend."})
		return
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			cb.call({"ok": false, "error": "Session expired."})
			return
		var from_uid := AccountManager.uid
		var invite_id := "%s_%s_%d" % [from_uid.substr(0, 14), to_uid.substr(0, 14), int(Time.get_unix_time_from_system())]
		var writes: Array[Dictionary] = [
			{
				"currentDocument": {"exists": false},
				"update": {
					"name": _doc_resource_path("room_invites/%s" % invite_id),
					"fields": {
						"inviteId": _to_fs_value(invite_id),
						"roomId": _to_fs_value(room_id),
						"roomCode": _to_fs_value(room_code),
						"fromUid": _to_fs_value(from_uid),
						"fromPlayerId": _to_fs_value(AccountManager.player_id),
						"fromRiderTag": _to_fs_value(sanitize_rider_tag(AccountManager.rider_tag)),
						"toUid": _to_fs_value(to_uid),
						"trackLabel": _to_fs_value(track_label.substr(0, 48)),
						"mode": _to_fs_value(mode_id),
						"betAmountMc": _to_fs_value(maxi(0, bet_mc)),
						"status": _to_fs_value("PENDING"),
					},
				},
				"updateTransforms": [
					{"fieldPath": "createdAt", "setToServerValue": "REQUEST_TIME"},
					{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
				],
			}
		]
		_fs_commit(writes, cb)
	)


func fs_list_my_room_invites(cb: Callable) -> void:
	if not has_cloud_session():
		cb.call({"ok": false, "invites": []})
		return
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			cb.call({"ok": false, "invites": []})
			return
		var uid := AccountManager.uid
		var sq := {
			"from": [{"collectionId": "room_invites"}],
			"where": {
				"fieldFilter": {
					"field": {"fieldPath": "toUid"},
					"op": "EQUAL",
					"value": _to_fs_value(uid),
				}
			},
			"limit": 15,
		}
		_fs_run_query("", sq, func(res: Dictionary) -> void:
			if not bool(res.get("ok", false)):
				cb.call({"ok": false, "invites": []})
				return
			var pending: Array = []
			for item in res.get("docs", []):
				if typeof(item) == TYPE_DICTIONARY and str((item as Dictionary).get("status", "")) == "PENDING":
					pending.append(item)
			cb.call({"ok": true, "invites": pending})
		)
	)


func fs_respond_room_invite(invite_id: String, accept: bool, cb: Callable) -> void:
	if not has_cloud_session() or invite_id == "":
		cb.call({"ok": false})
		return
	ensure_valid_token(func(ok: bool) -> void:
		if not ok:
			cb.call({"ok": false})
			return
		var writes: Array[Dictionary] = [
			{
				"currentDocument": {"exists": true},
				"update": {
					"name": _doc_resource_path("room_invites/%s" % invite_id),
					"fields": {
						"status": _to_fs_value("ACCEPTED" if accept else "DECLINED"),
					},
				},
				"updateMask": {"fieldPaths": ["status", "updatedAt"]},
				"updateTransforms": [
					{"fieldPath": "updatedAt", "setToServerValue": "REQUEST_TIME"},
				],
			}
		]
		_fs_commit(writes, cb)
	)


# ------------------------------------------------------------------------------
# Low-level Firestore REST v1 Helpers
# ------------------------------------------------------------------------------
func _fs_get(rel_path: String, cb: Callable) -> void:
	var url := "%s/%s" % [_docs_base_url(), rel_path]
	var headers := PackedStringArray(["Authorization: Bearer %s" % AccountManager.id_token])
	_http_raw(HTTPClient.METHOD_GET, url, headers, "", func(res: Dictionary) -> void:
		if not bool(res.get("ok", false)):
			cb.call(res)
			return
		var decoded := _doc_to_dict(res.get("data", {}))
		cb.call({"ok": true, "code": res.get("code", 200), "doc": decoded})
	)


func _fs_run_query(parent_rel_path: String, structured_query: Dictionary, cb: Callable) -> void:
	var url := ("%s/%s:runQuery" % [_docs_base_url(), parent_rel_path]) if parent_rel_path != "" else ("%s:runQuery" % _docs_base_url())
	var headers := PackedStringArray([
		"Authorization: Bearer %s" % AccountManager.id_token,
		"Content-Type: application/json",
	])
	var body := JSON.stringify({"structuredQuery": structured_query})
	_http_raw(HTTPClient.METHOD_POST, url, headers, body, func(res: Dictionary) -> void:
		if not bool(res.get("ok", false)):
			cb.call(res)
			return
		var docs: Array = []
		var raw_arr: Variant = res.get("data", [])
		if typeof(raw_arr) == TYPE_ARRAY:
			for row in raw_arr:
				if typeof(row) == TYPE_DICTIONARY and row.has("document"):
					docs.append(_doc_to_dict(row["document"]))
		cb.call({"ok": true, "docs": docs})
	)


func _fs_commit(writes: Array[Dictionary], cb: Callable) -> void:
	var url := "%s:commit" % _docs_base_url()
	var headers := PackedStringArray([
		"Authorization: Bearer %s" % AccountManager.id_token,
		"Content-Type: application/json",
	])
	var body := JSON.stringify({"writes": writes})
	_http_raw(HTTPClient.METHOD_POST, url, headers, body, cb)


func _http_raw(method: int, url: String, headers: PackedStringArray, body: String, cb: Callable, timeout_s: float = 14.0) -> void:
	var req := HTTPRequest.new()
	req.timeout = timeout_s
	add_child(req)
	req.request_completed.connect(func(result: int, response_code: int, _resp_headers: PackedStringArray, resp_body: PackedByteArray) -> void:
		req.queue_free()
		var txt := resp_body.get_string_from_utf8()
		var parsed: Variant = JSON.parse_string(txt) if txt != "" else {}
		if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
			var err_msg := "HTTP %d" % response_code
			if typeof(parsed) == TYPE_DICTIONARY and parsed.has("error"):
				var e_val: Variant = parsed["error"]
				if typeof(e_val) == TYPE_DICTIONARY:
					err_msg = str(e_val.get("message", err_msg))
				else:
					err_msg = str(e_val)
			cb.call({"ok": false, "code": response_code, "error": err_msg, "data": parsed})
			return
		cb.call({"ok": true, "code": response_code, "data": parsed})
	)
	var err := req.request(url, headers, method, body)
	if err != OK:
		req.queue_free()
		cb.call({"ok": false, "code": 0, "error": "Request init error %d" % err, "data": {}})


func _to_fs_value(v: Variant) -> Dictionary:
	match typeof(v):
		TYPE_BOOL:
			return {"booleanValue": bool(v)}
		TYPE_INT:
			return {"integerValue": str(int(v))}
		TYPE_FLOAT:
			return {"doubleValue": float(v)}
		TYPE_STRING:
			return {"stringValue": str(v)}
		TYPE_ARRAY:
			var arr_vals: Array = []
			for item in v:
				arr_vals.append(_to_fs_value(item))
			return {"arrayValue": {"values": arr_vals}}
		TYPE_DICTIONARY:
			var map_fields: Dictionary = {}
			for k in v.keys():
				map_fields[str(k)] = _to_fs_value(v[k])
			return {"mapValue": {"fields": map_fields}}
		_:
			return {"nullValue": null}


func _from_fs_value(val: Variant) -> Variant:
	if typeof(val) != TYPE_DICTIONARY:
		return null
	var d: Dictionary = val
	if d.has("stringValue"):
		return str(d["stringValue"])
	if d.has("integerValue"):
		return int(d["integerValue"])
	if d.has("doubleValue"):
		return float(d["doubleValue"])
	if d.has("booleanValue"):
		return bool(d["booleanValue"])
	if d.has("timestampValue"):
		return str(d["timestampValue"])
	if d.has("arrayValue"):
		var av: Dictionary = d["arrayValue"]
		var out: Array = []
		for item in av.get("values", []):
			out.append(_from_fs_value(item))
		return out
	if d.has("mapValue"):
		var mv: Dictionary = d["mapValue"]
		var m_out: Dictionary = {}
		var fields: Dictionary = mv.get("fields", {})
		for k in fields.keys():
			m_out[str(k)] = _from_fs_value(fields[k])
		return m_out
	return null


func _doc_to_dict(doc_raw: Variant) -> Dictionary:
	if typeof(doc_raw) != TYPE_DICTIONARY:
		return {}
	var doc_d: Dictionary = doc_raw
	var fields: Variant = doc_d.get("fields", {})
	var out: Dictionary = {}
	if typeof(fields) == TYPE_DICTIONARY:
		for k in fields.keys():
			out[str(k)] = _from_fs_value(fields[k])
	return out
