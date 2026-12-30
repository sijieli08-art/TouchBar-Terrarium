#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR/CustomMTMR"

echo "==> Building CustomMTMR (arm64 Release)..."
xcodebuild -project MTMR.xcodeproj \
  -scheme MTMR \
  -configuration Release \
  -derivedDataPath .build_xcode \
  ARCHS=arm64 \
  ONLY_ACTIVE_ARCH=YES \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO \
  build | tail -n 20

APP_SRC="$ROOT_DIR/CustomMTMR/.build_xcode/Build/Products/Release/MTMR.app"
if [[ ! -d "$APP_SRC" ]]; then
  echo "Error: MTMR.app not found at $APP_SRC" >&2
  exit 1
fi

echo "==> Ad-hoc signing CustomMTMR..."
codesign --force --deep --sign - "$APP_SRC" >/dev/null 2>&1 || true

echo "==> Installing to /Applications/MTMR.app..."
pkill -x MTMR 2>/dev/null || true
sleep 0.4
rm -rf /Applications/MTMR.app
cp -R "$APP_SRC" /Applications/MTMR.app

echo "==> Syncing PixelWorld MTMR/items.json..."
mkdir -p "$HOME/Library/Application Support/MTMR"
cp "$ROOT_DIR/MTMR/items.json" "$HOME/Library/Application Support/MTMR/items.json"

echo "==> Building /Applications/PixelWorld Studio.app launcher..."
STUDIO_APP="/Applications/PixelWorld Studio.app"
rm -rf "$STUDIO_APP"
mkdir -p "$STUDIO_APP/Contents/MacOS" "$STUDIO_APP/Contents/Resources"

cat > /tmp/pw_studio_launcher.swift << 'EOF'
import Cocoa
import Foundation
if let url = URL(string: "pixelworld://studio") {
    let sema = DispatchSemaphore(value: 0)
    NSWorkspace.shared.open(url, configuration: NSWorkspace.OpenConfiguration()) { _, _ in
        sema.signal()
    }
    _ = sema.wait(timeout: .now() + 2.5)
}
EOF
swiftc -O -target arm64-apple-macosx12.0 /tmp/pw_studio_launcher.swift -o "$STUDIO_APP/Contents/MacOS/PixelWorldStudio"
rm -f /tmp/pw_studio_launcher.swift

# Generate crisp orange pixel-robot app icon (.icns)
cat > /tmp/pw_studio_icon.swift << 'EOF'
import Cocoa
let sz = 512
var bytes = [UInt8](repeating: 0, count: sz * sz * 4)
func fill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ hex: UInt32) {
    let r = UInt8((hex >> 16) & 0xFF), g = UInt8((hex >> 8) & 0xFF), b = UInt8(hex & 0xFF)
    for yy in max(0, y)..<min(sz, y + h) {
        for xx in max(0, x)..<min(sz, x + w) {
            let o = (yy * sz + xx) * 4
            bytes[o] = r; bytes[o+1] = g; bytes[o+2] = b; bytes[o+3] = 255
        }
    }
}
// Warm dark rounded squircle card
for y in 0..<sz {
    for x in 0..<sz {
        let dx = Double(x - sz/2) / 228.0
        let dy = Double(y - sz/2) / 228.0
        if pow(abs(dx), 4.6) + pow(abs(dy), 4.6) <= 1.0 {
            let o = (y * sz + x) * 4
            bytes[o] = 22; bytes[o+1] = 20; bytes[o+2] = 24; bytes[o+3] = 255
        }
    }
}
let s = 14, ox = (sz - 24 * s) / 2, oy = (sz - 24 * s) / 2 + 8
func r(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ hex: UInt32) {
    fill(ox + x0 * s, oy + y0 * s, (x1 - x0 + 1) * s, (y1 - y0 + 1) * s, hex)
}
for p in [(5,6), (8,9), (14,15), (17,18)] { r(p.0, 18, p.1, 22, 0xAD5438) }
r(3, 4, 20, 17, 0xDC7856)
r(3, 4, 20, 4, 0xEB9070)
r(3, 16, 20, 17, 0xAD5438)
r(0, 10, 2, 13, 0xDC7856); r(0, 13, 2, 13, 0xAD5438)
r(21, 10, 23, 13, 0xDC7856); r(21, 13, 23, 13, 0xAD5438)
r(7, 8, 8, 11, 0x161110); r(15, 8, 16, 11, 0x161110)
// Sparkle star in top-right corner
fill(376, 84, 16, 48, 0xFFBA42); fill(360, 100, 48, 16, 0xFFBA42)

let data = Data(bytes)
let provider = CGDataProvider(data: data as CFData)!
let cg = CGImage(width: sz, height: sz, bitsPerComponent: 8, bitsPerPixel: 32,
                 bytesPerRow: sz * 4, space: CGColorSpaceCreateDeviceRGB(),
                 bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                 provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
let rep = NSBitmapImageRep(cgImage: cg)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "/tmp/pw_studio_icon_512.png"))
EOF
swift /tmp/pw_studio_icon.swift
rm -f /tmp/pw_studio_icon.swift
rm -rf /tmp/pw_studio.iconset
mkdir -p /tmp/pw_studio.iconset
for px in 16 32 128 256 512; do
  sips -z $px $px /tmp/pw_studio_icon_512.png --out "/tmp/pw_studio.iconset/icon_${px}x${px}.png" >/dev/null
  px2=$((px * 2))
  if [[ $px2 -le 512 ]]; then
    sips -z $px2 $px2 /tmp/pw_studio_icon_512.png --out "/tmp/pw_studio.iconset/icon_${px}x${px}@2x.png" >/dev/null
  fi
done
iconutil -c icns /tmp/pw_studio.iconset -o "$STUDIO_APP/Contents/Resources/AppIcon.icns"
rm -rf /tmp/pw_studio.iconset /tmp/pw_studio_icon_512.png

cat > "$STUDIO_APP/Contents/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>PixelWorldStudio</string>
  <key>CFBundleIdentifier</key>
  <string>com.keeprun.pixelworld.studio</string>
  <key>CFBundleName</key>
  <string>PixelWorld Studio</string>
  <key>CFBundleDisplayName</key>
  <string>PixelWorld Studio</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>12.0</string>
  <key>LSUIElement</key>
  <true/>
</dict>
</plist>
EOF
codesign --force --deep --sign - "$STUDIO_APP" >/dev/null 2>&1 || true

echo "==> Registering URL scheme & Launching CustomMTMR..."
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f /Applications/MTMR.app "$STUDIO_APP" >/dev/null 2>&1 || true
open /Applications/MTMR.app
sleep 1.2
pgrep -fl "MTMR.app/Contents/MacOS/MTMR"
