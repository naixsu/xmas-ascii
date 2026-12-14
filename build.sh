#!/usr/bin/env bash
# Builds index.html: the whole game in one password-protected file.
#
#   ./build.sh
#
# It asks for the password. index.html is the page GitHub Pages serves.
# memories.js and photos/ are not encrypted, so .gitignore keeps them out of git.
set -euo pipefail
cd "$(dirname "$0")"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# 1. Bundle game.html, memories.js and the photos into one page.
#    Photos are shrunk to 1200 px on the long side, which is more than a phone card shows.
python3 - "$work/index.html" <<'EOF'
import base64, io, re, sys
from PIL import Image, ImageOps

memories = open("memories.js", encoding="utf-8").read()
for path in sorted(set(re.findall(r'"(photos/[^"]+)"', memories))):
    image = ImageOps.exif_transpose(Image.open(path)).convert("RGB")
    image.thumbnail((1200, 1200))
    buffer = io.BytesIO()
    image.save(buffer, "JPEG", quality=80, optimize=True)
    data = "data:image/jpeg;base64," + base64.b64encode(buffer.getvalue()).decode()
    memories = memories.replace('"' + path + '"', '"' + data + '"')
    print(f"  {path}: {buffer.tell() // 1024} KB")

game = open("game.html", encoding="utf-8").read()
tag = '<script src="memories.js"></script>'
assert tag in game, "game.html no longer loads memories.js the expected way"
page = game.replace(tag, "<script>\n" + memories + "\n</script>")
open(sys.argv[1], "w", encoding="utf-8").write(page)
print(f"  bundled page: {len(page) // 1024} KB")
EOF

# 2. Encrypt it. StatiCrypt asks for the password, so it never appears in a file
#    or in your shell history. The "remember me" box saves it on her phone.
#    lock.html is the ASCII-style password screen.
npx --yes staticrypt@3 "$work/index.html" -d . -t lock.html \
  --template-title "Our 2026" \
  --template-instructions "Enter the password to open your present." \
  --template-placeholder "password" \
  --template-button "[ open ]" \
  --template-error "not quite. try again." \
  --template-remember "remember me on this device" \
  --template-toggle-show "show password" \
  --template-toggle-hide "hide password"

echo
echo "Done: index.html ($(du -k index.html | cut -f1) KB) is encrypted and safe to push."
