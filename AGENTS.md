# AGENTS

Tallow warms a Mac's screen after sunset: an open-source replacement for f.lux, in Swift for macOS 26 and later.

## Working here

- Work on `main`; commit and push there. Commit messages carry no `Co-Authored-By` or other attribution trailers.
- `direnv allow` loads the dev shell from `flake.nix`: Swift, SwiftPM, swift-format, the macOS 26 SDK and just. Xcode is not needed.
- `just check` runs the tests, `swift-format lint --strict` and `nix flake check` (file hooks and nixfmt). `just format` applies formatting.
- `swift test` needs `--disable-xctest` (`just test` passes it): otherwise SwiftPM looks for Xcode's XCTest. Tests use Swift Testing.

## Layout

- `Sources/TallowCore/`: everything that doesn't touch the system: color temperature, and later the sun, the schedule, effects and transfer tables. Deterministic and tested.

## Code

- swift-format's defaults: two-space indents, 100 columns.
- Work out color in linear light and step temperatures in mireds; transfer tables hold encoded values.
- f.lux was studied for behavior only: which system calls it makes and when. Don't port or paraphrase its code.
