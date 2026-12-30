#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "🌿 Installing TouchBar-Terrarium..."

# 1. Stop previous instances if running
pkill -x MTMR 2>/dev/null || true
pkill -x KeepRun 2>/dev/null || true
sleep 0.5

# 2. Install applications to /Applications
for app in "MTMR.app" "PixelWorld Studio.app" "KeepRun.app"; do
  if [[ -d "$DIR/$app" ]]; then
    echo "  -> Installing /Applications/$app"
    rm -rf "/Applications/$app"
    cp -R "$DIR/$app" "/Applications/$app"
    xattr -dr com.apple.quarantine "/Applications/$app" 2>/dev/null || true
  fi
done

# 3. Install MTMR PixelWorld preset & avatar weather helper CLI
mkdir -p "$HOME/Library/Application Support/MTMR"
if [[ -f "$DIR/items.json" ]]; then
  cp "$DIR/items.json" "$HOME/Library/Application Support/MTMR/items.json"
fi

mkdir -p "$HOME/Library/Application Support/KeepRun/avatar/guest"
if [[ -f "$DIR/keeprun-avatar" ]]; then
  cp "$DIR/keeprun-avatar" "$HOME/Library/Application Support/KeepRun/avatar/keeprun-avatar"
  chmod +x "$HOME/Library/Application Support/KeepRun/avatar/keeprun-avatar"
fi

# 4. Register URL schemes & launch
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f \
  /Applications/MTMR.app "/Applications/PixelWorld Studio.app" /Applications/KeepRun.app >/dev/null 2>&1 || true

echo "🚀 Launching KeepRun & TouchBar-Terrarium..."
[[ -d "/Applications/KeepRun.app" ]] && open /Applications/KeepRun.app
[[ -d "/Applications/MTMR.app" ]] && open /Applications/MTMR.app
sleep 1.2
[[ -d "/Applications/PixelWorld Studio.app" ]] && open "/Applications/PixelWorld Studio.app"

echo ""
echo "✅ Installed! Enjoy your TouchBar Terrarium!"
echo "   Tip: Grant Accessibility permission to KeepRun.app in System Settings if you want Touch Bar always-awake."
