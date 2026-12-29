"""Finishes Godot's web page: the title and the phone pack."""
import os
import shutil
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


HOME = "https://sazeri02.github.io/godot-game-2/"
# What a chat shows under a link to the game.
swap("<title>Show Jumping</title>", f"""<title>Clear Round</title>
		<meta name="description" content="Show jumping against the clock. Plays in the browser.">
		<meta property="og:title" content="Clear Round">
		<meta property="og:description" content="Show jumping against the clock. Plays in the browser.">
		<meta property="og:type" content="website">
		<meta property="og:image" content="{HOME}link.jpg">
		<meta property="og:image:width" content="1200">
		<meta property="og:image:height" content="630">
		<meta name="twitter:card" content="summary_large_image">""")
shutil.copy(os.path.join(os.path.dirname(os.path.abspath(__file__)), "link.jpg"), out)
swap("const engine = new Engine(GODOT_CONFIG);", """if (matchMedia('(pointer: coarse)').matches) {
	GODOT_CONFIG.mainPack = 'index-phone.pck';
	GODOT_CONFIG.fileSizes = { 'index-phone.pck': %d, 'index.wasm': %d };
}
const engine = new Engine(GODOT_CONFIG);""" % (size("index-phone.pck"), size("index.wasm")))
open(page, "w", encoding="utf-8").write(html)
