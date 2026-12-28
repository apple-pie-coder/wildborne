class_name SmallServer
extends RefCounted
## Plays GitHub for the tests of the download: files under paths, on this machine only.

var port: int
## Path to {"body": PackedByteArray} or {"moved": path} or {"code": 404}. "cut" ends the
## line after that many bytes, once.
var files: Dictionary[String, Dictionary] = {}
var asked: PackedStringArray = []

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
			_answer(_server.take_connection())
		OS.delay_msec(2)


func _answer(line: StreamPeerTCP) -> void:
	var words := ""
	var give_up := Time.get_ticks_msec() + 3000
	while not words.ends_with("\r\n\r\n") and Time.get_ticks_msec() < give_up:
		line.poll()
		if line.get_available_bytes() > 0:
			words += line.get_utf8_string(line.get_available_bytes())
		else:
			OS.delay_msec(1)
	var path := words.get_slice(" ", 1)
	var range_at := words.findn("range: bytes=")
	var from := words.substr(range_at + 13).get_slice("-", 0).to_int() if range_at >= 0 else 0
	asked.append(path if from == 0 else "%s from %d" % [path, from])
	var file: Dictionary = files.get(path, {"code": 404})
	var body: PackedByteArray = file.get("body", PackedByteArray())
	var head := "HTTP/1.1 200 OK\r\n"
	if file.has("moved"):
		head = "HTTP/1.1 302 Found\r\nlocation: %s\r\n" % file["moved"]
	elif file.has("code"):
		head = "HTTP/1.1 %d No\r\n" % file["code"]
	elif from > 0 and not file.get("knows_no_range", false):
		head = "HTTP/1.1 206 Partial Content\r\n"
		body = body.slice(from)
	head += "Content-Length: %d\r\nConnection: close\r\n\r\n" % body.size()
	line.put_data(head.to_utf8_buffer())
	if file.has("cut"):
		body = body.slice(0, file["cut"])
		file.erase("cut")
	if not body.is_empty():
		line.put_data(body)
	# Gives the other side time to read before the line goes away.
	OS.delay_msec(20)
	line.disconnect_from_host()
