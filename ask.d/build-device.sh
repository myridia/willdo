#!/bin/sh
# id: 6
# group: BUILD
# desc: Build - device app (signing required)
. "$(dirname "$0")/lib.sh"

enter
have xcodebuild || fail 'xcodebuild not found - install Xcode'
xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Debug \
  -destination 'generic/platform=iOS' -derivedDataPath "$BUILD_DIR" \
  -allowProvisioningUpdates build || fail 'device build failed'
printf 'ok    %s/Build/Products/Debug-iphoneos/%s.app\n' "$BUILD_DIR" "$SCHEME"
