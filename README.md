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
- To build from source: Xcode or the Xcode Command Line Tools (`xcode-select --install`)

FanPilot was tested on a 13-inch M1 MacBook Pro. Other Apple Silicon Macs should work, but the sensor names can be different on some models. If temperatures look wrong on your Mac, please open an issue and include the output of `swift run smcprobe`.

## Download

1. Download the latest `FanPilot-x.y.z.dmg` from the [Releases page](https://github.com/ozardali/fanpilot/releases/latest).
2. Open the DMG and drag **FanPilot** to the **Applications** folder.
3. Open FanPilot from Applications.

## Build from source

```sh
git clone https://github.com/ozardali/fanpilot.git
cd fanpilot
./scripts/build-app.sh
open build/FanPilot.app
```

The app is built to `build/FanPilot.app`. You can move it to your Applications folder if you like.

macOS only runs the fan helper when the app has a real signature. To use fan control with your own build, sign it with your Developer ID:

```sh
SIGN_ID="Developer ID Application: Your Name (TEAMID)" ./scripts/build-app.sh
```

To build a DMG like the one on the Releases page, run `./scripts/make-dmg.sh`. The DMG is saved to `build/`.

## Turn on fan control

FanPilot can read temperatures and fan speed without any special permission. Changing the fan speed needs a small helper that runs in the background with root access. You turn it on one time:

1. Click the FanPilot icon in the menu bar and click **Enable Fan Control**.
2. macOS opens **System Settings > General > Login Items**. Scroll down to **Background App Activity** and turn on **FanPilot**.

That is all. The helper is part of the app, so there is nothing else to install. It only accepts commands from FanPilot itself, and when FanPilot quits, it gives the fan back to macOS.

To turn fan control off, switch FanPilot off in the same place. If you delete the app, macOS removes the helper too.

## Uninstall

Click the FanPilot icon in the menu bar and click **Uninstall…**. FanPilot gives the fan back to macOS, removes its background helper and settings, and moves itself to the Trash.

To remove everything from the Terminal instead, run:

```sh
osascript -e 'quit app "FanPilot"'
sudo launchctl bootout system/io.github.fanpilot.helper
rm -rf /Applications/FanPilot.app
defaults delete io.github.fanpilot
```

The first command quits FanPilot, which gives the fan back to macOS. The second stops the background helper. The last two delete the app and its settings. If a command says it found nothing, that part is already gone.

## How it works

- FanPilot talks to the System Management Controller (SMC), the chip that manages temperatures and fans on a Mac.
- The fan helper is a launch daemon inside the app, registered with Apple's SMAppService. The app sends it commands over XPC.
- The CPU temperature is the average of the per-core sensors (`Tp?a` for performance cores, `Te?a` for efficiency cores). The values are smoothed over about 6 seconds, so short spikes do not make the number jump.
- FanPilot checks the sensors every 5 seconds when the panel is closed. It checks every 2 seconds when the panel is open or when By temperature mode is on.

## Project layout

| Folder | What it contains |
|---|---|
| `Sources/CSMC` | Low level SMC access in C |
| `Sources/SMCKit` | Swift code for reading sensors and controlling the fan |
| `Sources/FanPilot` | The menu bar app |
| `Sources/fanpilot-helper` | The background helper that changes the fan speed |
| `Sources/smcprobe` | A developer tool that lists all SMC temperature and fan keys |
| `scripts` | Build and DMG scripts |

`swift run smcprobe` lists every temperature and fan value the SMC gives. `swift run smcprobe cpu` prints the CPU temperatures every 2 seconds.

## A word of caution

FanPilot writes to the SMC to change the fan speed. It never lets the fan go below its minimum speed, and macOS still protects the chip from overheating. But use fan control at your own risk. Very high fixed speeds use more battery and make the fan wear out faster.

Do not run FanPilot together with another fan control app (like Macs Fan Control or TG Pro) in a control mode. Both apps will try to set the fan speed, and they will fight each other. Using the other app only to watch temperatures is fine.

## License

FanPilot is released under the [MIT License](LICENSE).
