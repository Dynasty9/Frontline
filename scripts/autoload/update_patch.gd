extends RefCounted
## Updating by patch: fetching only the parts of a release this copy of the
## game doesn't already have, instead of the whole download.
##
## Every release publishes, beside each platform's zip, the same files cut into
## pieces (tools/patch_pack.mjs): a manifest that lists every file as a row of
## pieces, and a pack holding each distinct piece, compressed, end to end. From
## one release to the next nearly all the pieces are the same ones. So the
## updater reads the manifest of the release it is and of the release it wants,
## checks its own files are what the first says (their SHA-256), and plans:
## the pieces it has are copied from the files on disk, the others are fetched
## out of the pack with ranged requests, neighbours joined into one request.
## The pieces are then put together into a zip just like the release's own,
## each file checked against the SHA-256 the new manifest gives, and that zip
## is installed the way a whole download is (Updater.install).
##
## Nothing here is trusted that isn't checked: a manifest that doesn't parse, a
## file on disk that isn't the released one, a piece that doesn't unpack or a
## rebuilt file with the wrong checksum each send the updater back to the
## whole download. These are plain functions on their own data, so the slow
## ones (plan, assemble) run on a thread of the updater's.

const FORMAT := 1
## Two wanted pieces with no more than this much unwanted pack between them
## are fetched as one request: a request costs more than a little spare data.
const JOIN_GAP := 256 * 1024
## No request asks for more than this at once (it's held in memory).
const MAX_REQUEST := 16 * 1024 * 1024

# a piece in a manifest's "chunks": [id, size, offset in the pack, bytes in the pack]
const ID := 0
const SIZE := 1
const AT := 2
const PACKED := 3


## A manifest from its text, {} unless it's one this build can follow.
static func parse_manifest(text: String) -> Dictionary:
	# (JSON.new: a page that isn't JSON at all, a server's error page say, is
	# refused quietly rather than reported as an engine error)
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var m: Dictionary = json.data
	if int(m.get("format", 0)) != FORMAT or not m.get("files") is Array or not m.get("chunks") is Array or not m.get("pack") is Dictionary:
		return {}
	var chunks: Array = m.chunks
	for c: Variant in chunks:
		if not c is Array or (c as Array).size() != 4:
			return {}
	var files: Array = m.files
	for f: Variant in files:
		if not f is Dictionary or not (f as Dictionary).get("chunks") is Array:
			return {}
		var path := String((f as Dictionary).get("path", ""))
		if path == "" or path.is_absolute_path() or ".." in path.split("/"):
			return {}
		var row: Array = (f as Dictionary).chunks
		for k: Variant in row:
			if int(k) < 0 or int(k) >= chunks.size():
				return {}
	return m


## Where a release keeps the manifest of another version: the same address
## with that version's tag in it ("" if the address has no tag to swap).
static func manifest_url_for(url: String, its_version: String, other_version: String) -> String:
	var tag := "/v%s/" % its_version
	return url.replace(tag, "/v%s/" % other_version) if url.contains(tag) else ""


## Where a file of a release's zip is in this installation ("" if it isn't
## installed, like the licence). `target` is the running executable.
static func installed_path(path: String, target: String) -> String:
	var i := target.rfind(".app/Contents/MacOS/")
	if i > 0:
		# a Mac: the zip holds Frontline.app, whatever this copy has been renamed
		var j := path.find(".app/")
		return target.substr(0, i + 5) + path.substr(j + 5) if j > 0 and not path.substr(0, j).contains("/") else ""
	var file := path.get_file()
	if file in ["Frontline.exe", "Frontline.x86_64"]:
		return target
	if file in ["frontline_sim.dll", "libfrontline_sim.so"]:
		return target.get_base_dir().path_join(file)
	return ""


