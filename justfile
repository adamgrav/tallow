set dotenv-load := true
set shell := ["bash", "-euo", "pipefail", "-c"]

# Show available recipes
default:
    @just --list

# Build in debug
build:
    swift build

# Build Tallow.app into .build
app:
    swift build -c release --product Tallow
    rm -rf .build/Tallow.app
    mkdir -p .build/Tallow.app/Contents/MacOS
    cp "$(swift build -c release --show-bin-path)/Tallow" .build/Tallow.app/Contents/MacOS/
    cp App/Info.plist .build/Tallow.app/Contents/
    /usr/bin/codesign --force --sign "${TALLOW_SIGNING_IDENTITY:--}" .build/Tallow.app

# Build and open Tallow.app, quitting a running copy first
run: app
    pkill -x Tallow || true
    /usr/bin/open .build/Tallow.app

# Build and open Tallow.app with a Dock icon, so computer-use tools can find and drive it
run-visible: app
    pkill -x Tallow || true
    /usr/bin/open .build/Tallow.app --args -visible YES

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
