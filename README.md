# Tallow

Tallow warms your Mac's screen after sunset and keeps it warm until you wake up. It's an open-source replacement for f.lux: a small native menu-bar app with no accounts or telemetry.

It's early: the menu-bar app and its settings work, and on first launch it takes its colors, wake time and place from f.lux's settings. Effects such as Darkroom, global shortcuts and releases are still to come.

## Building

Tallow builds with the Swift toolchain and macOS SDK from Nix; Xcode isn't needed. In the dev shell (`direnv allow`, or `nix develop`):

```sh
just run     # build Tallow.app into .build and open it
just check
```

## License

[MIT](LICENSE)
