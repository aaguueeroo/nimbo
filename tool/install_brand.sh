#!/bin/sh
# Copies assets/brand/icon.png and launch.png into the iOS project at every
# size it needs. Run from the project folder, after tool/render_brand.dart.
set -e
ICONS=ios/Runner/Assets.xcassets/AppIcon.appiconset
LAUNCH=ios/Runner/Assets.xcassets/LaunchImage.imageset
TMP=$(mktemp -d)

# App icons may not have transparency: go through a format without it.
sips -s format jpeg -s formatOptions 100 assets/brand/icon.png --out "$TMP/icon.jpg" >/dev/null
sips -s format png "$TMP/icon.jpg" --out "$TMP/icon.png" >/dev/null

icon() { sips -z "$2" "$2" "$TMP/icon.png" --out "$ICONS/Icon-App-$1.png" >/dev/null; }
icon 1024x1024@1x 1024
icon 20x20@1x 20;   icon 20x20@2x 40;   icon 20x20@3x 60
icon 29x29@1x 29;   icon 29x29@2x 58;   icon 29x29@3x 87
icon 40x40@1x 40;   icon 40x40@2x 80;   icon 40x40@3x 120
icon 60x60@2x 120;  icon 60x60@3x 180
icon 76x76@1x 76;   icon 76x76@2x 152
icon 83.5x83.5@2x 167

cp assets/brand/launch.png "$LAUNCH/LaunchImage@3x.png"
sips -z 360 400 assets/brand/launch.png --out "$LAUNCH/LaunchImage@2x.png" >/dev/null
sips -z 180 200 assets/brand/launch.png --out "$LAUNCH/LaunchImage.png" >/dev/null
rm -rf "$TMP"
