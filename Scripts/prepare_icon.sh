#!/bin/sh
# XcodeGen preGenCommand — App Icon ১০২৪×১০২৪ ও alpha-বিহীন করে (মূল ছবি ১২৫৪×১২৫৪, alpha থাকতে পারে)
# শুধু macOS (sips) এ চলে; ব্যর্থ হলেও build থামাবে না।
ICON="App/Assets.xcassets/AppIcon.appiconset/1024x1024.PNG"
TMP="${TMPDIR:-/tmp}"

if [ ! -f "$ICON" ]; then
  echo "prepare_icon: $ICON পাওয়া যায়নি, বাদ দেওয়া হলো"
  exit 0
fi

if ! command -v sips >/dev/null 2>&1; then
  echo "prepare_icon: sips নেই, বাদ দেওয়া হলো"
  exit 0
fi

sips -g pixelWidth -g pixelHeight "$ICON"
sips -z 1024 1024 "$ICON" --out "$TMP/sk_icon_resized.png" >/dev/null \
  && sips -s format jpeg -s formatOptions best "$TMP/sk_icon_resized.png" --out "$TMP/sk_icon_flat.jpg" >/dev/null \
  && sips -s format png "$TMP/sk_icon_flat.jpg" --out "$ICON" >/dev/null \
  || echo "prepare_icon: কনভার্সিয়ন ব্যর্থ, মূল ছবি অপরিবর্তিত"
sips -g pixelWidth -g pixelHeight -g hasAlpha "$ICON"
exit 0
