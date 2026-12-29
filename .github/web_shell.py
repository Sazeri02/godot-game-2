"""Finishes Godot's web page: the title and the phone pack."""
import os
import sys

out = sys.argv[1]
page = os.path.join(out, "index.html")
html = open(page, encoding="utf-8").read()


def swap(old: str, new: str) -> None:
    global html
    if html.count(old) != 1:
        sys.exit(f"web_shell.py: expected one {old!r} in {page}")
    html = html.replace(old, new)


def size(name: str) -> int:
    return os.path.getsize(os.path.join(out, name))


swap("<title>Show Jumping</title>", "<title>Clear Round</title>")
swap("const engine = new Engine(GODOT_CONFIG);", """if (matchMedia('(pointer: coarse)').matches) {
	GODOT_CONFIG.mainPack = 'index-phone.pck';
	GODOT_CONFIG.fileSizes = { 'index-phone.pck': %d, 'index.wasm': %d };
}
const engine = new Engine(GODOT_CONFIG);""" % (size("index-phone.pck"), size("index.wasm")))
open(page, "w", encoding="utf-8").write(html)
