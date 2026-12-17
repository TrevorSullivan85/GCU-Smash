class_name LobbyModel
extends RefCounted
## Controller -> player slot bookkeeping, free of engine input APIs so it can be
## unit tested. The Lobby autoload feeds it device events.
##
## Rules:
## - Character select: pressing A on an unassigned controller joins the lowest
##   free slot (max 8). B leaves. Unplugging a controller frees its slot.
## - In a match: unplugging marks the slot "orphaned" (inputs go neutral, the
##   match pauses). The same controller reconnecting (same device id + GUID)
##   reclaims it automatically; otherwise A on any unassigned controller claims
##   the lowest orphaned slot. Nobody new can join mid-match.
## - GUIDs identify a controller *model*, not a unit, so GUID alone is never
##   used to reclaim -- two identical pads would be ambiguous.

const MAX_PLAYERS := 8


class Slot:
	var device := -1
	var guid := ""
	var connected := true
	## Device id held before disconnect, used for automatic reclaim.
	var last_device := -1


## MAX_PLAYERS entries, null = free.
var slots: Array = []
var in_match := false


func _init() -> void:
	slots.resize(MAX_PLAYERS)


func slot_of_device(device: int) -> int:
	for i in MAX_PLAYERS:
		var s: Slot = slots[i]
		if s != null and s.connected and s.device == device:
			return i
	return -1


## Joined slot indices in ascending order (match player order).
func joined_slots() -> Array[int]:
	var out: Array[int] = []
	for i in MAX_PLAYERS:
		if slots[i] != null:
			out.append(i)
	return out


func player_count() -> int:
	return joined_slots().size()


func orphaned_slots() -> Array[int]:
	var out: Array[int] = []
	for i in MAX_PLAYERS:
		var s: Slot = slots[i]
		if s != null and not s.connected:
			out.append(i)
	return out


func has_orphans() -> bool:
	return not orphaned_slots().is_empty()


## A pressed on `device`. Returns the slot joined/claimed, or -1.
func press_join(device: int, guid: String) -> int:
	if slot_of_device(device) >= 0:
		return -1
	if in_match:
		var orphans := orphaned_slots()
		if orphans.is_empty():
			return -1
		_bind(orphans[0], device, guid)
		return orphans[0]
	for i in MAX_PLAYERS:
		if slots[i] == null:
			slots[i] = Slot.new()
			_bind(i, device, guid)
			return i
	return -1


## B pressed on `device` in character select. Returns the slot freed, or -1.
func press_leave(device: int) -> int:
	if in_match:
		return -1
	var i := slot_of_device(device)
	if i >= 0:
		slots[i] = null
	return i


## Returns the affected slot, or -1.
func device_disconnected(device: int) -> int:
	var i := slot_of_device(device)
	if i < 0:
		return -1
	if in_match:
		var s: Slot = slots[i]
		s.connected = false
		s.last_device = device
		s.device = -1
	else:
		slots[i] = null
	return i


## Returns the slot automatically reclaimed, or -1.
func device_connected(device: int, guid: String) -> int:
	if not in_match:
		return -1
	for i in orphaned_slots():
		var s: Slot = slots[i]
		if s.last_device == device and s.guid == guid:
			_bind(i, device, guid)
			return i
	return -1


func start_match() -> void:
	in_match = true


## Back to character select. Orphaned slots are dropped.
func end_match() -> void:
	in_match = false
	for i in orphaned_slots():
		slots[i] = null


func _bind(i: int, device: int, guid: String) -> void:
	var s: Slot = slots[i]
	s.device = device
	s.guid = guid
	s.connected = true
	s.last_device = -1
