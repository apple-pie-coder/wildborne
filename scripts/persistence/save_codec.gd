class_name SaveCodec
extends RefCounted
## Turns save data into text and back. The text carries its schema version and a
## checksum, so damage is noticed instead of loaded.

const FORMAT := "wildborne-save"


static func encode(payload: Dictionary, version: int) -> String:
	var body := JSON.stringify(payload, "", true, true)
	return JSON.stringify({
		"format": FORMAT, "version": version, "checksum": body.sha256_text(), "payload": body,
	}, "", true, true)


## Returns {"payload", "version"} or {"error"}.
static func decode(text: String) -> Dictionary:
	var reader := JSON.new()
	if text.is_empty() or reader.parse(text) != OK or not reader.data is Dictionary:
		return {"error": "the file is incomplete or not readable"}
	var envelope: Dictionary = reader.data
	if envelope.get("format") != FORMAT:
		return {"error": "this is not a Wildborne save"}
	var body: Variant = envelope.get("payload")
	if not body is String or (body as String).sha256_text() != envelope.get("checksum"):
		return {"error": "the contents do not match their checksum"}
	if reader.parse(body) != OK or not reader.data is Dictionary:
		return {"error": "the contents are not readable"}
	return {"payload": reader.data, "version": Saved.whole(envelope, "version")}
