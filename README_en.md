# Strata Remote (strata_remote)

**English** | [简体中文](README.md)

Android app for remotely controlling a local Strata LLM inference service: view the current model, run speed tests, monitor GPU/CPU/memory usage, switch models, and power the PC on remotely (Wake-on-LAN).

**The app contains no built-in addresses, ports, or keys** — all interface information is filled in by the user on the Settings page, making it suitable as a general-purpose open-source tool.

## Screenshots

| Status | Models | Monitor | Power |
|---|---|---|---|
| ![Status page](docs/screenshots/status.jpg) | ![Models page](docs/screenshots/models.jpg) | ![Monitor page](docs/screenshots/monitor.jpg) | ![Power page](docs/screenshots/power.jpg) |

## Features

| Page | Features | Depends on |
|---|---|---|
| Status | Connection status, currently loaded model, one-tap speed test (time to first token / tokens per second) | Inference API |
| Models | Installed model list, switch/load model, unload current instance | Admin API |
| Monitor | GPU utilization/temperature/VRAM/power, CPU load, memory, live generation speed, recent requests (auto-refresh every 4 s) | Admin API |
| Power | Send WoL magic packet; Strata start/stop commands (copyable); optional remote shutdown endpoint | Settings |
| Settings | All interface addresses, WoL parameters, start/stop commands, connection test | — |

## Two-tier API design

The Strata host service listens on two ports:

1. **Inference API** (shared port, listening on `0.0.0.0`): OpenAI-compatible `/v1/models` and `/v1/chat/completions`. Phones on the LAN can connect directly; expose it externally with a reverse proxy (Lucky, Nginx, Cloudflare Tunnel, etc.).
2. **Admin API** (host port, bound to `127.0.0.1` by default): `/api/native` (model list/load) and `/api/monitor` (live telemetry). **A phone cannot reach it directly by default** — proxy it to the LAN or the internet yourself (port forwarding, reverse proxy, or tunnel all work), then fill in the address in Settings. When it is not filled in, the app still shows the current model and runs speed tests; only model switching and monitoring are unavailable.

API key (optional): if the inference API has an API key set, fill it in Settings and it will be sent as `Authorization: Bearer <key>`.

## Wake-on-LAN

- Fill in the target PC's MAC address, broadcast address, and port (default 9) in Settings.
- The WoL magic packet is a LAN UDP broadcast. On the LAN a phone can send it directly and wake the PC; **it also works from outside the LAN** — configure one UDP forward on your router (or NAS) to relay the incoming packet to the LAN broadcast address. The app only sends the packet.

## Parameter examples

All parameters are filled in on the Settings page. Examples below (replace addresses with your own environment):

| Parameter | Example | Notes |
|---|---|---|
| Inference API URL | `http://192.168.1.2:47832` | Strata inference API address. Direct LAN address, or reverse-proxy address from outside the LAN. Required. |
| Admin API URL | `http://192.168.1.2:47831` | Strata admin API (model switching, monitoring). Must be proxied to the LAN/internet first. Optional. |
| API key | (leave empty) | Only fill in if the inference API has a key set. Optional. |
| Target MAC address | `AA:BB:CC:DD:EE:FF` | PC NIC MAC address, used for Wake-on-LAN. |
| Broadcast address | `192.168.1.255` | LAN broadcast address; for waking from outside the LAN you may use a public IP/domain (needs a UDP forward on the router). |
| Port | `9` | WoL port, usually 9. |
| PC SSH address | `192.168.1.2:22` | PC SSH address, used for remote shutdown and starting/stopping Strata. Port defaults to 22 if omitted. |
| SSH username | `your-pc-user` | Login username on the PC. |
| SSH password | (PC login password) | Login password of the PC. |
| Start command | `powershell -Command "Start-Process strata-desktop.exe"` | Command run over SSH to start Strata. |
| Stop command | `taskkill /IM strata.exe /F` | Command run over SSH to stop Strata. |

## Build

```bash
export JAVA_HOME=<path to JDK 17>
export ANDROID_HOME=<path to Android SDK>
export PATH=<flutter bin>:$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$PATH
cd strata_remote
flutter pub get
flutter analyze
flutter test
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk
```

## Tech stack

Flutter (Material 3, light glacier-blue theme); dependencies are only `http` and `shared_preferences`. Settings are persisted in the app's private storage. Speed tests measure time to first token via streaming `/v1/chat/completions` and compute generation speed from `usage.completion_tokens`.

## Known limitations

- Without the admin API proxied, model switching and the monitor page are unavailable (the app states this clearly).
- Waking the PC from outside the LAN requires one UDP forward on the router (or NAS); without it, WoL from outside the LAN will not work.
- The Strata host service has no shutdown API of its own; remote shutdown is optional: point it at any HTTP endpoint and the app sends a POST to it.