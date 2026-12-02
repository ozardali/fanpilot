<p align="center">
  <img src="docs/icon.png" width="128" alt="FanPilot icon">
</p>

<h1 align="center">FanPilot</h1>

<p align="center">
  A free, open source menu bar app to monitor CPU temperature and control the fan on Apple Silicon Macs.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-blue" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Apple%20Silicon-arm64-black" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/Swift-6-orange" alt="Swift 6">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT License"></a>
</p>

<p align="center">
  <img src="docs/modes.gif" width="300" alt="FanPilot panel switching between Auto, Fixed RPM and By temperature modes">
</p>

FanPilot is a small menu bar app for Apple Silicon MacBooks. It shows your CPU temperature and fan speed, and it lets you control the fan.

## Features

- Shows the CPU temperature in the menu bar. When the fan is spinning, it also shows the fan speed (for example `52° 2400 RPM`).
- Click the icon to open a panel with more details:
  - CPU average, performance cores, efficiency cores, hottest core and battery temperature
  - Fan speed, fan range and who is controlling the fan right now
- Three fan modes:
  - **Auto:** macOS controls the fan. This is the normal behavior.
  - **Fixed RPM:** the fan always spins at the speed you choose.
  - **By temperature:** you choose a start temperature and a full speed temperature. Below the start temperature, macOS controls the fan. Above it, the fan speed goes up step by step until it reaches the maximum speed at the full speed temperature.
- When you quit the app, the fan always goes back to macOS control.
- Light on resources: about 16 MB of memory and well under 1% CPU.

## Screenshots

| Auto | Fixed RPM | By temperature |
|---|---|---|
| <img src="docs/panel-auto.png" width="240" alt="Auto mode"> | <img src="docs/panel-fixed.png" width="240" alt="Fixed RPM mode"> | <img src="docs/panel-curve.png" width="240" alt="By temperature mode"> |

## Requirements

- A Mac with Apple Silicon and a fan (MacBook Pro, Mac mini, and others). MacBook Air models have no fan, so you can only see temperatures.
- macOS 14 or newer
- Xcode or the Xcode Command Line Tools (`xcode-select --install`)

FanPilot was tested on a 13-inch M1 MacBook Pro. Other Apple Silicon Macs should work, but the sensor names can be different on some models. If temperatures look wrong on your Mac, please open an issue and include the output of `swift run smcprobe`.

## Build and run

```sh
git clone https://github.com/ozardali/fanpilot.git
cd fanpilot
./scripts/build-app.sh
open build/FanPilot.app
```

The app is built to `build/FanPilot.app`. You can move it to your Applications folder if you like.

## Turn on fan control

FanPilot can read temperatures and fan speed without any special permission. But changing the fan speed needs root access. For this, you install a small helper program one time:

```sh
sudo ./scripts/install-helper.sh
```

This script does two things:

1. It copies the helper to `/usr/local/libexec/fanpilot-helper`. The file is owned by root, so other programs cannot change it.
2. It adds a sudoers rule in `/etc/sudoers.d/fanpilot`. This rule lets only your user account run only this helper without a password. It does not give any other root access.

If you do not install the helper, FanPilot still works as a monitor. Only the Fixed RPM and By temperature modes need it.

To remove the helper and the sudoers rule:

```sh
sudo ./scripts/install-helper.sh uninstall
```

You can also test the helper by hand:

```sh
sudo /usr/local/libexec/fanpilot-helper status
sudo /usr/local/libexec/fanpilot-helper set 0 3000
sudo /usr/local/libexec/fanpilot-helper auto
```

## How it works

- FanPilot talks to the System Management Controller (SMC), the chip that manages temperatures and fans on a Mac.
- The CPU temperature is the average of the per-core sensors (`Tp?a` for performance cores, `Te?a` for efficiency cores). The values are smoothed over about 6 seconds, so short spikes do not make the number jump.
- FanPilot checks the sensors every 5 seconds when the panel is closed. It checks every 2 seconds when the panel is open or when By temperature mode is on.

## Project layout

| Folder | What it contains |
|---|---|
| `Sources/CSMC` | Low level SMC access in C |
| `Sources/SMCKit` | Swift code for reading sensors and controlling the fan |
| `Sources/FanPilot` | The menu bar app |
| `Sources/fanpilot-helper` | The root helper that changes the fan speed |
| `Sources/smcprobe` | A developer tool that lists all SMC temperature and fan keys |
| `scripts` | Build and install scripts |

`swift run smcprobe` lists every temperature and fan value the SMC gives. `swift run smcprobe cpu` prints the CPU temperatures every 2 seconds.

## A word of caution

FanPilot writes to the SMC to change the fan speed. It never lets the fan go below its minimum speed, and macOS still protects the chip from overheating. But use fan control at your own risk. Very high fixed speeds use more battery and make the fan wear out faster.

Do not run FanPilot together with another fan control app (like Macs Fan Control or TG Pro) in a control mode. Both apps will try to set the fan speed, and they will fight each other. Using the other app only to watch temperatures is fine.

## License

FanPilot is released under the [MIT License](LICENSE).
