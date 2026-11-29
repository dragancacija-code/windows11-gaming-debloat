<h1 align="center">Windows 11 <span>Gaming</span> Debloat</h1>

<p align="center">
  Safe, reversible tweaks for a faster, quieter Windows 11 — made for gamers.<br>
  <b>Every change is backed up and can be undone with one click.</b>
</p>

<p align="center">
  <img src="docs/screenshot.png" alt="Windows 11 Gaming Debloat window" width="760">
</p>

> 🇷🇸 **Srpski:** uputstvo na srpskom je [na dnu stranice](#-srpski).

## ✨ Features

- **Simple window with checkboxes** — every option has a plain-language explanation. English and Serbian.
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

## ❤️ Support

If this tool helped you, you can support development — donation link coming soon.

## License

[MIT](LICENSE)

---

## 🇷🇸 Srpski

**Windows 11 Gaming Debloat** je alat koji čisti i ubrzava Windows 11 za igranje. Sve izmene se mogu vratiti jednim klikom.

**Kako se koristi:**
1. Skini **[Win11GamingDebloat.zip](https://github.com/dragancacija-code/windows11-gaming-debloat/releases/latest/download/Win11GamingDebloat.zip)** iz [poslednjeg izdanja](https://github.com/dragancacija-code/windows11-gaming-debloat/releases/latest) i raspakuj ga.
2. Dupli klik na **`Run.bat`** i dozvoli administratorski pristup.
3. Izaberi profil **Bezbedno** ili **Gaming** (ili sam štikliraj šta želiš) i klikni **Primeni**.
4. Na kraju restartuj računar.

**Saveti:**
- Prvo štikliraj **Samo pregled** da vidiš šta bi se promenilo, bez ikakvih izmena.
- Pre svake primene pravi se **tačka vraćanja sistema**.
- Dugme **Vrati poslednje** vraća sva podešavanja tačno kako su bila. Uklonjene aplikacije vraćaš iz Microsoft Store-a.
- Alat **nikad ne dira** Windows Defender, Windows Update, Microsoft Store ni Xbox/Game Pass servise.
