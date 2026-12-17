class_name MatchState
extends RefCounted
## The complete mutable state of a match. serialize()/deserialize() give the
## snapshot a rollback layer saves each frame; checksum() lets peers detect
## desyncs.

const FORMAT_VERSION := 1

var frame := 0
var finished := 0
## Player index of the winner, -1 for none/draw.
var winner := -1
var fighters: Array[FighterState] = []


func serialize() -> PackedByteArray:
	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.put_32(FORMAT_VERSION)
	buf.put_64(frame)
	buf.put_64(finished)
	buf.put_64(winner)
	buf.put_32(fighters.size())
	for f in fighters:
		f.write_to(buf)
	return buf.data_array


static func deserialize(bytes: PackedByteArray) -> MatchState:
	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.data_array = bytes
	var version := buf.get_32()
	assert(version == FORMAT_VERSION, "MatchState format mismatch")
	var s := MatchState.new()
	s.frame = buf.get_64()
	s.finished = buf.get_64()
	s.winner = buf.get_64()
	var n := buf.get_32()
	for i in n:
		var f := FighterState.new()
		f.read_from(buf)
		s.fighters.append(f)
	return s


func clone() -> MatchState:
	return MatchState.deserialize(serialize())


## FNV-1a (32-bit) over the serialized state. Portable and deterministic.
func checksum() -> int:
	var h := 2166136261
	for b in serialize():
		h = ((h ^ b) * 16777619) & 0xFFFFFFFF
	return h


func alive_count() -> int:
	var n := 0
	for f in fighters:
		if f.act != FighterState.Act.OUT:
			n += 1
	return n
