# Tallow

Tallow warms your Mac's screen after sunset and keeps it warm until you wake up. It's an open-source replacement for f.lux: a small native menu-bar app with no accounts or telemetry.

It's early: only the color math exists so far.

## Building

Tallow builds with the Swift toolchain and macOS SDK from Nix; Xcode isn't needed. In the dev shell (`direnv allow`, or `nix develop`):

```sh
just build
just check
```

## License

[MIT](LICENSE)
