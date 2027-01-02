# PapayaPower

<p align="center"><img src="docs/icon.png" width="128" alt="PapayaPower icon"></p>

Battery health for **Macs, iPhones, iPads, Linux laptops and UPS units** — one native app per
platform, and one view of every computer at home.

- **macOS** — SwiftUI app. The icon lives in the menu bar by default, in the Dock, or in both
  (Settings › General): a compact panel, a PapayaPower window
  (This Mac / History / iPhone & iPad / Network) and a Details window; universal binary
  (Apple silicon + Intel), macOS 13 Ventura or later.
- **Linux** — GTK 4 / libadwaita app, a `papaya` command line, an Omarchy bar widget or a Waybar module
  (built for Omarchy / Hyprland, works on any desktop).

Original code, MIT licence. It reads the same public sources every battery tool reads
(the `AppleSmartBattery` IORegistry entry, `/sys/class/power_supply`, the iOS diagnostics relay,
UPower, Network UPS Tools); nothing is copied from another application.

## Features

| | macOS | Linux |
|---|---|---|
| Charge, health (full charge / design capacity), cycles, temperature, voltage, power in/out, time remaining | ✅ | ✅ |
| Battery identity: manufacturer, model, serial, manufacture date and age; Mac manufacture date from the serial | ✅ | ✅ (what the kernel exposes) |
| Lifetime data recorded by the gas gauge (min/avg/max temperature, max currents, pack voltages, operating time) | ✅ | iOS devices |
| Advanced viewer: every raw key, filterable, copyable | ✅ | ✅ |
| **iPhone / iPad** over USB and Wi-Fi | ✅ MobileDevice | ✅ libimobiledevice |
| History (SQLite), auto-save daily/weekly, charts, CSV export | ✅ | ✅ |
| Menu bar / Waybar with a battery icon (charge, time, watts or health) | ✅ | ✅ |
| Notifications: low battery, low iPhone, UPS on battery / low — once per crossing | ✅ | ✅ |
| **UPS**: USB HID UPS (macOS power sources / UPower) and NUT servers | ✅ | ✅ |
| Printable reports from HTML templates (`$MAC_BATTERY_HEALTH_PERCENT`, `$IOS_BATTERY_CYCLECOUNT`…) | ✅ | ✅ |
| Prometheus Pushgateway export (`papaya_battery_*`, `papaya_ups_*`) | ✅ | ✅ |
| **Network: master / member** — a master sees every computer running PapayaPower | ✅ | planned |

UPS support is written against the macOS IOPowerSources keys and the NUT standard variable
names, and tested with simulated data; it has not yet met real hardware.

## Master and members

Every PapayaPower announces itself with Bonjour (`_papayapower._tcp`) and serves its own
readings, read-only, to local addresses only. In **Settings › Readings › Local network**:

- **Member** (default): sees only its own readings and shares them with the master;
- **Master**: discovers every computer, shows their Macs, iPhones and UPS units, saves them in its
  history and publishes them to the Pushgateway — one place to configure, one credential.

With a **network key** (same value everywhere), members answer only a master that presents it.
The key is read from Settings, else from `~/Library/Application Support/PapayaPower/network.key`,
else from `/Users/Shared/PapayaPower/network.key` (machine-wide, so an administrator can set it
for every account).

On **Linux** the member is the systemd user service `papayapower-peer` (`papaya --serve`): the
same HTTP answer on TCP **47823**, announced through Avahi (`avahi-publish`). The key is
`~/.config/papayapower/network.key`, read on each request. Open TCP 47823 to the LAN in the
firewall; mDNS needs nothing with ufw (its default rules allow it).

## Install

### macOS

Download `PapayaPower-<version>.dmg` from the releases, drag the app to Applications. The app is
not notarised: the first time, open **System Settings › Privacy & Security** and click
**Open Anyway** (or right-click › Open on older systems).

Build it yourself (Xcode or the Swift 6 command line tools):

```bash
cd macos
./make-app.sh              # build/PapayaPower.app, universal
./make-app.sh --install    # … and copy it to /Applications
./make-app.sh --dmg        # … and build build/PapayaPower-<version>.dmg
```

The `papaya` command line ships inside the app (`PapayaPower.app/Contents/Helpers/papaya`):
`papaya`, `--json`, `--raw`, `--metrics`, `--ios`, `--nut host[:port]`, `--peers`.

### Linux (Arch / Omarchy)

```bash
sudo pacman -S --needed python-gobject python-cairo gtk4 libadwaita upower libimobiledevice usbmuxd libnotify
sudo pacman -S --needed avahi    # member: Bonjour announce (usually already there)
cd linux && ./install.sh          # ~/.local, desktop entry, systemd user timer + member service
```

