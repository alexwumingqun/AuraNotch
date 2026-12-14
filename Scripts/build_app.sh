#!/usr/bin/env zsh
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_DIR"

VERSION="${AURA_VERSION:-1.1.0}"
BUILD_NUMBER="${AURA_BUILD_NUMBER:-3}"

echo "🔨 Building AuraNotch executable..."
swift build --disable-sandbox -c release

BIN_PATH="$(swift build --disable-sandbox -c release --show-bin-path)/AuraNotch"
APP_BUNDLE="$PROJECT_DIR/build/AuraNotch.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BIN_PATH" "$MACOS_DIR/AuraNotch"
chmod +x "$MACOS_DIR/AuraNotch"

# Ensure AppIcon.icns is present
if [ ! -f "$PROJECT_DIR/Resources/AppIcon.icns" ]; then
    echo "🎨 Generating AppIcon.icns..."
    swift "$PROJECT_DIR/Scripts/generate_icon.swift"
fi
cp "$PROJECT_DIR/Resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"

# Copy Apple Mandatory Privacy Manifest
if [ -f "$PROJECT_DIR/Resources/PrivacyInfo.xcprivacy" ]; then
    cp "$PROJECT_DIR/Resources/PrivacyInfo.xcprivacy" "$RESOURCES_DIR/PrivacyInfo.xcprivacy"
fi

cat > "$CONTENTS_DIR/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>AuraNotch · 流光岛</string>
    <key>CFBundleExecutable</key>
    <string>AuraNotch</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIconName</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.auranotch.notchisland</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>AuraNotch</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.productivity</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>ITSAppUsesNonExemptEncryption</key>
    <false/>
    <key>NSCameraUsageDescription</key>
    <string>AuraNotch 需要访问前置摄像头以在灵动刘海岛内提供随身美妆镜预览功能。</string>
    <key>NSAppleMusicUsageDescription</key>
    <string>AuraNotch 需要获取当前播放的音乐信息与歌词以在灵动刘海岛内实时呈现。</string>
    <key>NSAppleEventsUsageDescription</key>
    <string>AuraNotch 需要读取 Apple Music / Spotify 播放状态与执行系统快捷指令。</string>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key>
            <string>com.auranotch.notchisland.url</string>
            <key>CFBundleURLSchemes</key>
            <array>
                <string>auranotch</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
EOF

ENTITLEMENTS="${AURA_ENTITLEMENTS:-$PROJECT_DIR/Resources/AuraNotch-Direct.entitlements}"
if [ -f "$ENTITLEMENTS" ]; then
    codesign --force --deep --sign - --entitlements "$ENTITLEMENTS" "$APP_BUNDLE" 2>/dev/null || true
else
    codesign --force --deep --sign - "$APP_BUNDLE" 2>/dev/null || true
fi

echo "✅ Packaged native macOS bundle at: $APP_BUNDLE"
