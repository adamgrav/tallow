set dotenv-load := false
set shell := ["bash", "-euo", "pipefail", "-c"]

# Show available recipes
default:
    @just --list

# Build in debug
build:
    swift build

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
