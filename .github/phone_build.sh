#!/bin/sh
# Adds the phone build beside the browser build already exported to $1.
# Phones and tablets load index-phone.pck, the same game with textures no larger
# than 1024 px, which keeps them well under half the graphics memory.
# It edits the .import files, so it only runs on a throwaway checkout (CI).
#   usage: GODOT=path .github/phone_build.sh build/web
set -eu
[ -n "${CI:-}" ] || { echo "phone_build.sh rewrites .import files; run it with CI=1 on a throwaway copy" >&2; exit 1; }
out=$1
for f in $(find assets race -name '*.import'); do
	grep -q '^importer="texture"' "$f" || continue
	case $f in
		# The skies are one strip around the whole arena and go soft at 1024, and so do the faces in the front row.
		*/sky_summer.jpg.import | race/art/sky.jpg.import | */skyline.webp.import | */sky_evening.jpg.import | */evening/crowd.webp.import | \
		*/square/sky.jpg.import | */beach/sky.jpg.import | */lake/sky.jpg.import | */square/front_e.webp.import | */square/church.webp.import) limit=2048 ;;
		# These go all the way round and are only a few hundred pixels tall.
		*/backdrop.webp.import) limit=4096 ;;
		*) limit=1024 ;;
	esac
	sed -i "s|^process/size_limit=.*|process/size_limit=$limit|" "$f"
done
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --export-pack Web "$out/index-phone.pck"
test -s "$out/index-phone.pck"
python3 -I .github/web_shell.py "$out"
