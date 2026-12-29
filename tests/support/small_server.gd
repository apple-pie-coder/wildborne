class_name SmallServer
extends RefCounted
## Plays GitHub for the tests of the download: files under paths, on this machine only.

var port: int
## Path to {"body": PackedByteArray} or {"moved": path} or {"code": 404}. "cut" ends the
## line after that many bytes, once.
var files: Dictionary[String, Dictionary] = {}
var asked: PackedStringArray = []
## Ends the line after every answer instead of waiting for the next question.
var hangs_up: bool = false
var lines: int = 0

var _server := TCPServer.new()
var _thread := Thread.new()
var _is_over: bool = false


func start() -> bool:
	for i in 40:
		port = 20000 + randi() % 20000
		if _server.listen(port, "127.0.0.1") == OK:
			_thread.start(_serve)
			return true
	return false


func stop() -> void:
	_is_over = true
	if _thread.is_started():
		_thread.wait_to_finish()
	_server.stop()


func address() -> String:
	return "http://127.0.0.1:%d" % port


func _serve() -> void:
	while not _is_over:
		if _server.is_connection_available():
			var line := _server.take_connection()
			lines += 1
			while _answer(line) and not hangs_up and not _is_over:
				pass
			# Gives the other side time to read before the line goes away.
			OS.delay_msec(20)
			line.disconnect_from_host()
		OS.delay_msec(2)


## False when nothing more can come over this line.
func _answer(line: StreamPeerTCP) -> bool:
	var words := ""
	var give_up := Time.get_ticks_msec() + 3000
	while not words.ends_with("\r\n\r\n"):
		line.poll()
		if _is_over or line.get_status() != StreamPeerTCP.STATUS_CONNECTED or Time.get_ticks_msec() > give_up:
			return false
		if line.get_available_bytes() > 0:
			words += line.get_utf8_string(line.get_available_bytes())
		else:
			OS.delay_msec(1)
	var path := words.get_slice(" ", 1)
	var range_at := words.findn("range: bytes=")
	var part := words.substr(range_at + 13).get_slice("\r", 0) if range_at >= 0 else "0-"
	var from := part.get_slice("-", 0).to_int()
	var until := part.get_slice("-", 1).to_int() + 1 if not part.ends_with("-") else 0
	asked.append(path if from == 0 and until == 0 else ("%s from %d" % [path, from] if until == 0 else "%s from %d to %d" % [path, from, until]))
	var file: Dictionary = files.get(path, {"code": 404})
	var body: PackedByteArray = file.get("body", PackedByteArray())
	var head := "HTTP/1.1 200 OK\r\n"
	if file.has("moved"):
		head = "HTTP/1.1 302 Found\r\nlocation: %s\r\n" % file["moved"]
	elif file.has("code"):
		head = "HTTP/1.1 %d No\r\n" % file["code"]
	elif (from > 0 or until > 0) and not file.get("knows_no_range", false):
		head = "HTTP/1.1 206 Partial Content\r\n"
		body = body.slice(from, until if until > 0 else body.size())
	head += "Content-Length: %d\r\nConnection: %s\r\n\r\n" % [body.size(), "close" if hangs_up else "keep-alive"]
	line.put_data(head.to_utf8_buffer())
	var is_cut := file.has("cut")
	if is_cut:
		body = body.slice(0, file["cut"])
		file.erase("cut")
	if not body.is_empty():
		line.put_data(body)
	return not is_cut
