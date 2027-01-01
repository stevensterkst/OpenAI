# SCRCPY Wireless Phones Launcher

A small Windows launcher for **scrcpy + Android Wireless Debugging**.

It is designed to replace fixed-IP/fixed-port launch scripts and vendor-specific phone connection utilities.

## Quick workflow — the only things you normally need

**FIRST TIME**
1. Run `install-taskbar-shortcut.bat`.
2. The installer creates and verifies **SS Mobile View** shortcuts on the Desktop and Start Menu.
3. Pin **SS Mobile View** from Start Menu to the taskbar (Windows may require this step interactively).
4. Use the Desktop or taskbar shortcut to launch the phones.

**EVERYDAY USE**
- **Launch phones:** double-click the taskbar icon, or run `scrcpy-phones.bat`.
- **Update the launcher:** double-click `update-launcher.bat`.
- **Show this workflow in a terminal:** run `show-workflow.bat`.

**Do not use the old launcher** if you still have one named **SCRCPY phones**. Unpin/remove that old shortcut so there is only one launcher.

## What it does

- Uses ADB Wireless Debugging.
- Discovers phones by their reported Android model.
- Prefers ADB's `_adb-tls-connect._tcp` mDNS transport when available.
- Does **not** store or scan changing wireless-debugging connection ports.
- Does not require USB debugging to be enabled when Android Wireless Debugging is being used.
- Launches each phone in its own scrcpy window.
- Uses the real device serial returned by ADB, so the G85/G54 names cannot be swapped merely because the connection port changed.
- Does not change Windows sleep settings or keep the phone awake.

## Current supported models

The included launcher currently looks for:

- `moto g85 5G`
- `moto g54 5G`

The detection logic is deliberately model-based so the changing IP/connection port and mDNS GUID do not have to be edited.

## Requirements

- Windows 10/11
- Android phone with Android Wireless Debugging
- scrcpy 3.x or compatible recent scrcpy
- Android Platform-Tools (`adb.exe`), or adb available through PATH

The launcher searches common Windows installation locations and PATH. It does **not** require the user's exact `C:\Program Files\...` layout.

## Installation

1. Install scrcpy and Android Platform-Tools.
2. Put `scrcpy-phones.bat` somewhere permanent.
3. Double-click it to launch the phones that are currently visible to ADB.
4. To repair/create the Start Menu and Desktop shortcuts with the scrcpy icon, run PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File .\install-taskbar-shortcut.ps1
```

Windows controls whether a Start-menu shortcut can be pinned to the taskbar. The script creates the proper shortcut; it does not use an unsupported registry hack to force taskbar pinning.

## For another computer / user

The launcher does not contain the user's IP addresses, pairing ports or mDNS GUIDs.

The only device-specific values in the current two-phone example are the Android model strings. A future configuration file can make those model names user-editable without modifying the launcher itself.

## Troubleshooting wireless connections

The launcher discovers current `_adb-tls-connect._tcp` endpoints from `adb mdns services` on each run. It does not hard-code phone IP addresses, connection ports, pairing ports, or mDNS GUIDs. These values can change and must not be saved as permanent configuration.

If discovery lists a phone but `adb connect` fails, discovery alone does not prove that the TLS ADB connection is authorized. The launcher now:

1. Discovers **all** current `_adb-tls-connect._tcp` endpoints; it does not stop after finding the first phone.
2. Retries current endpoints and checks both expected models independently (Moto G85 and Moto G54).
3. If a model is still missing, asks whether this PC is already listed under that phone's **Paired devices**. If it is already paired, it does not needlessly pair again; it rediscovers the current endpoint. If it is not paired, it prompts for the phone's current pairing address and six-digit code.
4. Never stores pairing codes, pairing ports, or changing ADB connection ports.
5. Launches each phone only after ADB reports it as `device` and the model matches.

**Android limitation:** Wireless debugging must be ON on the phone for its wireless ADB service to be available. Pairing is persistent authorization and normally does not need repeating, but Windows cannot remotely switch Android Wireless debugging ON after the phone has turned it off. Keep both phones on the same Wi-Fi network as the PC. The pairing port/code shown by **Pair device with pairing code** is separate from the current IP address/connection port shown on the main Wireless debugging screen.

## License

MIT. See LICENSE.
