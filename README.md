<h1 align="center">Windows 11 <span>Gaming</span> Debloat</h1>

<p align="center">
  Safe, reversible tweaks for a faster, quieter Windows 11 — made for gamers.<br>
  <b>Every change is backed up and can be undone with one click.</b>
</p>

<p align="center">
  <img src="docs/screenshot.png" alt="Windows 11 Gaming Debloat window" width="760">
</p>

## ✨ Features

- **Simple window with checkboxes** — every option has a plain-language explanation.
- **6 languages** — English, Español, Deutsch, Français, Italiano and Srpski. The app picks your Windows language automatically, and you can switch from the menu in the top-right corner.
- **Two presets** — *Safe* (privacy + ads + AI off) and *Gaming* (Safe + performance tweaks).
- **Preview mode** — see exactly what would change before anything is touched.
- **Full undo** — the original value of every registry setting and service is saved before it is changed. *Undo last run* puts everything back exactly as it was.
- **Restore point** — a System Restore point is created before every run.
- **Shows what is already applied** — options that are already set on your PC are marked ✓.
- **Never touches** Windows Defender, Windows Update, Microsoft Store, Xbox sign-in or Game Pass services.
- **No “magic FPS” registry hacks** — only changes with a known, measurable effect.

### What it can change

| Category | Options |
|---|---|
| **Privacy** | Reduce telemetry · Advertising ID · Activity history · Tailored experiences · Ads, tips & suggestions · Automatic promo app installs · Bing in Start search · Location (optional) |
| **AI** | Copilot · Recall · Click to Do · AI in Notepad and Paint (optional) |
| **Gaming** | Game Mode · Background game recording (Game DVR) · Mouse acceleration · Ultimate Performance power plan · Delivery Optimization upload · Sticky Keys popup · Startup app delay · Unneeded services to manual · GPU scheduling (optional) · Background apps (optional) · Hibernation (optional) |
| **Interface** | Widgets · “End task” on taskbar · File extensions · Classic right-click menu · Taskbar left · Task View button · Search icon · Transparency · Animations · Dark mode |
| **Apps** | Removes preinstalled apps you pick (News, Weather, Solitaire, Clipchamp, Teams, Candy Crush, TikTok…). Only installed apps are listed. OneDrive uninstall (optional). |

Options marked *optional* are not selected by any preset and show a “read the note” label.

## 🚀 How to use

1. Download **[Win11GamingDebloat.zip](https://github.com/dragancacija-code/windows11-gaming-debloat/releases/latest/download/Win11GamingDebloat.zip)** from the [latest release](https://github.com/dragancacija-code/windows11-gaming-debloat/releases/latest) and unzip it.
2. Double-click **`Run.bat`** and allow administrator access.
3. Pick a preset (or tick what you want), press **Apply**.
4. Restart the PC when you are done.

Tip: tick **Preview only** first to see what would change.

### Good to know before the first run

- **“Unblock” the ZIP (optional).** Windows marks files downloaded from the internet. To avoid extra warnings, right-click the ZIP **before** unzipping → **Properties** → tick **Unblock** → **OK**.
- **“Windows protected your PC” / “Do you want to run this file?”** The tool is free and not code-signed, so Windows SmartScreen shows this for any unsigned download. Click **More info → Run anyway**. The full source code is here on GitHub if you want to read it first.
- **Administrator prompt (UAC).** Click **Yes**. The tool needs admin rights to change system settings.
- **Run it from your own Windows account.** If your account is not an administrator and you type the password of a *different* admin account, personal settings (taskbar, mouse, ads, theme) are changed on *that* account, not yours. Sign in as an administrator and run it there.
- **No need to change PowerShell's execution policy.** `Run.bat` starts the script with `-ExecutionPolicy Bypass`, which applies only to that one run and changes nothing permanently. Never use `Set-ExecutionPolicy Unrestricted`.
- **Running the `.ps1` directly** (advanced): open PowerShell **as administrator** and first run
  `Set-ExecutionPolicy Bypass -Scope Process -Force` — it only affects that window.
- **The taskbar blinks after Apply.** When asked, the tool restarts Windows Explorer so changes show up right away. Open windows of File Explorer will close; your apps and games are not affected.
- **Antivirus warning.** Some antivirus programs flag every debloat tool because it changes system settings. This is a false positive. The code is open, and the release page lists the SHA-256 checksum of the ZIP so you can verify the file was not modified.

### Command line

```powershell
# Preview the Gaming preset (no changes)
.\Win11GamingDebloat.ps1 -Preset Gaming -DryRun -Silent

# Apply the Gaming preset without the window
.\Win11GamingDebloat.ps1 -Preset Gaming -Silent

# Apply specific tweaks / remove specific apps
.\Win11GamingDebloat.ps1 -Tweaks GameDVR,MouseAccel -Apps Clipchamp.Clipchamp -Silent

# Undo the most recent run
.\Win11GamingDebloat.ps1 -Undo -Silent

# List every tweak and app id
.\Win11GamingDebloat.ps1 -ListTweaks
```

Logs and backups are stored in `C:\ProgramData\Win11GamingDebloat`.

## ↩️ Undoing changes

- **Undo last run** restores every registry value and service to its exact previous state, and switches the power plan / hibernation back. Press it again to undo the run before that.
- **Removed apps** are not reinstalled automatically — get them back from the Microsoft Store.
- **Last resort:** *Control Panel → Recovery → Open System Restore* and pick the restore point named *Windows 11 Gaming Debloat*.

## 🧪 Testing

`tests\Invoke-SelfTest.ps1` checks the script without changing your system: it parses the script, runs a full preview, then applies **every** tweak into a throw-away registry key, verifies the values, runs Undo and checks that everything is gone.

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\Invoke-SelfTest.ps1
```

For a real end-to-end test, run it inside **Windows Sandbox** (Windows 11 Pro): `tests\Start-Sandbox.ps1`.

## ⚠️ Disclaimer

Use at your own risk. The tool is designed to be safe and reversible, but every PC is different. Create a backup of important files before changing system settings.

## 🌍 Translations

The app is available in English, Spanish, German, French, Italian and Serbian. If you are a native speaker and spot a clumsy or wrong translation, please [open an issue](https://github.com/dragancacija-code/windows11-gaming-debloat/issues) or a pull request — all texts are at the top of `Win11GamingDebloat.ps1`. New languages are welcome too.

## ❤️ Support

If this tool helped you, you can support development — donation link coming soon.

## License

[MIT](LICENSE)
