━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
💠  Merolizz DevSetup – Full Auto Environment Builder
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

📦 İçindekiler:
- devsetup-auto.sh   → Linux / macOS için tam otomatik kurulum
- devsetup-auto.ps1  → Windows için tam otomatik kurulum

────────────────────────────
🇹🇷 TÜRKÇE KURULUM REHBERİ
────────────────────────────

🔹 Linux / macOS:
1. Terminal açın.
2. Dosyayı çalıştırılabilir yapın:
   chmod +x devsetup-auto.sh
3. Tam otomatik kurulum başlatmak için:
   ./devsetup-auto.sh --verify

🔹 Windows:
1. PowerShell’i “Yönetici” olarak açın.
2. Komutu çalıştırın:
   Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
3. Script’i başlatın:
   .\devsetup-auto.ps1 -Verify

────────────────────────────
🇬🇧 ENGLISH SETUP GUIDE
────────────────────────────

🔹 Linux / macOS:
1. Open your terminal.
2. Make the file executable:
   chmod +x devsetup-auto.sh
3. Start full automatic setup:
   ./devsetup-auto.sh --verify

🔹 Windows:
1. Open PowerShell as Administrator.
2. Allow script execution:
   Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
3. Run setup:
   .\devsetup-auto.ps1 -Verify

────────────────────────────
💡 Notlar / Notes:
────────────────────────────
• Tüm dosyalar UTF-8 kodludur (Türkçe karakter desteği tamdır).
• Java (17 + 21), Gradle, Node.js, Flutter, React Native, Docker, .NET, Kotlin kurulur.
• Android SDK otomatik ayarlanır (ANDROID_HOME + PATH).
• Flutter Web ve Desktop desteği aktif edilir.
• Scriptler tam otomatik çalışır; kullanıcıdan onay istemez.
• Doğrulama modu: --verify veya -Verify flag’i ile.

────────────────────────────
🌐 Açık kaynak ve katkı:
────────────────────────────
Merolizz DevSetup projesi, açık kaynak geliştirme ortamlarını hızla kurmak için tasarlanmıştır.
Katkı göndermek için: https://github.com/Merolizz/devsetup
Fork + Pull Request kabul edilir.

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
