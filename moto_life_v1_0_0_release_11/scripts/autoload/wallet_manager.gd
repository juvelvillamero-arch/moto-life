extends Node
## Phase 6 MOTO CASH Integer Wallet Ledger for MOTO LIFE.
## Maintains an append-only local transaction history and offline reward queue
## for idempotent synchronization with Firestore via the Web Wallet Portal.

signal ledger_changed
signal match_logs_changed

const LEDGER_PATH: String = "user://moto_life_wallet_ledger.json"
const MATCH_LOGS_PATH: String = "user://moto_life_match_logs.json"
const MAX_LEDGER_ENTRIES: int = 200
const MAX_MATCH_LOGS: int = 100

var transactions: Array[Dictionary] = []
var match_logs: Array[Dictionary] = []


func _ready() -> void:
	load_ledger()
	load_match_logs()


func record_transaction(
	tx_type: String,
	amount: int,
	balance_before: int,
	balance_after: int,
	description: String
) -> Dictionary:
	if amount == 0:
		return {}

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ts := int(Time.get_unix_time_from_system())
	var tx_id := "tx_%d_%04d" % [ts, rng.randi_range(0, 9999)]
	var clean_desc := description.strip_edges().substr(0, 120)
	if clean_desc.length() < 2:
		clean_desc = "Workshop Activity"

	var entry := {
		"txId": tx_id,
		"txType": tx_type,
		"amount": amount,
		"balanceBefore": balance_before,
		"balanceAfter": balance_after,
		"description": clean_desc,
		"sourceDevice": "godot-4-client",
		"synced": false,
		"createdAtUnix": ts,
	}
	transactions.append(entry)
	_trim_synced_overflow()
	save_ledger()
	ledger_changed.emit()
	return entry


func get_pending_offline_transactions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in transactions:
		if not bool(item.get("synced", false)):
			out.append(item)
	return out


func get_recent_transactions(limit_count: int = 12) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var start_idx := maxi(0, transactions.size() - limit_count)
	for i in range(transactions.size() - 1, start_idx - 1, -1):
		out.append(transactions[i])
	return out


func mark_synced_ids(ack_ids: Array) -> void:
	var lookup := {}
	for raw_id in ack_ids:
		lookup[str(raw_id)] = true
	var changed := false
	for item in transactions:
		var t_id := str(item.get("txId", ""))
		if lookup.has(t_id) and not bool(item.get("synced", false)):
			item["synced"] = true
			changed = true
	if changed:
		save_ledger()
		ledger_changed.emit()


func mark_all_pending_synced() -> void:
	var changed := false
	for item in transactions:
		if not bool(item.get("synced", false)):
			item["synced"] = true
			changed = true
	if changed:
		save_ledger()
		ledger_changed.emit()


func _trim_synced_overflow() -> void:
	while transactions.size() > MAX_LEDGER_ENTRIES:
		var removed := false
		for i in range(transactions.size()):
			if bool(transactions[i].get("synced", false)):
				transactions.remove_at(i)
				removed = true
				break
		if not removed:
			break


func save_ledger() -> void:
	var f := FileAccess.open(LEDGER_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"transactions": transactions}, "\t"))
		f.close()


