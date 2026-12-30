#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
root=$(cd ../.. && pwd)
app="$PWD"
platform=$(uname -s)
verify=false
case "$platform" in
  Linux)
    case ${1:-} in
      '') output="$app/build/linux" ;;
      --verify) output="$app/build/linux-verify" ;;
      *) echo "Linux supports the default build and --verify only." >&2; exit 2 ;;
    esac
    sdk="${XDG_DATA_HOME:-$HOME/.local/share}/bloodbot/wgpu-29.0.1.1"
    if [[ -z ${BLOOD_CC:-} && -x "$sdk/bin/blood-cc" ]]; then
      export BLOOD_CC="$sdk/bin/blood-cc"
    fi
    blood pkg fetch
    ;;
  Darwin) ;;
  *) echo "Unsupported build platform: $platform" >&2; exit 2 ;;
esac

if [[ ${1:-} == --verify || ${1:-} == --verify-host ]]; then
  verify=true
  blood test
  blood check
  blood lint
  stage=$(mktemp -d "${TMPDIR:-/tmp}/blood-verify.XXXXXX")
  trap 'rm -rf "$stage"' EXIT
  cp ./*.blood package.lock "$stage"
  cp tests/verify.blood.in "$stage/driver.blood"
  cd "$stage"
fi

build_resources() (
  cd "$root"
  resources=$1
  jobs=$2
  mkdir -p "$resources" "$jobs"
  pnpm exec tsx packages/core/scripts/blood-bot-assets.mts "$resources"
  pnpm exec tsx packages/i18n/scripts/blood-meetings.mts "$resources"
  pnpm exec tsx packages/page-kit/scripts/blood-page.mts "$resources/page.json"
  if "$verify"; then
    pnpm exec tsx packages/page-kit/scripts/verify-blood-lists.mts "$resources/page.json"
  fi
  pnpm exec esbuild packages/core/scripts/blood-draft.mts --bundle --platform=node --conditions=development --target=node24 --outfile="$jobs/draft.cjs"
  pnpm exec esbuild packages/core/scripts/blood-peer.mts --bundle --platform=node --conditions=development --target=node24 --outfile="$jobs/peer.cjs"
  pnpm exec esbuild packages/i18n/scripts/blood-products.mts --bundle --alias:@lingui/core/macro=./packages/i18n/scripts/blood-english.ts --platform=node --conditions=development --target=node24 --outfile="$jobs/products.cjs"
  pnpm exec esbuild packages/i18n/scripts/blood-cart.mts --bundle --alias:@lingui/core/macro=./packages/i18n/scripts/blood-english.ts --platform=node --conditions=development --target=node24 --outfile="$jobs/cart.cjs"
  pnpm exec esbuild packages/core/scripts/blood-bot-routine-time.mts --bundle --platform=node --target=node24 --outfile="$jobs/routine-time.cjs"
)

if [[ $platform == Linux ]]; then
  jobs="$output/libexec/bloodbot"
  mkdir -p "$output/bin"
  build_resources "$output/share/bloodbot" "$jobs"
  # Copy the actual runtime, not a version manager shim. Local jobs use an
  # empty environment and the same Node permission flags as on macOS.
  node_path=$(node -p 'process.execPath')
  install -m 755 "$node_path" "$jobs/rakazo-node"
  if [[ $(env -i "$jobs/rakazo-node" -p 'process.platform+":"+process.versions.node.split(".")[0]') != linux:24 ]]; then
    echo "Use a Linux Node 24 runtime for BloodBot helpers." >&2
    exit 1
  fi
  if "$verify"; then
    "$jobs/rakazo-node" "$app/tests/cart-checkout.cjs" "$jobs/cart.cjs"
  fi
  blood build -o "$output/bin/BloodBot"
  # Blood can silently compile the headless fallback when SDK headers are absent.
  links=$(ldd "$output/bin/BloodBot")
  for lib in libwgpu_native libxcb libwayland-client libharfbuzz; do
    if [[ $links != *"$lib.so"* || $links == *"not found"* ]]; then
      echo "Incomplete Linux UI dependencies. Check the graphics SDK and driver (see README)." >&2
      echo "$links" >&2
      exit 1
    fi
  done
  exit 0
fi

reader="$app/ReadAloud.swift"
picker="$app/RegionPicker.swift"
audio="$app/live-audio"
page="$app/PageReader.swift"
page_lists="$app/PageLists.swift"
mobile="$root/apps/mobile/modules/rakazo-live-audio/ios"
audio_sources=("$mobile/LiveSpeechPlayer.swift" "$mobile/PCM16.swift" "$audio/LiveAudio.swift")
bundle="$app/build/Blood Bot.app/Contents"
if "$verify"; then
  picker="$app/tests/RegionFixture.swift"
  bundle="$app/build/Verify.app/Contents"
  if [[ $1 == --verify-host ]]; then bundle="$app/build/VerifyHost.app/Contents"; fi
  xcrun swiftc -swift-version 5 "${audio_sources[@]}" "$app/tests/LiveAudioTests.swift" -o "$stage/audio-tests"
  "$stage/audio-tests"
fi
mkdir -p "$bundle/MacOS"
build_resources "$bundle/Resources" "$bundle/Resources"
cp "$app/Info.plist" "$bundle/"
speech="$root/apps/desktop/native/speech"
xcrun swiftc -O -swift-version 5 "$root/apps/blood-bot/Region.swift" "$picker" -o "$bundle/MacOS/rakazo-region"
codesign --force --sign - "$bundle/MacOS/rakazo-region"
helper="$bundle/MacOS/rakazo-speech"
xcrun swiftc -O -swift-version 5 "$speech"/*.swift \
  -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker "$speech/Info.plist" \
  -o "$helper"
codesign --force --sign - "$helper"
xcrun swiftc -O -swift-version 5 "$reader" -o "$bundle/MacOS/rakazo-read-aloud"
codesign --force --sign - "$bundle/MacOS/rakazo-read-aloud"
xcrun swiftc -O -swift-version 5 "$page" "$page_lists" -o "$bundle/MacOS/rakazo-page"
codesign --force --sign - "$bundle/MacOS/rakazo-page"
xcrun swiftc -O -swift-version 5 "${audio_sources[@]}" "$audio/main.swift" \
  -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker "$audio/Info.plist" \
  -o "$bundle/MacOS/rakazo-live-audio"
codesign --force --sign - "$bundle/MacOS/rakazo-live-audio"
bash "$root/apps/blood-bot/bundle-node.sh" "$bundle"
bash "$root/apps/desktop/scripts/bundle-menu-chat.sh" "$bundle"
xcrun swiftc -O -swift-version 5 "$root/apps/blood-bot/ProtectedInput.swift" -o "$bundle/MacOS/rakazo-protected-input"
codesign --force --sign - "$bundle/MacOS/rakazo-protected-input"
(cd "$root" && pnpm exec esbuild packages/core/scripts/blood-protected-input.mts --platform=node --conditions=development --bundle --outfile="$bundle/Resources/protected-input.cjs")
node "$root/apps/desktop/scripts/build-native-call.mjs" "$bundle/Resources/live-call.cjs"
# An ordinary client can build without a release descriptor. Never keep an old
# host or its fixture in a later build that does not ship hosting.
host="$bundle/Resources/native-host"
rm -rf "$host"
if [[ ${1:-} == --verify-host ]]; then
  (cd "$root" && pnpm exec esbuild apps/desktop/src/main/this-computer/companion/host-fixture.ts --bundle --platform=node --target=node24 --outfile="$host/host-fixture.cjs")
elif [[ ${1:-} == --with-host || ( -z ${1:-} && -f "$root/apps/desktop/build/server-bundle.json" ) ]]; then
  node "$root/apps/desktop/scripts/build-native-host.mjs"
  mkdir -p "$host/stack"
  cp "$root/apps/desktop/build/native-host/"{host.cjs,server-bundle.json} "$host/"
  cp "$root/apps/desktop/build/native-host/stack/.env.images.example" "$host/stack/"
fi
blood build -o "$bundle/MacOS/BloodBot"
codesign --force --sign - "${bundle%/Contents}"
codesign --verify --strict --deep "${bundle%/Contents}"
if [[ ${1:-} == --verify || ${1:-} == --verify-host ]]; then
  "$bundle/MacOS/rakazo-node" "$root/apps/blood-bot/tests/protected-caller.cjs" "$bundle/MacOS/rakazo-protected-input"
  "$bundle/MacOS/rakazo-node" "$root/apps/blood-bot/tests/cart-checkout.cjs" "$bundle/Resources/cart.cjs"
fi
