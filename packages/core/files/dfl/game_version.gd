extends RefCounted
## Which version of the game this is, told from its files: it has to be known before any of the game's scripts load.
## games.json lists the versions the plugins were tested on: {"<print>": "<name>"}.

const PART := 65536

## Sizes of the program and its data, and a hash of the data's first and last 64 KB.
static func fingerprint() -> String:
	var exe := OS.get_executable_path()
	var program := FileAccess.open(exe, FileAccess.READ)
	var data := FileAccess.open(exe.get_basename() + ".pck", FileAccess.READ)
	if program == null or data == null:
		return "unknown"
	var size := data.get_length()
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data.get_buffer(mini(PART, size)))
	data.seek(maxi(0, size - PART))
	hash.update(data.get_buffer(mini(PART, size)))
	return "%d-%d-%s" % [program.get_length(), size, hash.finish().hex_encode().left(16)]

static func tested(list_path: String) -> String:
	var list = JSON.parse_string(FileAccess.get_file_as_string(list_path))
	return str(list.get(fingerprint(), "")) if list is Dictionary else ""
