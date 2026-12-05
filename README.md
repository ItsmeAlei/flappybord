# Flappy (SwiftUI) -> Sideloadly

## No Mac: GitHub builds it for free
1. New GitHub repo, upload everything in this folder (keep the hidden .github folder).
2. Actions tab > "Build IPA" > Run workflow (also runs on every push).
3. Download the "Flappy-ipa" artifact, unzip to get Flappy.ipa.

## Mac with Xcode
    brew install xcodegen
    ./build.sh

## Install
Sideloadly: plug in iPhone, drag in Flappy.ipa, enter Apple ID, Start.
Then Settings > General > VPN & Device Management > trust your Apple ID.