## What it takes to get from the installation `old` describes (checked against
## the files on disk around `target`) to `fresh`:
##   have      {piece id: [file on disk, offset, size]} for the pieces to copy
##   requests  [[first byte, byte after the last, [pieces of fresh in it]]]
##   download  bytes those requests fetch
##   reused    bytes of the new files that are already here
##   total     bytes of the new files
static func plan(old: Dictionary, fresh: Dictionary, target: String) -> Dictionary:
	var have := {}
	var old_chunks: Array = old.get("chunks", [])
	var old_files: Array = old.get("files", [])
	for f: Dictionary in old_files:
		var local := installed_path(String(f.path), target)
		if local == "" or not FileAccess.file_exists(local):
			continue
		# only a file that is exactly the released one has its pieces where the manifest says
		var file := FileAccess.open(local, FileAccess.READ)
		if file == null or file.get_length() != int(f.size):
			continue
		file.close()
		if FileAccess.get_sha256(local) != String(f.sha256):
			continue
		var at := 0
		var row: Array = f.chunks
		for k: Variant in row:
			var c: Array = old_chunks[int(k)]
			if not have.has(c[ID]):
				have[c[ID]] = [local, at, int(c[SIZE])]
			at += int(c[SIZE])
	var chunks: Array = fresh.chunks
	var wanted := {}
	var total := 0
	var reused := 0
	var fresh_files: Array = fresh.files
	for f: Dictionary in fresh_files:
		total += int(f.size)
		var row: Array = f.chunks
		for k: Variant in row:
			var c: Array = chunks[int(k)]
			if have.has(c[ID]) and (have[c[ID]] as Array)[2] == int(c[SIZE]):
				reused += int(c[SIZE])
			else:
				wanted[int(k)] = true
	var order: Array = wanted.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return int((chunks[a] as Array)[AT]) < int((chunks[b] as Array)[AT]))
	var requests: Array = []
	var download := 0
	for k: int in order:
		var c: Array = chunks[k]
		var from := int(c[AT])
		var to := from + int(c[PACKED])
		var last: Array = requests.back() if not requests.is_empty() else []
		if not last.is_empty() and from - int(last[1]) <= JOIN_GAP and to - int(last[0]) <= MAX_REQUEST:
			download += to - int(last[1])
			last[1] = to
			(last[2] as Array).append(k)
		else:
			download += to - from
			requests.append([from, to, [k]])
	return {"have": have, "requests": requests, "download": download, "reused": reused, "total": total}


## The pieces in what one request brought back (`body`, the pack from byte
## `from` on), added to `fetched` ({piece of fresh: its bytes as packed}).
## False if the body is short.
static func take(fresh: Dictionary, request: Array, body: PackedByteArray, fetched: Dictionary) -> bool:
	var from := int(request[0])
	if body.size() != int(request[1]) - from:
		return false
	var chunks: Array = fresh.chunks
	var inside: Array = request[2]
	for k: int in inside:
		var c: Array = chunks[k]
		fetched[k] = body.slice(int(c[AT]) - from, int(c[AT]) - from + int(c[PACKED]))
	return true


## Put the new release's files together, from the pieces on disk (`have`) and
## the fetched ones, into a zip at `zip_path` like the release's own. "" when
## every file came out with the checksum its manifest gives, else what went wrong.
static func assemble(fresh: Dictionary, have: Dictionary, fetched: Dictionary, zip_path: String) -> String:
	var zip := ZIPPacker.new()
	if zip.open(zip_path) != OK:
		return "The update couldn't be written to disk."
	# the files are already as small as they'll get where it matters, and this
	# zip lives a few seconds: don't spend them squeezing it
	zip.compression_level = 0
	var problem := _assemble_into(zip, fresh, have, fetched)
	zip.close()
	if problem != "":
		DirAccess.remove_absolute(zip_path)
	return problem


static func _assemble_into(zip: ZIPPacker, fresh: Dictionary, have: Dictionary, fetched: Dictionary) -> String:
	var chunks: Array = fresh.chunks
	var open := {}  # the files on disk being copied from, by path
	var files: Array = fresh.files
	for f: Dictionary in files:
		if zip.start_file(String(f.path)) != OK:
			return "The update couldn't be written to disk."
		var sum := HashingContext.new()
		sum.start(HashingContext.HASH_SHA256)
		var size := 0
		var row: Array = f.chunks
		for k: Variant in row:
			var c: Array = chunks[int(k)]
			var piece: PackedByteArray
			if fetched.has(int(k)):
				piece = fetched[int(k)]
				if int(c[PACKED]) != int(c[SIZE]):  # equal sizes: it was stored as it is
					piece = piece.decompress(int(c[SIZE]), FileAccess.COMPRESSION_DEFLATE)
			elif have.has(c[ID]):
				var where: Array = have[c[ID]]
				if not open.has(where[0]):
					open[where[0]] = FileAccess.open(String(where[0]), FileAccess.READ)
				var source: FileAccess = open[where[0]]
				if source == null:
					return "The game's own files couldn't be read."
				source.seek(int(where[1]))
				piece = source.get_buffer(int(where[2]))
			if piece.size() != int(c[SIZE]):
				return "A part of the update is missing or damaged."
			sum.update(piece)
			size += piece.size()
			if zip.write_file(piece) != OK:
				return "The update couldn't be written to disk (is the disk full?)."
		zip.close_file()
		if size != int(f.size) or sum.finish().hex_encode() != String(f.sha256):
			return "The patched game doesn't match the release (its checksum is wrong)."
	return ""