func load_ledger() -> void:
	if not FileAccess.file_exists(LEDGER_PATH):
		return
	var f := FileAccess.open(LEDGER_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var raw_list: Variant = parsed.get("transactions", [])
	if typeof(raw_list) != TYPE_ARRAY:
		return
	transactions.clear()
	for item in raw_list:
		if typeof(item) == TYPE_DICTIONARY:
			transactions.append(item)


# ------------------------------------------------------------------------------
# Match History Logs (Local Persistence + Cloud Firestore Sync)
# ------------------------------------------------------------------------------
func record_match_log(raw: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var ts := int(Time.get_unix_time_from_system())
	var match_id := str(raw.get("matchId", "")).strip_edges()
	if match_id.length() < 4:
		match_id = "ml_%d_%04d" % [ts, rng.randi_range(1000, 9999)]

	var track_label := str(raw.get("trackLabel", "Drag Strip")).strip_edges().substr(0, 64)
	if track_label.length() < 2:
		track_label = "Race Track"
	var opp_summary := str(raw.get("opponentsSummary", "Solo / AI Field")).strip_edges().substr(0, 160)
	if opp_summary.is_empty():
		opp_summary = "AI Field"

	var bike_id := str(raw.get("bikeId", GarageManager.active_bike_id))
	if not PartsCatalog.base_bikes.has(bike_id):
		bike_id = "kalye_125"

	var bet_mc := clampi(int(raw.get("betMc", 0)), 0, 500000)
	var prize_mc := clampi(int(raw.get("prizeMc", 0)), 0, 2000000)
	var net_mc := clampi(int(raw.get("netMc", prize_mc - bet_mc)), -500000, 2000000)

	var entry := {
		"matchId": match_id,
		"uid": AccountManager.uid,
		"playerId": AccountManager.player_id,
		"mode": str(raw.get("mode", "DRAG_SOLO")).substr(0, 24),
		"trackLabel": track_label,
		"bikeId": bike_id,
		"roomCode": str(raw.get("roomCode", "")).strip_edges().substr(0, 16),
		"rank": clampi(int(raw.get("rank", 1)), 1, 16),
		"playerCount": clampi(int(raw.get("playerCount", 1)), 1, 16),
		"won": bool(raw.get("won", false)),
		"falseStart": bool(raw.get("falseStart", false)),
		"elapsedTimeS": clampf(snappedf(float(raw.get("elapsedTimeS", 0.0)), 0.001), 0.0, 3600.0),
		"trapSpeedKmh": clampf(snappedf(float(raw.get("trapSpeedKmh", 0.0)), 0.1), 0.0, 400.0),
		"betMc": bet_mc,
		"prizeMc": prize_mc,
		"netMc": net_mc,
		"opponentsSummary": opp_summary,
		"createdAtUnix": int(raw.get("createdAtUnix", ts)),
		"synced": bool(raw.get("synced", false)),
	}
	match_logs.append(entry)
	while match_logs.size() > MAX_MATCH_LOGS:
		match_logs.remove_at(0)
	save_match_logs()
	match_logs_changed.emit()
	return entry


func update_match_log_settlement(
	match_id: String,
	rank: int,
	won: bool,
	prize_mc: int,
	net_mc: int,
	opponents_summary: String
) -> Dictionary:
	if match_id == "":
		return {}
	for i in range(match_logs.size() - 1, -1, -1):
		var item: Dictionary = match_logs[i]
		if str(item.get("matchId", "")) == match_id:
			item["rank"] = clampi(rank, 1, 16)
			item["won"] = won
			item["prizeMc"] = clampi(prize_mc, 0, 2000000)
			item["netMc"] = clampi(net_mc, -500000, 2000000)
			var clean_opp := opponents_summary.strip_edges().substr(0, 160)
			if not clean_opp.is_empty():
				item["opponentsSummary"] = clean_opp
			match_logs[i] = item
			save_match_logs()
			match_logs_changed.emit()
			return item
	return {}


func mark_match_log_synced(match_id: String) -> void:
	for i in range(match_logs.size()):
		if str(match_logs[i].get("matchId", "")) == match_id:
			match_logs[i]["synced"] = true
			save_match_logs()
			return


func merge_cloud_match_logs(cloud_docs: Array) -> void:
	var by_id: Dictionary = {}
	for item in match_logs:
		var mid := str(item.get("matchId", ""))
		if mid != "":
			by_id[mid] = item

	var changed := false
	for raw in cloud_docs:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = raw
		var mid := str(d.get("matchId", ""))
		if mid == "":
			continue
		var merged := d.duplicate(true)
		merged["synced"] = true
		if not merged.has("createdAtUnix"):
			merged["createdAtUnix"] = _parse_match_id_ts(mid)
		if not by_id.has(mid):
			by_id[mid] = merged
			changed = true
		else:
			var existing_d: Dictionary = by_id[mid]
			if not bool(existing_d.get("synced", false)):
				existing_d["synced"] = true
			if int(merged.get("prizeMc", 0)) > int(existing_d.get("prizeMc", 0)):
				existing_d["rank"] = int(merged.get("rank", existing_d.get("rank", 1)))
				existing_d["won"] = bool(merged.get("won", existing_d.get("won", false)))
				existing_d["prizeMc"] = int(merged.get("prizeMc", 0))
				existing_d["netMc"] = int(merged.get("netMc", 0))
				existing_d["opponentsSummary"] = str(merged.get("opponentsSummary", existing_d.get("opponentsSummary", "")))
			by_id[mid] = existing_d
			changed = true

	if changed:
		var list: Array[Dictionary] = []
		for k in by_id.keys():
			list.append(by_id[k])
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var ta := int(a.get("createdAtUnix", 0))
			var tb := int(b.get("createdAtUnix", 0))
			if ta != tb:
				return ta < tb
			return str(a.get("matchId", "")) < str(b.get("matchId", ""))
		)
		while list.size() > MAX_MATCH_LOGS:
			list.remove_at(0)
		match_logs = list
		save_match_logs()
		match_logs_changed.emit()


func get_recent_match_logs(limit_count: int = 50) -> Array[Dictionary]:
	var sorted := match_logs.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta := int(a.get("createdAtUnix", 0))
		var tb := int(b.get("createdAtUnix", 0))
		if ta != tb:
			return ta > tb
		return str(a.get("createdAt", "")) > str(b.get("createdAt", ""))
	)
	var out: Array[Dictionary] = []
	var cap := mini(limit_count, sorted.size())
	for i in range(cap):
		out.append(sorted[i])
	return out


func _parse_match_id_ts(match_id: String) -> int:
	var parts := match_id.split("_")
	if parts.size() >= 2 and parts[1].is_valid_int():
		return int(parts[1])
	return 0


func save_match_logs() -> void:
	var f := FileAccess.open(MATCH_LOGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"match_logs": match_logs}, "\t"))
		f.close()


func load_match_logs() -> void:
	if not FileAccess.file_exists(MATCH_LOGS_PATH):
		return
	var f := FileAccess.open(MATCH_LOGS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var raw_list: Variant = parsed.get("match_logs", [])
	if typeof(raw_list) != TYPE_ARRAY:
		return
	match_logs.clear()
	for item in raw_list:
		if typeof(item) == TYPE_DICTIONARY:
			match_logs.append(item)

