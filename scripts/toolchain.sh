# Sourced by the other scripts. Picks the SDK and Swift Testing flags for the installed toolchain.
#
# With full Xcode nothing special is needed. With only the Command Line Tools on macOS 27, two workarounds apply:
#  - The macOS 27 SDK turns SwiftUI's @State into a macro whose plugin ships only with Xcode, so build against
#    the newest Command Line Tools SDK that still has the property wrapper (26.5).
#  - The Command Line Tools' build system doesn't pass Swift Testing's macro plugin, so pass its path explicitly.
CLT=/Library/Developer/CommandLineTools
TEST_FLAGS=()
if [[ "$(xcode-select -p 2>/dev/null)" == "$CLT" ]]; then
  if [[ -z "${SDKROOT:-}" ]]; then
    for sdk in $CLT/SDKs/MacOSX26.5.sdk $CLT/SDKs/MacOSX26.sdk; do
      [[ -d "$sdk" ]] && export SDKROOT="$sdk" && break
    done
  fi
  [[ -d $CLT/usr/lib/swift/host/plugins/testing ]] && TEST_FLAGS=(-Xswiftc -plugin-path -Xswiftc $CLT/usr/lib/swift/host/plugins/testing)
fi
echo "→ Toolchain: $(xcode-select -p 2>/dev/null || echo unknown), SDK: ${SDKROOT:-default}"
