#!/bin/bash
set -e

DEVELOPER_DIR="/Applications/Developer Tools/Xcode.app/Contents/Developer"
export DEVELOPER_DIR

# Auto-increment CFBundleVersion in project.yml
CURRENT_BUILD=$(grep 'CFBundleVersion:' project.yml | grep -o '"[0-9]*"' | tr -d '"')
NEW_BUILD=$((CURRENT_BUILD + 1))
sed -i '' "s/CFBundleVersion: \"${CURRENT_BUILD}\"/CFBundleVersion: \"${NEW_BUILD}\"/" project.yml
echo "📦 Build number: ${CURRENT_BUILD} → ${NEW_BUILD}"

# Regenerate project
xcodegen generate

# Build
xcodebuild -project WifiIPSwitcher.xcodeproj \
  -scheme WifiIPSwitcher \
  -configuration Debug \
  build \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO \
  2>&1 | grep -E "error:|warning:|BUILD|FAILED|SUCCEEDED"

BUILT_APP=$(find ~/Library/Developer/Xcode/DerivedData/WifiIPSwitcher-*/Build/Products/Debug/WifiIPSwitcher.app -maxdepth 0 2>/dev/null | head -1)

if [ -z "$BUILT_APP" ]; then
  echo "❌ Could not find built app"
  exit 1
fi

# Kill running instance
pkill -x WifiIPSwitcher 2>/dev/null || true
sleep 0.5

# Copy to /Applications
cp -R "$BUILT_APP" /Applications/
echo "✅ Installed to /Applications/WifiIPSwitcher.app"

# Refresh LaunchServices icon cache and restart Dock
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f /Applications/WifiIPSwitcher.app
killall Dock
echo "🔄 Icon cache refreshed"

# Launch
open /Applications/WifiIPSwitcher.app
echo "🚀 Launched"
