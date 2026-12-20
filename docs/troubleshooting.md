# Troubleshooting

## Bridge reports `LS Conn : not detected (demo fallback)`

The bridge reads `ANTIGRAVITY_LS_ADDRESS` and `ANTIGRAVITY_CSRF_TOKEN` from its
environment. Start `bridge/antigravity_bridge.py` from inside an active
Antigravity terminal session, or pass `--demo` to test the UI without a live
instance.

## Android / Phone cannot reach the laptop bridge

1. Ensure both devices are on the same Wi-Fi LAN or connected via **Tailscale**.
2. Confirm the bridge is bound to `0.0.0.0` (the default), not `127.0.0.1`.
3. Allow TCP port `8787` (and optional UDP `8788`) in your OS firewall:
   - **Linux (`ufw`)**: `sudo ufw allow 8787/tcp`
   - **Windows**: allow `python.exe` on Private networks in Windows Defender Firewall.
4. For the **Android Emulator**, use host `http://10.0.2.2:8787`.

## Flutter Linux build errors

Ensure the standard desktop toolchain is installed:

```bash
sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev
```

## Pairing token rejected (`401 Unauthorized`)

Copy the exact `Token` printed in the bridge startup banner and paste it into
the **Devices & Pairing** tab inside the app.

