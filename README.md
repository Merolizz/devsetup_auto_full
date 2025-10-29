Merolizz DevSetup — Full Auto Environment Builder
=================================================

Merolizz DevSetup, çoklu platformda (Linux, macOS, Windows) modern geliştirme ortamlarını tek komutla ve tam otomatik olarak kurar.

- Scripts:
  - `devsetup-auto.sh` — Linux / macOS için tam otomatik kurulum
  - `devsetup-auto.ps1` — Windows için tam otomatik kurulum

Badges
- Platform: Linux | macOS | Windows
- Shells: Bash | PowerShell

Türkçe Kurulum
- Linux / macOS
  - Terminali açın.
  - Çalıştırılabilir yapın: `chmod +x devsetup-auto.sh`
  - Otomatik kurulumu başlatın: `./devsetup-auto.sh --verify`
- Windows
  - PowerShell’i Yönetici olarak açın.
  - İzin verin: `Set-ExecutionPolicy RemoteSigned -Scope CurrentUser`
  - Kurulumu başlatın: `./devsetup-auto.ps1 -Verify`

English Setup
- Linux / macOS
  - Open your terminal.
  - Make it executable: `chmod +x devsetup-auto.sh`
  - Start setup: `./devsetup-auto.sh --verify`
- Windows
  - Open PowerShell as Administrator.
  - Allow scripts: `Set-ExecutionPolicy RemoteSigned -Scope CurrentUser`
  - Run setup: `./devsetup-auto.ps1 -Verify`

Notes
- All files are UTF‑8 encoded (full Turkish character support).
- Installs: Java (17 + 21), Gradle, Node.js, Flutter, React Native, Docker, .NET, Kotlin.
- Configures Android SDK automatically (`ANDROID_HOME` + `PATH`).
- Enables Flutter Web and Desktop targets.
- Fully automatic; requires no interactive prompts.
- Verification mode available via `--verify` / `-Verify`.

Contributing
- This project aims to bootstrap open‑source dev environments quickly.
- Repo: https://github.com/Merolizz/devsetup
- Forks and Pull Requests are welcome.

