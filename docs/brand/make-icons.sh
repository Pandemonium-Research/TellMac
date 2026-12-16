#!/bin/sh
# Turns TellMac's brand SVGs into PNGs and AppIcon.icns (DECISIONS.md D-020).
# Needs rsvg-convert (Homebrew's librsvg) and macOS's iconutil. Run from anywhere:
#   python3 docs/brand/make_svgs.py && sh docs/brand/make-icons.sh
set -eu
cd "$(dirname "$0")"

command -v rsvg-convert >/dev/null || { echo "rsvg-convert is missing (brew install librsvg)"; exit 1; }

# App icon: every size macOS asks for, then one .icns.
set_dir=$(mktemp -d)/AppIcon.iconset
mkdir -p "$set_dir"
for size in 16 32 128 256 512; do
    rsvg-convert -w $size -h $size icon.svg -o "$set_dir/icon_${size}x${size}.png"
    rsvg-convert -w $((size * 2)) -h $((size * 2)) icon.svg -o "$set_dir/icon_${size}x${size}@2x.png"
done
iconutil -c icns "$set_dir" -o AppIcon.icns

# Pictures for pages and the README.
rsvg-convert -w 1024 -h 1024 icon.svg -o icon-1024.png
rsvg-convert -w 256 -h 256 icon.svg -o icon-256.png
rsvg-convert -w 128 -h 128 icon-inline.svg -o icon-inline-128.png   # beside text, shown at 40–64 px

# Menu-bar icon: a template image at 1× and 2× (the file names end in "Template" so AppKit tints it).
rsvg-convert -w 18 -h 18 menubar-template.svg -o MenuBarIconTemplate.png
rsvg-convert -w 36 -h 36 menubar-template.svg -o MenuBarIconTemplate@2x.png

echo "Made AppIcon.icns, icon-1024.png, icon-256.png, icon-inline-128.png and MenuBarIconTemplate.png (1× and 2×)."
