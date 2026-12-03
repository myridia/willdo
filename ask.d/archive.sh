#!/bin/sh
# id: 7
# group: BUILD
# desc: Archive - Release .xcarchive
. "$(dirname "$0")/lib.sh"

enter
have xcodebuild || fail 'xcodebuild not found - install Xcode'
mkdir -p "$BUILD_DIR"
archive="$BUILD_DIR/Willdo.xcarchive"
rm -rf "$archive"
xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$archive" \
  -allowProvisioningUpdates archive || fail 'archive failed'
printf 'ok    %s\n' "$archive"
