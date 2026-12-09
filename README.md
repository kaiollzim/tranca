<p align="center">
  <img src="docs/media/icon.png" width="112" alt="Tranca app icon">
</p>

<h1 align="center">Tranca</h1>

<p align="center">
  A native macOS site blocker for addictions and distractions, with a mascot that reacts to what you do.
  <br>
  <sub>Swift · SwiftUI · a root daemon · no Xcode project, no dependencies</sub>
</p>

<p align="center">
  <a href="README.pt-BR.md">Leia em português</a>
</p>

<p align="center">
  <img src="docs/media/home.png" width="860" alt="Tranca home screen: 25 days protected, current streak, distraction allowance and today's numbers">
</p>

## Why

Most blockers treat every site the same and can be switched off in two clicks, which is exactly when you need them most. Tranca separates two problems:

| | Addiction (gambling, adult content…) | Distraction (Instagram, YouTube…) |
|---|---|---|
| When it locks | Always, 24/7, no end date | On a schedule or for a while |
| Using it a little | Not possible | A reason, a 2-minute wait, and a daily allowance |
| Removing a site | A request, a 72-hour wait and a typed sentence (cancelable) | Free while the list isn't locked |
| Slipping | Tico gets hurt and the streak resets; the record and total stay | Uses up allowance and shows in the report |

## A quick tour

### The 2-minute pause

Asking for a few minutes of a distracting site starts a breathing pause. Time only counts while the site is on screen, and the site locks itself again when the minutes run out. Giving up halfway counts as a win.

<p align="center">
  <img src="docs/media/unlock.gif" width="720" alt="Asking to use Instagram for 10 minutes, then giving up during the 2-minute wait">
</p>

### Onboarding in 10 languages

The interface switches language instantly, including right-to-left Arabic. The language also picks the ready-made site packs, built from research on 16 countries.

<p align="center">
  <img src="docs/media/onboarding.gif" width="720" alt="Onboarding: switching between Portuguese, Japanese and English, then writing why you're here">
</p>

### Lists, new blocks and the report

<table>
  <tr>
    <td width="50%"><img src="docs/media/newblock.png" alt="New block written as a sentence: lock Social media and Videos, Monday to Friday, with 20 minutes of allowance"></td>
    <td width="50%"><img src="docs/media/lists.png" alt="Lists screen with sites, allowance and attempts per site"></td>
  </tr>
  <tr>
    <td>A new block reads like a sentence. Each underlined part is a control.</td>
    <td>Lists of sites, with the daily allowance and blocked attempts.</td>
  </tr>
  <tr>
    <td colspan="2"><img src="docs/media/report.png" alt="Report: urges resisted, time distracted, a chart per day, a 30-day addiction calendar and unlocks with their reasons"></td>
  </tr>
  <tr>
    <td colspan="2">The report shows urges resisted, minutes per day against the allowance, a 30-day calendar and every unlock with its reason.</td>
  </tr>
</table>

## How it works

```mermaid
flowchart LR
    App["Tranca.app<br/>SwiftUI window + menu bar"] -- "JSON over a Unix socket" --> Guardian["trancad<br/>root daemon (launchd)"]
    App -- "AppleScript, every 2 s" --> Browser["Front browser tab"]
    Guardian --> Hosts["/etc/hosts<br/>marked section"]
    Guardian --> PF["pf firewall anchor<br/>blocks DoH by IP"]
    Guardian --> Listener["127.77.0.1:80/443<br/>reads SNI, counts the urge"]
```

**The guardian (`trancad`)** runs as root through launchd and makes the decisions. The app only asks.

- Writes a marked section to `/etc/hosts` pointing blocked sites to `127.77.0.1`, and undoes any manual edit within 2 seconds.
- Listens on `127.77.0.1:80/443` only to read the site name (TLS SNI) and count the attempt as an urge resisted.
- Closes encrypted DNS (DoH) servers by name in hosts and by IP in the firewall (`pf` anchor), so Chrome and Firefox can't route around hosts.
- Closes `mask.icloud.com`, which turns off iCloud Private Relay while a block is active (Safari ignores hosts through it).
- Every wait (sessions, 2 minutes, 72 hours) runs on a monotonic clock, so moving the Mac's clock forward does nothing.
- Stopping the guardian does **not** unblock anything: hosts stays as it is.

**The app (`Tranca.app`)** is SwiftUI with a window and a menu bar item.

- Measures time on each distraction site by reading the active tab of the front browser every 2 seconds, only while you're using the computer. It supports Safari, Chrome, Arc, Dia, Brave, Edge, Vivaldi, Opera and their beta channels.
- A distraction unlock stays open only while the app keeps sending heartbeats.

### Engineering notes

- **No Xcode project and no SwiftPM.** The build is a short `swiftc` script, so the whole project builds with the Command Line Tools alone.
- **Shared core.** `TrancaCore` holds the rules, models, hosts editing and protocol, and is compiled into both the daemon and the app. The rules are covered by Swift Testing.
- **Generated code.** Strings for 10 languages, the site packs and the icon set are generated from source files by Python scripts, so nobody edits Swift tables by hand.
- **Custom icon set.** 34 icons drawn on a 24-point grid and converted to SwiftUI `Path`s, with a two-tone style and a bounce animation that respects Reduce Motion.
- **Hard to cheat on purpose.** Waits use monotonic time, the guardian repairs hosts, and removing an addiction site needs a 72-hour wait plus a sentence typed in your own language.

## Project layout

```
Sources/
  TrancaCore/   rules, models, hosts file, socket protocol (shared)
  trancad/      the root daemon
  Tranca/       the SwiftUI app, views, localization
Tests/          Swift Testing suite for the core rules
Data/packs/     site packs research, with sources
scripts/        build, tests, and the code generators
Design/icons/   icon source of truth
```

## Build and run

You only need the Command Line Tools. Xcode isn't required.

```bash
./scripts/test.sh          # core tests (rules, allowance, 72 h, hosts)
./scripts/make-icon.sh     # app icon (once)
./scripts/build.sh         # builds build/Tranca.app
```

Copy `build/Tranca.app` to `/Applications` and open it. The first time, it asks for an administrator password to install the guardian.

The build is signed ad hoc. To use your own certificate, run `SIGN_IDENTITY="Certificate name" ./scripts/build.sh`.

### Try it without installing anything

```bash
./build/trancad --dev /tmp/trd &
TRANCA_SOCKET=/tmp/trd/tranca.sock ./build/Tranca.app/Contents/MacOS/Tranca
```

In `--dev` mode the guardian writes to `/tmp/trd/hosts` and doesn't touch the system. To start it with 24 days of sample data instead, run `python3 scripts/dev/seed.py`.

## Privacy

Everything stays on your Mac. Tranca reads only the address of the front tab, never page contents or what you type, and sends nothing over the network.

## Author

Built by [Kaio Lucas](https://github.com/kaiollzim).
