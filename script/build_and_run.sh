#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
APP_NAME="BenefitVoiceNavigator"
APP_DISPLAY_NAME="Benefit Voice Navigator"
BUNDLE_ID="com.example.BenefitVoiceNavigator"
MIN_SYSTEM_VERSION="14.0"
CODESIGN_IDENTITY="${BENEFIT_VOICE_NAVIGATOR_CODESIGN_IDENTITY:-}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"
APP_BINARY="$APP_MACOS/$APP_NAME"
INFO_PLIST="$APP_CONTENTS/Info.plist"
PKG_INFO="$APP_CONTENTS/PkgInfo"

if [[ "${CODEX_SANDBOXED_SWIFTPM:-0}" == "1" ]]; then
  export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$ROOT_DIR/.build/clang-module-cache}"
fi

swift_build() {
  if [[ "${CODEX_SANDBOXED_SWIFTPM:-0}" == "1" ]]; then
    swift build --disable-sandbox "$@"
  else
    swift build "$@"
  fi
}

pkill -x "$APP_NAME" >/dev/null 2>&1 || true
pkill -f "$APP_NAME.app/Contents/MacOS/$APP_NAME" >/dev/null 2>&1 || true

swift_build
BUILD_BINARY="$(swift_build --show-bin-path)/$APP_NAME"

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_MACOS"
cp "$BUILD_BINARY" "$APP_BINARY"
chmod +x "$APP_BINARY"

cat >"$INFO_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>$APP_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleDisplayName</key>
  <string>$APP_DISPLAY_NAME</string>
  <key>CFBundleName</key>
  <string>$APP_DISPLAY_NAME</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>LSMinimumSystemVersion</key>
  <string>$MIN_SYSTEM_VERSION</string>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
  <key>NSMicrophoneUsageDescription</key>
  <string>Benefit Voice Navigator uses the microphone for live OpenAI Realtime demo sessions.</string>
</dict>
</plist>
PLIST

printf "APPL????" >"$PKG_INFO"

SIGNING_IDENTITY="$CODESIGN_IDENTITY"
if [[ -z "$SIGNING_IDENTITY" ]]; then
  SIGNING_IDENTITY="-"
fi

/usr/bin/codesign --force --sign "$SIGNING_IDENTITY" --identifier "$BUNDLE_ID" --timestamp=none "$APP_BUNDLE" >/dev/null

open_app() {
  /usr/bin/open -n "$APP_BUNDLE" --args -ApplePersistenceIgnoreState YES
  sleep 0.5
  /usr/bin/osascript -e "tell application id \"$BUNDLE_ID\" to activate" >/dev/null 2>&1 || true
}

visible_window_count() {
  local app_pid="${1:-}"
  if [[ -z "$app_pid" ]]; then
    echo 0
    return
  fi

  /usr/bin/swift -e '
import CoreGraphics
import Foundation

let targetPID = Int32(CommandLine.arguments.dropFirst().first ?? "") ?? -1
let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, CGWindowID(0)) as? [[String: Any]] ?? []
let visibleWindows = windows.filter { window in
    let ownerPID = (window[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value ?? -1
    let layer = (window[kCGWindowLayer as String] as? NSNumber)?.intValue ?? -1
    let bounds = window[kCGWindowBounds as String] as? NSDictionary
    let width = (bounds?["Width"] as? NSNumber)?.doubleValue ?? 0
    let height = (bounds?["Height"] as? NSNumber)?.doubleValue ?? 0
    return ownerPID == targetPID && layer == 0 && width > 0 && height > 0
}
print(visibleWindows.count)
' "$app_pid" 2>/dev/null || echo 0
}

case "$MODE" in
  run)
    open_app
    ;;
  --debug|debug)
    lldb -- "$APP_BINARY"
    ;;
  --logs|logs)
    open_app
    /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\""
    ;;
  --telemetry|telemetry)
    open_app
    /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\""
    ;;
  --verify|verify)
    open_app
    sleep 1
    pgrep -x "$APP_NAME" >/dev/null
    for _ in {1..40}; do
      APP_PID="$(pgrep -x "$APP_NAME" | head -n 1 || true)"
      WINDOW_COUNT="$(visible_window_count "$APP_PID")"
      if [[ "${WINDOW_COUNT:-0}" -gt 0 ]]; then
        exit 0
      fi
      sleep 0.25
    done
    echo "$APP_NAME launched but did not expose a visible app window." >&2
    exit 1
    ;;
  *)
    echo "usage: $0 [run|--debug|--logs|--telemetry|--verify]" >&2
    exit 2
    ;;
esac
