#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
RUNTIME_ROOT="${H3LOCAL_RUNTIME_ROOT:-$PWD/vendor/h3-ncnn-vulkan}"
swift build -c release --arch arm64
APP="${H3LOCAL_APP_OUTPUT:-release/H3 Local.app}"
mkdir -p "$APP/Contents/"{MacOS,Resources/bin,Resources/Licenses,Frameworks}
chmod -R u+w "$APP"
BIN_DIR="$(swift build -c release --arch arm64 --show-bin-path)"
cp "$BIN_DIR/H3Local" "$APP/Contents/MacOS/H3Local"
cp -R Resources/. "$APP/Contents/Resources/"
xcrun actool Assets.xcassets --compile "$APP/Contents/Resources" --platform macosx --minimum-deployment-target 26.0 --accent-color AccentColor
cp "$RUNTIME_ROOT/build/h3-ncnn-vulkan" "$APP/Contents/Resources/bin/"
cp vendor/ffmpeg-8.0.1/ffmpeg "$APP/Contents/Resources/bin/"
cp /opt/homebrew/opt/libomp/lib/libomp.dylib "$APP/Contents/Frameworks/"
install_name_tool -change /opt/homebrew/opt/libomp/lib/libomp.dylib '@executable_path/../../Frameworks/libomp.dylib' "$APP/Contents/Resources/bin/h3-ncnn-vulkan"
install_name_tool -id '@rpath/libomp.dylib' "$APP/Contents/Frameworks/libomp.dylib"
cp "$RUNTIME_ROOT"/build/deps-install/licenses/* "$APP/Contents/Resources/Licenses/"
cp "$RUNTIME_ROOT/LICENSE" "$APP/Contents/Resources/Licenses/h3-ncnn-vulkan-Apache-2.0.txt"
cp "$RUNTIME_ROOT/src/ncnn/LICENSE.txt" "$APP/Contents/Resources/Licenses/ncnn-BSD-3-Clause.txt"
cp "$RUNTIME_ROOT/src/ncnn/glslang/LICENSE.txt" "$APP/Contents/Resources/Licenses/glslang-LICENSE.txt"
cp /opt/homebrew/opt/molten-vk/LICENSE "$APP/Contents/Resources/Licenses/MoltenVK-Apache-2.0.txt"
cp /opt/homebrew/opt/libomp/LICENSE.TXT "$APP/Contents/Resources/Licenses/LLVM-OpenMP-LICENSE.txt"
cp vendor/ffmpeg-8.0.1/COPYING.LGPLv2.1 "$APP/Contents/Resources/Licenses/FFmpeg-LGPLv2.1.txt"
cp vendor/ffmpeg-8.0.1.tar.xz "$APP/Contents/Resources/"
cp scripts/build-ffmpeg.sh "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>H3 Local</string>
<key>CFBundleDisplayName</key><string>H3 Local</string>
<key>CFBundleIdentifier</key><string>com.timothynice.h3local</string>
<key>CFBundleExecutable</key><string>H3Local</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSAccentColorName</key><string>AccentColor</string>
<key>NSRemovableVolumesUsageDescription</key><string>H3 Local reads model weights and writes generation scratch files on your selected drive.</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>NSHumanReadableCopyright</key><string>Copyright © 2026 Timothy Nice. Third-party components retain their own licenses.</string>
</dict></plist>
PLIST
IDENTITY="Developer ID Application: Timothy Nice (B7VLZJMQAL)"
for file in "$APP/Contents/Frameworks/libomp.dylib" "$APP/Contents/Resources/bin/h3-ncnn-vulkan" "$APP/Contents/Resources/bin/ffmpeg"; do
  codesign --force --options runtime --timestamp --sign "$IDENTITY" "$file"
done
codesign --force --options runtime --timestamp --sign "$IDENTITY" "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"
