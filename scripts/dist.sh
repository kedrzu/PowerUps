#!/usr/bin/env bash
# Builds a release of PowerUps: Release configuration signed with Developer ID, notarized, stapled,
# and packed as `dist/PowerUps-<version>.zip`. Run through `make dist`, which generates the project
# first; locally as `bun run release:signed` (secrets from the store), in CI by `release.yml`.
#
# Reads from the environment (the names are the secret store's and GitHub's, docs/RELEASING.md):
#   APPLE_CERTIFICATE, APPLE_CERTIFICATE_PASSWORD  the Developer ID .p12 (base64) and its password;
#                       when set it is imported into a temporary keychain, so no machine needs the
#                       certificate in its own keychain. When unset, the user's keychains are used.
#   APPLE_SIGNING_IDENTITY                         "Developer ID Application: Name (TEAMID)"
#   APPLE_ID, APPLE_PASSWORD, APPLE_TEAM_ID        notarytool's credentials (app-specific password)
#   VERSION, BUILD_NUMBER                          optional; default to project.yml's values
#   DEVELOPER_DIR                                  set by the Makefile
set -euo pipefail

cd "$(dirname "$0")/.."

for name in APPLE_SIGNING_IDENTITY APPLE_ID APPLE_PASSWORD APPLE_TEAM_ID; do
    if [ -z "${!name:-}" ]; then
        echo "dist: $name is not set. Run it as \`bun run release:signed\` (docs/RELEASING.md)." >&2
        exit 1
    fi
done

VERSION="${VERSION:-$(sed -n "s/^ *MARKETING_VERSION: '\(.*\)'$/\1/p" project.yml)}"
BUILD_NUMBER="${BUILD_NUMBER:-$(sed -n "s/^ *CURRENT_PROJECT_VERSION: '\(.*\)'$/\1/p" project.yml)}"
DERIVED=build/dist
APP="$DERIVED/Build/Products/Release/PowerUps.app"
OUT="dist/PowerUps-$VERSION.zip"
WORK="$(mktemp -d)"

ORIGINAL_KEYCHAINS=()
KEYCHAIN=""

cleanup() {
    if [ -n "$KEYCHAIN" ]; then
        if [ "${#ORIGINAL_KEYCHAINS[@]}" -gt 0 ]; then
            security list-keychains -d user -s "${ORIGINAL_KEYCHAINS[@]}"
        fi
        security delete-keychain "$KEYCHAIN" || true
    fi
    rm -rf "$WORK"
}
trap cleanup EXIT

if [ -n "${APPLE_CERTIFICATE:-}" ]; then
    # A keychain of its own, added to the search list for the length of the build and removed after,
    # so codesign finds the identity without a prompt and nothing stays behind.
    KEYCHAIN="$WORK/powerups-signing.keychain-db"
    KEYCHAIN_PASSWORD="$(uuidgen)"
    security create-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
    security set-keychain-settings -lut 3600 "$KEYCHAIN"
    security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
    printf %s "$APPLE_CERTIFICATE" | base64 --decode >"$WORK/certificate.p12"
    security import "$WORK/certificate.p12" -k "$KEYCHAIN" -P "${APPLE_CERTIFICATE_PASSWORD:-}" \
        -T /usr/bin/codesign -T /usr/bin/security
    rm -f "$WORK/certificate.p12"
    security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KEYCHAIN_PASSWORD" "$KEYCHAIN" >/dev/null

    while IFS= read -r line; do
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line#\"}"
        ORIGINAL_KEYCHAINS+=("${line%\"}")
    done < <(security list-keychains -d user)
    security list-keychains -d user -s "$KEYCHAIN" "${ORIGINAL_KEYCHAINS[@]}"
fi

echo "dist: building PowerUps $VERSION ($BUILD_NUMBER)"
rm -rf "$DERIVED"
"$DEVELOPER_DIR/usr/bin/xcodebuild" -scheme PowerUps -configuration Release -derivedDataPath "$DERIVED" \
    CODE_SIGN_IDENTITY="$APPLE_SIGNING_IDENTITY" \
    MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
    build

# The checks that keep a release from quietly losing what the Accessibility grant depends on.
codesign --verify --strict --deep "$APP"
requirement="$(codesign -d -r- "$APP" 2>&1)"
case "$requirement" in
    *"certificate leaf[subject.OU] = \"$APPLE_TEAM_ID\""*) ;;
    *)
        echo "dist: unexpected designated requirement, the Accessibility grant would not survive it:" >&2
        echo "$requirement" >&2
        exit 1
        ;;
esac
if codesign -d --entitlements - "$APP" 2>/dev/null | grep -q get-task-allow; then
    echo "dist: the app carries get-task-allow, which notarization rejects" >&2
    exit 1
fi

echo "dist: notarizing"
ditto -c -k --keepParent "$APP" "$WORK/notarize.zip"
xcrun notarytool submit "$WORK/notarize.zip" \
    --apple-id "$APPLE_ID" --password "$APPLE_PASSWORD" --team-id "$APPLE_TEAM_ID" \
    --wait --output-format json >"$WORK/notary.json"
status="$(plutil -extract status raw "$WORK/notary.json")"
if [ "$status" != "Accepted" ]; then
    echo "dist: notarization ended as $status" >&2
    xcrun notarytool log "$(plutil -extract id raw "$WORK/notary.json")" \
        --apple-id "$APPLE_ID" --password "$APPLE_PASSWORD" --team-id "$APPLE_TEAM_ID" >&2 || true
    exit 1
fi

xcrun stapler staple "$APP"
spctl --assess --type exec -vv "$APP"

mkdir -p dist
rm -f "$OUT"
ditto -c -k --keepParent "$APP" "$OUT"
echo "dist: $OUT"
