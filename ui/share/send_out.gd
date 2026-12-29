## Hands a message or a picture to the phone's own share sheet. Where there is
## none, the words go to the clipboard and the picture is downloaded.
extends RefCounted

## `done` gets "sent", "copied", "saved", "closed" or "failed". Call it straight
## from a button: browsers only allow this just after a tap.
static func message(words: String, address: String, done: Callable) -> void:
	if not OS.has_feature("web"):
		DisplayServer.clipboard_set("%s\n%s" % [words, address])
		done.call("copied")
		return
	_run("""
		const words = %s, address = %s;
		const copy = () => navigator.clipboard.writeText(words + '\\n' + address).then(() => tell('copied'), () => tell('failed'));
		if (navigator.share && matchMedia('(pointer: coarse)').matches) {
			navigator.share({text: words, url: address}).then(() => tell('sent'),
				(e) => e.name === 'AbortError' ? tell('closed') : copy());
		} else copy();
	""" % [JSON.stringify(words), JSON.stringify(address)], done)


static func picture(image: Image, file_name: String, done: Callable) -> void:
	var bytes := image.save_jpg_to_buffer(0.92)
	if not OS.has_feature("web"):
		var path := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join(file_name)
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_buffer(bytes)
		done.call("saved" if file else "failed")
		return
	_run("""
		const raw = atob('%s'), bytes = new Uint8Array(raw.length);
		for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i);
		const file = new File([bytes], %s, {type: 'image/jpeg'});
		const save = () => {
			const a = document.createElement('a');
			a.href = URL.createObjectURL(file); a.download = file.name; a.click();
			setTimeout(() => URL.revokeObjectURL(a.href), 10000);
			tell('saved');
		};
		if (matchMedia('(pointer: coarse)').matches && navigator.canShare && navigator.canShare({files: [file]})) {
			navigator.share({files: [file]}).then(() => tell('sent'),
				(e) => e.name === 'AbortError' ? tell('closed') : save());
		} else save();
	""" % [Marshalls.raw_to_base64(bytes), JSON.stringify(file_name)], done)


## The phone's own box to type in: the game's canvas cannot raise its keyboard.
static func ask(question: String, now: String) -> String:
	var answer: Variant = JavaScriptBridge.eval("prompt(%s, %s)" % [JSON.stringify(question), JSON.stringify(now)], true)
	return answer if answer is String else now


static var _reply: JavaScriptObject


static func _run(script: String, done: Callable) -> void:
	# Kept here, because the browser answers after this call has returned.
	_reply = JavaScriptBridge.create_callback(func(args: Array) -> void:
		if done.is_valid():
			done.call(str(args[0])))
	JavaScriptBridge.get_interface("window").set("clearRoundTell", _reply)
	JavaScriptBridge.eval("(() => { const tell = (w) => window.clearRoundTell(w); try { %s } catch (e) { tell('failed'); } })()" % script, true)
