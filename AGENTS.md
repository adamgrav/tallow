# Working on Tallow

Tallow is a Swift menu-bar app for macOS 26 and later. It adjusts display warmth throughout the day and should do very little work while idle.

## Development

- Work on `main` and push there. Omit attribution trailers from commits.
- Enter the Nix shell with `direnv allow` or `nix develop`. It supplies Swift, SwiftPM, the macOS SDK and the build tools.
- Run `just test` for Swift Testing. It passes `--disable-xctest` so SwiftPM works without Xcode.
- Use `just format` to apply formatting and `just check` to run tests, strict Swift linting and flake checks.
- `just app` builds `.build/Tallow.app`. Signing is ad hoc unless `TALLOW_SIGNING_IDENTITY` is set in the environment or an untracked `.env`.
- `just run` replaces the running copy. `just run-visible` also shows a Dock icon for UI automation.

## Design constraints

- Keep schedule and color calculations in `Sources/TallowCore/`. Calculate in linear light, interpolate temperatures in mireds and store encoded values in display transfer tables.
- Keep system display operations in `Sources/TallowDisplay/`. The app in `Sources/Tallow/` coordinates preferences, display changes and the interface.
- Use `@Observable` models for view state. The Nix toolchain lacks the Xcode plugin for SwiftUI macros such as `@State`, `@Entry` and `@Previewable`.
- Preserve the idle behavior. The engine checks the schedule twice a minute and runs a frame timer only during fades. Only the temperature readout follows each frame. The sky updates once a minute while the popover is open.
- `just icon` selects the tiny, small and large artwork in `App/AppIcon.svg` according to the output size.

## Releases

Pin workflow actions to full commit SHAs and include the version in a comment. From a clean `main`, `just release 1.2.3` updates the version and build number, commits, tags and pushes. The tag workflow runs the checks and publishes the ad hoc signed `Tallow.zip` on GitHub.
