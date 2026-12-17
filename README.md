**English** | [正體中文](README.zh-TW.md)

# Easy2USB

Share USB devices plugged into one Windows PC with other PCs or Hyper-V virtual machines on your home network.
Install, share and attach with a few clicks — no command line needed.

Easy2USB is a friendly front end for two open-source projects, downloaded automatically during setup:

- Server: [usbipd-win](https://github.com/dorssel/usbipd-win)
- Client: [usbip-win2](https://github.com/vadimgrn/usbip-win2)

> The interface is available in **English** and **Traditional Chinese**. It follows your Windows display language, and you can switch anytime under ⚙ → **語言 / Language**.

## Screenshots

UI preview (mockups of the v1.0 design):

**Server** — the PC with the USB devices

![Server](docs/images/server-en.png)

**Client** — the PC or VM that uses them

![Client](docs/images/client-en.png)

## Features

- One-click setup for server and client: service and firewall configured for you
- Clear device status: not shared, shared, or in use (and by which PC)
- Hyper-V VM support (Default Switch / internal switches)
- Client remembers devices, re-attaches them in one click, and can auto-connect at Windows sign-in
- Built-in online update from GitHub Releases, with SHA256 verification and automatic rollback
- English and Traditional Chinese UI, following the system language or your choice

## Requirements

- Windows 10 version 1903 or later (64-bit), or Windows 11
- Administrator rights
- Internet access during setup

## Getting started

1. Download `Easy2USB-vX.Y.Z.zip` from [Releases](../../releases/latest) and **extract the whole folder**
2. **On the PC with the USB devices:** run `Easy2USB-Server.bat` → Install → click **Share** next to a device
3. **On the PC or VM that will use them:** run `Easy2USB-Client.bat` → Install → enter the server's PC name or IP → **Connect** → **Attach**

### Hyper-V: give each VM its own USB device

1. On the host, share every device you need and tick **Who can connect → Hyper-V VMs**
2. Install the client in each VM and attach the device that VM should use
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
- Keep the Easy2USB folder somewhere only you can write to (e.g. inside your user folder), because auto-connect runs its scripts with elevated rights.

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
Easy2USB-Server.bat       Server launcher (asks for admin rights)
Easy2USB-Client.bat       Client launcher
VERSION                   Current version, compared by the updater
scripts/
  Server-GUI.ps1          Server window
  Client-GUI.ps1          Client window
  Install-Server.ps1      Installs usbipd-win, service, firewall rules
  Install-Client.ps1      Installs usbip-win2
  Client-AutoConnect.ps1  Auto-connect at sign-in (scheduled task)
  Common.ps1              Shared helpers
  GuiCommon.ps1           UI components, colors, update banner
  Updater.ps1             Online update (GitHub repo settings)
  Lang.ps1                UI text in English and Traditional Chinese, language setting
  Apply-Update.ps1        Replaces files after the app closes; rolls back on failure
```

## Releasing (maintainers)

1. Bump `VERSION` (e.g. `1.1.0`) and add notes to `CHANGELOG.md`, then push to `main`
2. On GitHub, **Draft a new release** with a new tag matching the version (e.g. `v1.1.0`) and publish it
3. GitHub Actions builds `Easy2USB-v1.1.0.zip` and its `.sha256` and attaches them to the release
4. Existing users see an **update available** button the next time they open the app

The tag must match `VERSION`, or the build fails.

## License

Easy2USB is released under the [MIT License](LICENSE).
usbipd-win and usbip-win2 are not bundled; they are downloaded from their official sources during setup and are used under their own licenses.
