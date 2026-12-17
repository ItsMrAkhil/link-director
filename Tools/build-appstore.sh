#!/bin/bash
# Builds the Mac App Store version of Link Director and packs it for upload.
#
#   Tools/build-appstore.sh <version> <build-number>
#
# With no signing set up, it signs ad hoc so the sandboxed app can be tried on this Mac:
#   open "build/AppStore/Link Director.app"
#
# For the upload, set:
#   TEAM_ID   the 10-character Team ID (developer.apple.com › Account › Membership details)
#   PROFILE   the Mac App Store provisioning profile for app.linkdirector.LinkDirector
# and have the "Apple Distribution" and "3rd Party Mac Developer Installer" (or "Mac Installer
# Distribution") certificates in the keychain: Xcode › Settings › Accounts › Manage Certificates.
# Then upload build/AppStore/Link-Director-<version>.pkg with Transporter.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=${1:?version, like 0.2.5}
BUILD=${2:?build number, higher than the last one uploaded}
APP="build/AppStore/Link Director.app"
ENTITLEMENTS=Resources/AppStore.entitlements

APPSTORE=1 ./build.sh
PLIST="$APP/Contents/Info.plist"
plutil -replace CFBundleShortVersionString -string "$VERSION" "$PLIST"
plutil -replace CFBundleVersion -string "$BUILD" "$PLIST"
# Only standard HTTPS, so App Store Connect needn't ask about export rules on every upload.
plutil -replace ITSAppUsesNonExemptEncryption -bool NO "$PLIST"

if [ -z "${TEAM_ID:-}" ]; then
  codesign --force --sign - --entitlements "$ENTITLEMENTS" "$APP"
  echo "Signed ad hoc, for this Mac only: $APP"
  exit 0
fi

: "${PROFILE:?set PROFILE to the Mac App Store provisioning profile}"
cp "$PROFILE" "$APP/Contents/embedded.provisionprofile"

# The App Store also wants the app and team IDs in the signature.
SIGNED=$(mktemp -d)/entitlements.plist
cp "$ENTITLEMENTS" "$SIGNED"
BUNDLE_ID=$(plutil -extract CFBundleIdentifier raw "$PLIST")
plutil -insert com.apple.application-identifier -string "$TEAM_ID.$BUNDLE_ID" "$SIGNED"
plutil -insert com.apple.developer.team-identifier -string "$TEAM_ID" "$SIGNED"
codesign --force --sign "Apple Distribution" --entitlements "$SIGNED" "$APP"

INSTALLER=$(security find-identity -v | grep -oE '"(3rd Party Mac Developer Installer|Mac Installer Distribution)[^"]*"' | head -1 | tr -d '"' || true)
if [ -z "$INSTALLER" ]; then
  echo "No installer certificate in the keychain. Make one in Xcode › Settings › Accounts › Manage Certificates." >&2
  exit 1
fi
PKG="build/AppStore/Link-Director-$VERSION.pkg"
productbuild --component "$APP" /Applications --sign "$INSTALLER" "$PKG"
echo "Built $PKG. Upload it with Transporter."
