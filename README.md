Merolizz DevSetup - Full Auto Environment Builder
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

Quick Commands
- Windows (Admin PowerShell)
  - Allow this session: `Set-ExecutionPolicy -Scope Process Bypass`
  - Full (no Docker): `.\u0064evsetup-auto.ps1 -Full -Yes`
  - Full + Docker: `.\u0064evsetup-auto.ps1 -Full -WithDocker -Yes`
  - Light profile: `.\u0064evsetup-auto.ps1 -Light -Yes`
  - Skip Android/VS tools: `.\u0064evsetup-auto.ps1 -Full -Yes -SkipAndroid -SkipVSBuildTools`
  - Verify only: `.\u0064evsetup-auto.ps1 -Verify`
  - Elevate from non-admin: `Start-Process powershell -Verb RunAs -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File "C:\\Users\\watch\\Downloads\\devsetup_auto_full\\devsetup-auto.ps1" -Full -Yes'`

- Linux / macOS
  - Make executable: `chmod +x ./devsetup-auto.sh`
  - Full (no Docker): `./devsetup-auto.sh --full --yes`
  - With Docker: `./devsetup-auto.sh --full --yes --with-docker`
  - Light profile: `./devsetup-auto.sh --light --yes`
  - Skip Android: `./devsetup-auto.sh --full --yes --skip-android`
  - Verify only: `./devsetup-auto.sh --verify`

Notes
- All files are UTF‑8 encoded (full Turkish character support).
- Installs: Java (17 + 21), Gradle, Node.js, Flutter, React Native, Docker, .NET, Kotlin.
- Configures Android SDK automatically (`ANDROID_HOME` + `PATH`).
- Enables Flutter Web and Desktop targets.
- Fully automatic; requires no interactive prompts.
- Verification mode available via `--verify` / `-Verify`.

Contributing
- This project aims to bootstrap open-source dev environments quickly.
- Repo: https://github.com/Merolizz/devsetup
- Forks and Pull Requests are welcome.
