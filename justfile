set dotenv-load := true
set shell := ["bash", "-euo", "pipefail", "-c"]

# Show available recipes
default:
    @just --list

# Build in debug
build:
    swift build

# Render App/AppIcon.svg into .build/AppIcon.icns
icon:
    rm -rf .build/AppIcon.iconset
    mkdir -p .build/AppIcon.iconset
    for size in 16 32 128 256 512; do \
      for scale in 1 2; do \
        pixels=$((size * scale)); \
        case "$pixels" in 16) art=tiny ;; 32|64|128) art=small ;; *) art=large ;; esac; \
        suffix=""; if (( scale == 2 )); then suffix="@2x"; fi; \
        rsvg-convert -i "$art" -w "$pixels" -h "$pixels" App/AppIcon.svg \
          -o ".build/AppIcon.iconset/icon_${size}x${size}${suffix}.png"; \
      done; \
    done
    /usr/bin/iconutil -c icns .build/AppIcon.iconset -o .build/AppIcon.icns

# Build Tallow.app into .build
app: icon
    swift build -c release --product Tallow
    rm -rf .build/Tallow.app
    mkdir -p .build/Tallow.app/Contents/MacOS .build/Tallow.app/Contents/Resources
    cp "$(swift build -c release --show-bin-path)/Tallow" .build/Tallow.app/Contents/MacOS/
    cp App/Info.plist .build/Tallow.app/Contents/
    cp .build/AppIcon.icns .build/Tallow.app/Contents/Resources/
    /usr/bin/codesign --force --sign "${TALLOW_SIGNING_IDENTITY:--}" .build/Tallow.app

# Build and open Tallow.app, quitting a running copy first
run: app
    pkill -x Tallow || true
    /usr/bin/open .build/Tallow.app

# Build and open Tallow.app with a Dock icon, so computer-use tools can find and drive it
run-visible: app
    pkill -x Tallow || true
    /usr/bin/open .build/Tallow.app --args -visible YES

# Release a version (e.g. 0.2.0): set it in Info.plist, commit, tag and push; CI then
# builds Tallow.zip and publishes the GitHub Release
release version:
    [[ "{{ version }}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Versions look like 1.2.3" >&2; exit 1; }
    [ "$(git branch --show-current)" = main ] || { echo "Release from main" >&2; exit 1; }
    [ -z "$(git status --porcelain)" ] || { echo "Commit or stash your changes first" >&2; exit 1; }
    ! git rev-parse -q --verify "refs/tags/v{{ version }}" >/dev/null || { echo "v{{ version }} is already tagged" >&2; exit 1; }
    build=$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' App/Info.plist) && /usr/libexec/PlistBuddy -c 'Set CFBundleShortVersionString {{ version }}' -c "Set CFBundleVersion $((build + 1))" App/Info.plist
    git commit -q -m "Release {{ version }}" App/Info.plist
    git tag -a "v{{ version }}" -m "Tallow {{ version }}"
    git push --atomic origin main "v{{ version }}"

# Run the tests (SwiftPM looks for Xcode's XCTest unless told not to)
test:
    swift test --disable-xctest

# Formatting, tests and file hooks
check: test
    swift-format lint --strict --recursive Package.swift Sources Tests
    nix flake check

# Apply formatting
format:
    swift-format format --in-place --recursive Package.swift Sources Tests
    nixfmt flake.nix
