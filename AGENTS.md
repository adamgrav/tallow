# AGENTS

Tallow warms a Mac's screen after sunset: an open-source replacement for f.lux, in Swift for macOS 26 and later.

## Working here

- Work on `main`; commit and push there. Commit messages carry no `Co-Authored-By` or other attribution trailers.
- `direnv allow` loads the dev shell from `flake.nix`: Swift, SwiftPM, swift-format, the macOS 26 SDK and just. Xcode is not needed.
- `just check` runs the tests, `swift-format lint --strict` and `nix flake check` (file hooks and nixfmt); CI runs it on every push to main. `just format` applies formatting.
- `just release 1.2.3` sets the version in `App/Info.plist`, commits, tags `v1.2.3` and pushes; `.github/workflows/release.yml` then builds `Tallow.zip`, signed ad hoc, and publishes the GitHub Release.
- Workflows pin each action to a full commit SHA with its version in a comment, and GitHub refuses unpinned ones; Dependabot bumps them monthly.
- `swift test` needs `--disable-xctest` (`just test` passes it): otherwise SwiftPM looks for Xcode's XCTest. Tests use Swift Testing.

## Layout

- `Sources/TallowCore/`: everything that doesn't touch the system: color temperature, the sun, the schedule, transfer tables, `Overrides`, which decides what being off, a pause or an effect puts on screen, `Sky`, which maps solar elevation to the colors of the sky, and `MenuIcon`, which picks the sun, horizon, moon or pause symbol. Deterministic and tested.
- `Sources/TallowDisplay/`: reading, writing and restoring the displays' transfer tables.
- `Sources/Tallow/`: the app. `Engine` keeps the displays at the schedule's color, fades between colors and reapplies after wake or a display change; `MenuIconImage` draws the menu-bar icon. `PopoverView` shows the temperature over a `Seascape`, with `SunCurve` and `WarmthSlider` below. `SettingsView` makes the settings window. `Preferences` stores settings and imports f.lux's once.
- `App/Info.plist`: the bundle's plist. `App/AppIcon.svg`: the Headland sunset, with birds at 256 pixels and above and a solid sun at 16 pixels. `just icon` renders it to `AppIcon.icns` with `rsvg-convert` and `iconutil`, and `just app` bundles it. `just app` builds `.build/Tallow.app`, signed ad hoc unless `TALLOW_SIGNING_IDENTITY` names an identity, set in the environment or an untracked `.env`; `just run` also opens it; `just run-visible` opens it with a Dock icon, so computer-use tools, which only see regular apps, can find it.

## Code

- swift-format's defaults: two-space indents, 100 columns.
- No SwiftUI macros (`@State`, `@Entry`, `@Previewable`): their compiler plugin ships only with Xcode, so the Nix toolchain can't expand them. Keep view state in `@Observable` models; Observation's macros come with the toolchain.
- Work out color in linear light and step temperatures in mireds; transfer tables hold encoded values.
- An idle Tallow should use no CPU and wake rarely: the engine checks the schedule twice a minute and runs a frame timer only while fading. The menu icon follows the engine's schedule tick. The popover's views exist only while it's open. The sky uses the popover's minute timeline and stays independent of display fades.
- f.lux was studied for behavior only: which system calls it makes and when. Don't port or paraphrase its code.
