**English** | [正體中文](README.zh-TW.md)

# Easy2USB

Share USB devices plugged into one Windows PC with other PCs or Hyper-V virtual machines on your home network.
One small app (`Easy2USB.exe`) does both jobs — share this PC's USB devices, or use devices shared by another PC — switch with the tabs at the top. No command line needed.

Easy2USB is a friendly front end for two open-source projects, downloaded automatically during setup:

- Server: [usbipd-win](https://github.com/dorssel/usbipd-win)
- Client: [usbip-win2](https://github.com/vadimgrn/usbip-win2)

> The interface is available in **English** and **Traditional Chinese**. It follows your Windows display language; switch anytime under ☰ → **語言 / Language**.

## Screenshots

**Share my USB** — on the PC with the USB devices

![Share my USB](docs/images/server-en.png)

**Use remote USB** — on the PC or VM that uses them

![Use remote USB](docs/images/client-en.png)

<sub>Preview rendered with sample data; device icons appear on Windows.</sub>

## Features

- One app, two tabs: **Share my USB** and **Use remote USB**
- One-click setup for each side: service and firewall configured for you
- Clear device status: not shared, shared, or in use (and by which PC)
- Hyper-V VM support (Default Switch / internal switches)
- Client remembers devices, re-attaches them in one click, and can auto-connect at Windows sign-in
- Built-in online update from GitHub Releases, with SHA256 verification
- A single small `.exe` written in Rust — no installer, no runtime to install
- English and Traditional Chinese UI, following the system language or your choice

## Requirements

- Windows 10 version 1903 or later (64-bit), or Windows 11
- Administrator rights
- Internet access during setup

## Getting started

1. Download `Easy2USB.exe` from [Releases](../../releases/latest) (or the `.zip` with the docs) and put it in a folder of your own, e.g. `Documents\Easy2USB`
2. Run it (it asks for administrator rights)
3. **On the PC with the USB devices:** open **Share my USB** → **Install** → click **Share** next to a device
4. **On the PC or VM that will use them:** open **Use remote USB** → **Install** → enter the server's PC name or IP → **Connect** → **Attach**

The same exe works on both PCs; it remembers which tab you used last.

### Hyper-V: give each VM its own USB device

1. On the host, use **Share my USB**: share every device you need and tick **Who can connect → Hyper-V VMs**
2. In each VM, use **Use remote USB** and attach the device that VM should use
3. Tick **Auto-connect at Windows sign-in** so each VM re-attaches its device after a reboot

With the Default Switch, enter the host's **PC name** rather than its IP: the host's address on that switch can change after every reboot.

## Network and security

**Designed for your home network.** Remote connections are blocked by two layers:

1. **Your router.** Home routers block unsolicited connections from the internet. Unless you forward TCP port 3240 (or put the PC in a DMZ), nobody outside can reach it.
2. **Windows Firewall.** Easy2USB only opens TCP 3240 to the same local subnet and to Hyper-V internal networks. Everything else is still blocked.

Things to keep in mind:

- **USB/IP has no password and no encryption.** Anyone on the *same* local network can see and attach the devices you share. That's fine at home; avoid sharing on dorm, office or café networks.
- **Don't port-forward 3240** to the internet. For remote use, connect through a VPN first.
- Switching a network to **Private** (offered during setup) also enables Windows file sharing discovery on that network — only do it on your own network.
- Clients should only connect to servers you trust: the client installs a kernel-mode virtual USB driver.
- Updates run with administrator rights. Maintainers: protect the GitHub account with 2FA.
- Keep `Easy2USB.exe` somewhere only you can write to (e.g. inside your user folder), because auto-connect runs it with elevated rights.

## Troubleshooting

| Problem | What to do |
| --- | --- |
| Client shows "can't connect" | The server's service must be running; the network must be Private; for VMs, tick Hyper-V on the server; allow TCP 3240 in any third-party firewall |
| Share fails | The device is busy on the server — close that program, or use **⋯ → Force share** |
| Attach fails | Restart the client PC once after installing the client |
| BUSID changed | The device was moved to another USB port — keep it in the same port |
| Audio or webcam stutters | Real-time streaming devices are latency-sensitive; prefer wired Ethernet |

## Project layout

```
src/main.rs          Entry point (also `--autoconnect` mode for the sign-in task)
src/app.rs           Window and UI (egui)
src/server.rs        Sharing: usbipd-win, firewall, Hyper-V
src/client.rs        Attaching: usbip-win2, saved devices, auto-connect task
src/update.rs        Online update from GitHub Releases
src/i18n.rs          English / Traditional Chinese text and language setting
src/sys.rs           Running programs with timeouts and text decoding
src/setup.rs         Runs the embedded setup script
installer/setup.ps1  Installs / uninstalls usbipd-win or usbip-win2 (shown in a console)
assets/              Icon and Windows manifest (requests administrator rights)
```

Build: `cargo build --release` on Windows (Rust stable). Output: `target/release/Easy2USB.exe`.

## Releasing (maintainers)

1. Bump `version` in `Cargo.toml` (e.g. `2.1.0`), run `cargo build` to update `Cargo.lock`, add notes to `CHANGELOG.md`, push to `main`
2. On GitHub, **Draft a new release** with a new tag matching the version (e.g. `v2.1.0`) and publish it
3. GitHub Actions builds `Easy2USB.exe`, `SHA256SUMS.txt` and a `.zip`, and attaches them to the release
4. Existing users see an **update available** button the next time they open the app

The tag must match the version in `Cargo.toml`, or the build fails.

## License

Easy2USB is released under the [MIT License](LICENSE).
usbipd-win and usbip-win2 are not bundled; they are downloaded from their official sources during setup and are used under their own licenses.
