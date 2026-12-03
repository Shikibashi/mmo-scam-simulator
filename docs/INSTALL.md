# Install MMO Scam Simulator

Use the full-game or demo archive for your operating system. Extract the whole archive to a writable location and keep the executable beside `MMO Scam Simulator.pck`. The included `build.json` identifies the edition and build. Both editions play offline.

## Linux x86-64

Launch `MMO Scam Simulator.x86_64` from the extracted folder. If your extraction tool removed the executable bit, restore it from that folder:

```bash
chmod +x 'MMO Scam Simulator.x86_64'
./'MMO Scam Simulator.x86_64'
```

Use a desktop session with a compatible OpenGL 3.3 driver. Try `--display-driver x11` if your Wayland session cannot start the game. Try windowed mode if you have display scaling issues.

## Windows x86-64

Extract the ZIP locally using Windows Explorer or another archive tool. Open `MMO Scam Simulator.exe` from the extracted folder. An unsigned standalone release may show a Windows reputation prompt. Verify the downloaded archive against the provided `SHA256SUMS.txt` and use your publisher's installation instructions.

## Saves and settings

Each edition has its own `full` or `demo` directory. The base folder is normally `%APPDATA%\MMO Scam Simulator` on Windows or `$XDG_DATA_HOME/MMO Scam Simulator` on Linux (`~/.local/share/MMO Scam Simulator` by default). Preserve both generations for a slot when you back up your data. Upgrading the executable and PCK together preserves campaign data. The demo and full game keep separate campaigns.

The game plays by mouse or keyboard. Use Tab and Shift+Tab to move focus, Enter or Space to activate a focused control, and Escape to dismiss a dialog. The desktop shows its workspace shortcuts. Configure interface scale, reduced motion and mixer levels in Settings.

Engine and asset notices are in `THIRD-PARTY-NOTICES.md` and `licenses/`.