**Omarchy 4** (Quickshell bar): `install.sh` installs and enables the bar widget `local.papaya`
(`linux/omarchy/local.papaya/`); move it with `omarchy bar move`. **Waybar** elsewhere: add the
module from `linux/waybar/papaya.jsonc` and its style from `linux/waybar/papaya.css`.

## Help

The user guide is [`docs/HELP.md`](docs/HELP.md). It is shown by **Menu › Help** on Linux.
On macOS, **Help › PapayaPower Help** (⌘?) opens a searchable help in the language of the app.

## Versions

Versioning follows [Semantic Versioning](https://semver.org): `MAJOR.MINOR.PATCH`.
Each release is a `vX.Y.Z` tag. A macOS release bumps `macos/VERSION` and publishes a DMG.
`linux/papayapower/__init__.py` changes only when the Linux app does (it stayed at 1.1.0
through the macOS-only 1.1.1, 1.2.0, 1.3.0, 1.4.0, 1.4.1, 1.4.2 and 1.5.0).

### 1.5.0 — 2027-01-02

- macOS: says in words whether the charger really charges the Mac: charging, plugged in but the battery
  is draining, charging paused, battery full, on battery. The state is averaged over five minutes, so it
  no longer flips at each reading, and charging interruptions over the past hour are counted.
- macOS: battery power is in watts with its direction (into or out of the battery), no longer in mW. The
  charger's rating is shown apart. The menu bar icon shows an exclamation mark when the battery drains
  although the charger is plugged in.

### 1.4.2 — 2026-12-30

- macOS: the Pushgateway address must be https, on the home network too. An http address is refused under the field and nothing is sent.

### 1.4.1 — 2026-12-29

- Reading the other computers of the local network no longer relies on a value that the Swift
  compiler breaks in optimised builds, which can crash the app.

### 1.4.0 — 2026-12-29

- **Five languages** on macOS: French, English, Dutch, German, Spanish, or the language of the system.
- **Settings**: General holds login, theme, language and icon; readings and local network move to
  Readings; a last tab, About, gives the version, the contact address and the log export.
- **Help** can be searched.
- **Log**: short and bounded, without names, addresses or tokens.

### 1.3.0 — 2026-12-06

- **Where the icon sits**: Settings › Menu Bar, “Show in the menu bar” and “Show in the Dock”.
  Either, or both. The last one cannot be turned off — the other switches on, so the app
  always stays reachable.   Default is the **menu bar only** (the Dock icon of 1.0–1.2 was just
  the regular-app policy, not a choice). Dock only: clicking the icon opens the window, and
  closing the last window quits. The Dock change applies immediately
  (`NSApp.setActivationPolicy`: accessory without the Dock, regular with it).
  A menu-bar-only launch closes the window SwiftUI restores, so the app stays in the
  menu bar. Linux is unchanged.

### 1.2.0 — 2026-12-04

- **Bluetooth LE levels the system omits**: when a connected accessory has no level in
  `system_profiler` (while the Bluetooth menu shows one — Logitech MX Keys S), the app runs the
  `ble-batterie` helper (Rust, `Contents/Helpers`, source in the parc-tools workspace), which
  reads the GATT Battery Service (0x180F / 0x2A19) through CoreBluetooth. macOS asks once for the
  **Bluetooth permission** (`NSBluetoothAlwaysUsageDescription`). Without the helper or the
  permission, the accessory stays listed as "level not reported". The helper is built for the
  build Mac's architecture only.

### 1.1.1 — 2026-12-04

- A **connected** Bluetooth accessory is listed even when macOS publishes no battery level for it
  (shown as "level not reported"). The Logitech MX Keys S reported its level on 2026-11-30, then
  stopped: `system_profiler` still lists it as connected, without `device_batteryLevelMain`, and
  the keyboard vanished from the window while the mouse stayed.

### 1.1.0 — 2026-11-30

- **Bluetooth accessories**: battery level of keyboards, mice, trackpads, headphones (left / right /
  case for earbuds). macOS reads `system_profiler SPBluetoothDataType` (the Bluetooth menu's
  source) once a minute; Linux reads UPower (BlueZ `Battery1` and kernel HID batteries, one entry
  per Bluetooth address). Shown in a **Bluetooth** section (sidebar, menu-bar panel, Waybar
  tooltip, `papaya`, `papaya --bluetooth` on macOS), shared with the master over the network,
  published as `papaya_peripheral_battery_percent{device,device_id,type,host,part}`, and alerted
  below a threshold (default 15 %, Settings › Notifications).
- Members older than 1.1.0 still decode: the `peripherals` key is optional both ways.
- `make-app.sh` builds the universal binary with the Command Line Tools alone (one `swift build`
  per architecture, then `lipo`) when Xcode is not installed; `PAPAYA_BUILD` sets the build
  number for a copy without `.git`.

### 1.0.5 — 2026-10-22

- **Health colour, one scale everywhere** (rings, bars, macOS and Linux): red under 60 %,
  orange under 80 %, papaya up to 95 %, **green above 95 %** — the three macOS views each had
  their own thresholds.
- **Recent iOS in percent only**: when the diagnostics relay answers `MaxCapacity = 100` with no
  mAh and no design capacity (iPhone 13 Pro Max on iOS 27), the value is a charge level, no
  longer published as « 100 mAh full charge ». Health stays unknown for these devices.

### 1.0.4 — 2026-10-22

Linux only (the macOS app is unchanged, no new DMG):

- **Member on Linux**: `papaya --serve` / service `papayapower-peer` answers the master like a
  Mac does (Bonjour through Avahi, TCP 47823, network key, local addresses only). A Linux laptop
  now shows on the master and in its Prometheus export.
- **Omarchy 4 bar widget** `local.papaya` (Quickshell): charge, tooltip, click opens the app.
- **Gauge out of calibration** flagged: when a worn gauge reports more charge left than its own
  full charge capacity, health is marked unreliable (summary, tooltip, window) and no time to
  full is computed. The numbers are still shown as read.

### 1.0.3 — 2026-10-21

- **One window at a time.** More Details…, Lifetime Details… and Open History Viewer close the
  PapayaPower window and open Details on the right item; the menu bar panel's expand button
  brings PapayaPower back.
- **History moves into Details**, as a sidebar entry with a device picker, instead of a third
  window. Deleting a device's whole history moved to the ⋯ toolbar button.
- **UPS section hidden** in the Details sidebar until a UPS is connected (still shown when a
  configured NUT server fails, so the error is visible).
- **Help**: `docs/HELP.md`, shown in a Help window (⌘?, ? buttons) on macOS and a Help dialog on
  Linux.
- Settings › Notifications: stepper first, text on its right — no more clipped labels.

### 1.0.2 — 2026-10-21

- **coconutBattery-style menu bar**: a compact panel (charge, health, time remaining, cycles,
  temperature) with version, settings and an expand button.
- The expand button opens the **PapayaPower** window: This Mac / History / iPhone & iPad /
  Network tabs. Overview, Lifetime and Advanced move to **More Details…**.
- Macs are named after the computer (“Arya’s MacBook Air”), so two Macs of the same family stay
  distinct in the history and in Prometheus.
- Intel Macs: `product-name` ignored when it only repeats the model identifier.
- Pushgateway: first push after 45 s, never an empty push (a PUT replaces the whole group).

### 1.0.1 — 2026-10-21

- Stable signing identity (“PapayaPower Local Signing”): Keychain access and firewall rules
  (Little Snitch) survive rebuilds instead of being asked again for every build.
- App Nap opt-out: a menu-bar-only app had its timers frozen after the first run (no more
  readings, peer fetches or pushes).
- Peer fetch prefers IPv4 and reports a connection stuck “waiting” as a failure.

### 1.0.0 — 2026-10-21

First release, macOS and Linux:

- Mac and laptop batteries: charge, health, cycles, temperature, voltage, power, time remaining,
  battery identity and age, Mac manufacture date from the serial, lifetime data, raw keys.
- iPhone / iPad over USB and Wi-Fi (MobileDevice on macOS, libimobiledevice on Linux).
- UPS: USB (IOPowerSources / UPower) and NUT servers.
- History in SQLite with charts and CSV export; notifications with hysteresis; HTML report
  templates; Prometheus Pushgateway export; `papaya` command line; Waybar module.
- Menu bar battery icon with charge, time, watts or health.
- **Master / member** network mode over Bonjour, with an optional network key.

### 0.x — development, 2026-10-21 (not released)

Iterations numbered after the fact. Built in one day from a feature survey of coconutBattery 4.4 (surface only: classes, services
and template variables; no code copied):

- 0.1 — tabbed main window (Overview / Lifetime / Advanced), iPhone & iPad, history, UPS, Linux
  GTK 4 app and Waybar module.
- 0.2 — battery icon in the menu bar and in Settings.
- 0.3 — discovery of the other computers running PapayaPower (Bonjour + HTTP).
- 0.4 — menu bar window modelled on coconutBattery's (This Mac / History / iPhone/iPad tabs,
  Mac Info and Battery Info popovers).
- 0.5 — master / member roles and the network key; became 1.0.0.

## Privacy

Readings stay on the computer. They leave it only if you turn on the Pushgateway export, or
share them with a master on your local network.

## Licence

MIT — see [LICENSE](LICENSE).
