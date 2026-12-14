# Tallow

Tallow warms your Mac's screen after sunset and keeps it warm until you wake up. It's an open-source replacement for f.lux: a small native menu-bar app with no account, no ads and no telemetry.

<p align="center">
  <img src="docs/popover.png" alt="Tallow at sunset with the current screen temperature, today's sun curve, pause controls and effects" width="275">
  &nbsp;
  <img src="docs/settings.png" alt="Tallow's settings: daytime, sunset and bedtime colors, wake time, location and shortcuts" width="480">
</p>

## What it does

- **Follows the sun.** Daytime, sunset and bedtime each have their own color. The screen warms as the sun goes down, warms further an hour before bedtime, and cools again when you wake.
- **Tracks daylight.** The menu bar icon changes from sun to crescent moon. Click it to see the sky shift from blue through orange to deep indigo above the day's warmth schedule.
- **Plans around your wake time.** Bedtime is worked out from when you get up, with an optional sleep-in on weekends.
- **Pauses when you need true color:** for an hour, until sunrise, whenever a chosen app is in front, or in full-screen apps.
- **Effects:** Darkroom (red on black), Movie (a gentler warmth for two and a half hours) and Grayscale.
- **Keyboard shortcuts** to turn it on or off, pause, start Darkroom, and nudge the color warmer or cooler.
- **Dark mode at night**, if you want it to follow the sun too.
- **Picks up where f.lux left off:** on first launch it takes your colors, wake time and location from f.lux's settings.

## Light on your Mac

Tallow sits idle almost all the time. It checks the schedule twice a minute and runs a frame timer only while fading between colors.

| | Tallow | f.lux |
|---|---|---|
| Memory, idle after launch | 12 MB | 23 MB |
| CPU, idle | Under 0.1% | 0% |
| App size | 1.7 MB | 5.5 MB |

After opening and closing the popover, Tallow used about 32 MB at idle on the test Mac. The sky updates once a minute while the popover is open.

## Privacy

Tallow doesn't phone home. It works out where you are from your Mac's time zone, which needs no permission. It goes online only when you search for a place or press "Use my location": Apple Maps then looks up the place's name or coordinates. Settings stay in your Mac's user defaults.

## Install

Tallow needs macOS 26 or later on Apple silicon.

1. Download `Tallow.zip` from the [latest release](https://github.com/adamgrav/tallow/releases/latest), unzip it and move `Tallow.app` to Applications.
2. Open it. macOS will say it can't verify the developer, because releases aren't notarized yet.
3. Open System Settings › Privacy & Security, scroll down and click **Open Anyway**.

Turn on "Open at login" in Tallow's settings to keep it running. If you're moving from f.lux, quit and remove f.lux afterwards so the two don't fight over the screen.

### Build from source

Tallow builds with the Swift toolchain and macOS SDK from Nix; Xcode isn't needed. In the dev shell (`direnv allow`, or `nix develop`):

```sh
just run     # build Tallow.app into .build and open it
just check   # tests, formatting and lints
```

## Uninstall

Quit Tallow from its popover, which puts the screen's colors back, and move `Tallow.app` to the Trash. To remove its settings too:

```sh
defaults delete io.github.adamgrav.Tallow
```

## Credits

The sun's position comes from NOAA's solar equations, and the color of each temperature from Krystek's 1985 approximation of the black-body curve.

Tallow isn't affiliated with f.lux. It was written from scratch: f.lux was studied only from the outside, for what it does and when, and none of its code was copied or translated.

## License

[MIT](LICENSE)
