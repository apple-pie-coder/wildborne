class_name PackPieces
extends RefCounted
## A game file seen as pieces of up to 64 KB, each with its checksum. A new version has most
## of its pieces in common with the one before, and those need not be downloaded again.
##
## Pieces begin anew with every file inside the game file, because one that grew by a byte
## moves everything behind it.

const MAGIC := "WBP1"
const PIECE := 65536
const SUM_BYTES := 16
## More would mean a damaged list or a game of many gigabytes.
const MOST_PIECES := 400000
const PACK_MAGIC := "GDPC"

var sizes := PackedInt32Array()
## Checksums as text, in the same order.
var sums := PackedStringArray()


## Reads through a whole file. `goes_on` may end it early, and then nothing is returned.
static func of_file(path: String, goes_on: Callable = Callable()) -> PackPieces:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var found := PackPieces.new()
	var starts := _starts(file)
	for i in starts.size():
		var at := starts[i]
		var end := starts[i + 1] if i + 1 < starts.size() else file.get_length()
		while at < end:
			if goes_on.is_valid() and not goes_on.call():
				return null
			var size := mini(end - at, PIECE)
			file.seek(at)
			found.sizes.append(size)
			found.sums.append(_sum(file.get_buffer(size)))
			at += size
	return found


## Where the files inside begin, and what lies between them. Just 0 for any other file.
static func _starts(file: FileAccess) -> PackedInt64Array:
	var found: Dictionary[int, bool] = {0: true}
	file.seek(0)
	if file.get_buffer(4).get_string_from_ascii() == PACK_MAGIC:
		var format := file.get_32()
		file.seek(file.get_position() + 12)
		var flags := file.get_32()
		var base := file.get_64()
		var list := file.get_64() if format >= 3 else file.get_position() + 64
		var length := file.get_length()
		# Bit 1 means that the list is encrypted. Then only plain pieces are left.
		if list > 0 and list < length and flags & 1 == 0:
			found[list] = true
			file.seek(list)
			var count := file.get_32()
			for i in count:
				if file.eof_reached():
					break
				var title := file.get_32()
				if title > 4096:
					break
				file.seek(file.get_position() + title)
				var from := file.get_64() + base
				var to := from + file.get_64()
				file.seek(file.get_position() + 20)
				for edge: int in [from, to]:
					if edge > 0 and edge < length:
						found[edge] = true
	var all := PackedInt64Array(found.keys())
	all.sort()
	return all


static func _sum(content: PackedByteArray) -> String:
	return sum_of(content).slice(0, SUM_BYTES).hex_encode()


## The whole SHA-256.
static func sum_of(content: PackedByteArray) -> PackedByteArray:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	if not content.is_empty():
		hashing.update(content)
	return hashing.finish()


func to_bytes() -> PackedByteArray:
	var peer := StreamPeerBuffer.new()
	peer.put_data(MAGIC.to_ascii_buffer())
	peer.put_u32(sizes.size())
	for i in sizes.size():
		peer.put_u32(sizes[i])
		peer.put_data(sums[i].hex_decode())
	return peer.data_array


## Null when the bytes are no such list.
static func from_bytes(content: PackedByteArray) -> PackPieces:
	if content.size() < 8 or content.slice(0, 4).get_string_from_ascii() != MAGIC:
		return null
	var count := content.decode_u32(4)
	if count > MOST_PIECES or content.size() != 8 + count * (4 + SUM_BYTES):
		return null
	var found := PackPieces.new()
	for i in count:
		var at := 8 + i * (4 + SUM_BYTES)
		var size := content.decode_u32(at)
		if size == 0 or size > PIECE:
			return null
		found.sizes.append(size)
		found.sums.append(content.slice(at + 4, at + 4 + SUM_BYTES).hex_encode())
	return found


func total() -> int:
	var whole := 0
	for size in sizes:
		whole += size
	return whole


## How much at the front of `file` already is what it should be.
func right_until(file: FileAccess) -> int:
	var at := 0
	file.seek(0)
	for i in sizes.size():
		if at + sizes[i] > file.get_length() or _sum(file.get_buffer(sizes[i])) != sums[i]:
			break
		at += sizes[i]
	return at


## How to put this file together from another one: runs of [size, where it lies in the other
## file, or -1 when it has to be fetched]. What is there but shorter than `bridge` between two
## missing runs is fetched along, because every new question costs time as well.
func runs_from(other: PackPieces, bridge: int = 0) -> Array[PackedInt64Array]:
	var there: Dictionary[String, int] = {}
	var at := 0
	for i in other.sizes.size():
		there[other.sums[i] + str(other.sizes[i])] = at
		at += other.sizes[i]
	var runs: Array[PackedInt64Array] = []
	for i in sizes.size():
		var from: int = there.get(sums[i] + str(sizes[i]), -1)
		var last := runs[-1] if not runs.is_empty() else PackedInt64Array([0, -2])
		if (from < 0 and last[1] == -1) or (from >= 0 and last[1] >= 0 and last[1] + last[0] == from):
			runs[-1][0] += sizes[i]
		else:
			runs.append(PackedInt64Array([sizes[i], from]))
	if bridge <= 0:
		return runs
	var joined: Array[PackedInt64Array] = []
	for i in runs.size():
		var run := runs[i]
		var is_short := run[1] >= 0 and run[0] < bridge and i > 0 and i + 1 < runs.size() and joined[-1][1] == -1 and _missing_follows(runs, i, bridge)
		if (run[1] == -1 or is_short) and not joined.is_empty() and joined[-1][1] == -1:
			joined[-1][0] += run[0]
		else:
			joined.append(run.duplicate())
	return joined


## Whether something missing comes before `bridge` bytes of the rest have passed.
static func _missing_follows(runs: Array[PackedInt64Array], from: int, bridge: int) -> bool:
	var passed := 0
	for i in range(from, runs.size()):
		if runs[i][1] == -1:
			return true
		passed += runs[i][0]
		if passed >= bridge:
			return false
	return false
