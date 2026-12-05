#!/bin/bash
# Builds an UNSIGNED Flappy.ipa (Sideloadly signs it with your Apple ID).
# Requires macOS + Xcode + XcodeGen (brew install xcodegen).
set -e
xcodegen generate
xcodebuild -project Flappy.xcodeproj -scheme Flappy -configuration Release \
  -sdk iphoneos -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" clean build
rm -rf Payload Flappy.ipa
mkdir Payload
cp -R build/Build/Products/Release-iphoneos/Flappy.app Payload/
zip -qry Flappy.ipa Payload
echo "Done: Flappy.ipa"
