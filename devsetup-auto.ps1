param(
    [switch]$Verify,
    [switch]$NoAdmin,
    [switch]$WithDocker,
    [switch]$SkipAndroid,
    [switch]$SkipVSBuildTools,
    # Profile/mode options (from multiplatform script)
    [switch]$Full,
    [switch]$Light,
    [switch]$Yes,
    [switch]$DryRun,
    [switch]$HardwareAware,
    # DB compose parameters
    [string]$DbUser = 'devuser',
    [string]$DbPass = 'devpass',
    [string]$DbName = 'devdb',
    [string]$MongoUser = 'devroot',
    [string]$MongoPass = 'devpass',
    [int]$PgPort = 5432,
    [int]$RedisPort = 6379,
    [int]$MongoPort = 27017
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

function Write-Section($msg) { Write-Host "`n=== $msg ===" -ForegroundColor Cyan }
function Write-Info($msg)    { Write-Host "[INFO] $msg" -ForegroundColor Gray }
function Write-Ok($msg)      { Write-Host "[ OK ] $msg" -ForegroundColor Green }
function Write-Warn($msg)    { Write-Host "[WARN] $msg" -ForegroundColor Yellow }
function Write-Err($msg)     { Write-Host "[FAIL] $msg" -ForegroundColor Red }
function Write-Log {
  param([string]$Message,[ValidateSet('INFO','WARN','ERROR','DEBUG')]$Level='INFO')
  $ts = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
  Write-Host "[$ts][$Level] $Message"
}

Write-Host "Merolizz DevSetup full auto installer (Windows)"
Write-Host "Usage: .\devsetup-auto.ps1 [-Verify] [-WithDocker] [-SkipAndroid] [-SkipVSBuildTools] [-Full|-Light|-HardwareAware] [-Yes] [-DryRun]"

function Test-IsAdmin {
    $current = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($current)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Ensure-Admin {
    if (-not (Test-IsAdmin)) {
        if ($NoAdmin) { Write-Warn "Not elevated. Continuing without admin."; return }
        Write-Section "Requesting Administrator"
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = (Get-Process -Id $PID).Path
        $args = @()
        if ($WithDocker) { $args += '-WithDocker' }
        if ($SkipAndroid) { $args += '-SkipAndroid' }
        if ($SkipVSBuildTools) { $args += '-SkipVSBuildTools' }
        if ($Verify) { $args += '-Verify' }
        if ($Full) { $args += '-Full' }
        if ($Light) { $args += '-Light' }
        if ($Yes) { $args += '-Yes' }
        if ($DryRun) { $args += '-DryRun' }
        if ($HardwareAware) { $args += '-HardwareAware' }
        if ($NoAdmin) { $args += '-NoAdmin' }
        $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" " + ($args -join ' ')
        $psi.Verb = 'runas'
        try { [Diagnostics.Process]::Start($psi) | Out-Null } catch { throw "User cancelled elevation." }
        exit 0
    }
}

function Test-Cmd($name) { return $null -ne (Get-Command $name -ErrorAction SilentlyContinue) }

function Run-Cmd {
  param([string]$Cmd)
  if ($DryRun) { Write-Log "[DryRun] $Cmd"; return 0 }
  Write-Log $Cmd -Level DEBUG
  iex $Cmd
  return $LASTEXITCODE
}

function Invoke-Winget($args) {
    & winget @args --accept-package-agreements --accept-source-agreements --silent --force
}

function Install-WithWinget($ids) {
    if (-not (Test-Cmd 'winget')) { return $false }
    foreach ($id in $ids) {
        try {
            Write-Info "winget install $id"
            Invoke-Winget @('install','--id', $id, '-e') | Out-Null
            return $true
        } catch { Write-Warn "winget failed for ${id}: $($_.Exception.Message)" }
    }
    return $false
}

function Install-WithChoco($ids) {
    if (-not (Test-Cmd 'choco')) { return $false }
    foreach ($id in $ids) {
        try {
            Write-Info "choco install $id"
            & choco install $id -y --no-progress | Out-Null
            return $true
        } catch { Write-Warn "choco failed for ${id}: $($_.Exception.Message)" }
    }
    return $false
}

function Install-WithScoop($ids) {
    if (-not (Test-Cmd 'scoop')) { return $false }
    try { & scoop bucket add extras | Out-Null } catch {}
    foreach ($id in $ids) {
        try {
            Write-Info "scoop install $id"
            & scoop install $id | Out-Null
            return $true
        } catch { Write-Warn "scoop failed for ${id}: $($_.Exception.Message)" }
    }
    return $false
}

function Install-Package($pkg) {
    $name = $pkg.Name
    $winget = $pkg.winget
    $choco = $pkg.choco
    $scoop = $pkg.scoop
    Write-Section "Installing $name"
    if (Install-WithWinget $winget) { Write-Ok "$name installed via winget"; return $true }
    if (Install-WithChoco $choco)   { Write-Ok "$name installed via choco"; return $true }
    if (Install-WithScoop $scoop)   { Write-Ok "$name installed via scoop"; return $true }
    Write-Err "Failed to install $name via winget/choco/scoop"
    return $false
}

function Add-PathEntry($entry,[switch]$Machine) {
    $scope = if ($Machine) { 'Machine' } else { 'User' }
    $current = [Environment]::GetEnvironmentVariable('Path',$scope)
    if (-not $current) { $current = '' }
    if ($current.Split(';') -contains $entry) { return }
    $new = ($current.TrimEnd(';') + ';' + $entry).Trim(';')
    [Environment]::SetEnvironmentVariable('Path',$new,$scope)
}

function Add-PathSession($entry) {
    if (-not $env:Path) { $env:Path = '' }
    if ($env:Path.Split(';') -contains $entry) { return }
    $env:Path = ($env:Path.TrimEnd(';') + ';' + $entry).Trim(';')
}

function Set-Env($name,$value,[switch]$Machine) {
    $scope = if ($Machine) { 'Machine' } else { 'User' }
    [Environment]::SetEnvironmentVariable($name,$value,$scope)
}

function Configure-Java {
    Write-Section "Configuring Java"
    $isAdmin = Test-IsAdmin
    $jdk17 = @(
        'C:\\Program Files\\Eclipse Adoptium\\jdk-17',
        'C:\\Program Files\\Eclipse Adoptium\\jdk-17*',
        'C:\\Program Files\\Microsoft\\jdk-17*',
        'C:\\Program Files\\Java\\jdk-17*'
    ) | ForEach-Object { Get-ChildItem $_ -Directory -ErrorAction SilentlyContinue } | Select-Object -First 1
    $jdk21 = @(
        'C:\\Program Files\\Eclipse Adoptium\\jdk-21',
        'C:\\Program Files\\Eclipse Adoptium\\jdk-21*',
        'C:\\Program Files\\Microsoft\\jdk-21*',
        'C:\\Program Files\\Java\\jdk-21*'
    ) | ForEach-Object { Get-ChildItem $_ -Directory -ErrorAction SilentlyContinue } | Select-Object -First 1
    if ($jdk17) {
        if ($isAdmin) { Set-Env 'JAVA_HOME_17' $jdk17.FullName -Machine; Add-PathEntry (Join-Path $jdk17.FullName 'bin') -Machine } else { Set-Env 'JAVA_HOME_17' $jdk17.FullName; Add-PathEntry (Join-Path $jdk17.FullName 'bin') }
        $env:JAVA_HOME_17 = $jdk17.FullName; Add-PathSession (Join-Path $jdk17.FullName 'bin'); Write-Ok "JAVA_HOME_17=$($jdk17.FullName)"
    } else { Write-Warn "JDK 17 not found (will be okay if installing now)" }
    if ($jdk21) {
        if ($isAdmin) { Set-Env 'JAVA_HOME_21' $jdk21.FullName -Machine; Add-PathEntry (Join-Path $jdk21.FullName 'bin') -Machine } else { Set-Env 'JAVA_HOME_21' $jdk21.FullName; Add-PathEntry (Join-Path $jdk21.FullName 'bin') }
        $env:JAVA_HOME_21 = $jdk21.FullName; Add-PathSession (Join-Path $jdk21.FullName 'bin'); Write-Ok "JAVA_HOME_21=$($jdk21.FullName)"
    } else { Write-Warn "JDK 21 not found (will be okay if installing now)" }
}

function Refresh-ToolPaths {
  Write-Section "Refreshing tool PATHs"
  $isAdmin = Test-IsAdmin
  # Java
  $jHomes = @(
    'C:\\Program Files\\Eclipse Adoptium\\jdk-17*',
    'C:\\Program Files\\Eclipse Adoptium\\jdk-21*',
    'C:\\Program Files\\Microsoft\\jdk-17*',
    'C:\\Program Files\\Microsoft\\jdk-21*',
    'C:\\Program Files\\Java\\jdk-17*',
    'C:\\Program Files\\Java\\jdk-21*'
  ) | ForEach-Object { Get-ChildItem $_ -Directory -ErrorAction SilentlyContinue }
  foreach ($j in $jHomes) { $bin = Join-Path $j.FullName 'bin'; if (Test-Path $bin) { if ($isAdmin) { Add-PathEntry $bin -Machine } else { Add-PathEntry $bin }; Add-PathSession $bin } }
  # Gradle
  $gradleBins = @(
    'C:\\Program Files\\Gradle\\*\\bin',
    'C:\\Gradle\\bin',
    "$env:ProgramData\\chocolatey\\lib\\gradle\\tools\\gradle-*\\bin",
    "$env:USERPROFILE\\scoop\\apps\\gradle\\current\\bin"
  ) | ForEach-Object { Get-ChildItem $_ -Directory -ErrorAction SilentlyContinue }
  foreach ($g in $gradleBins) { $p=$g.FullName; if ($isAdmin) { Add-PathEntry $p -Machine } else { Add-PathEntry $p }; Add-PathSession $p }
  # Flutter
  $flutterBins = @(
    'C:\\src\\flutter\\bin',
    'C:\\Program Files\\Flutter\\bin',
    "$env:USERPROFILE\\scoop\\apps\\flutter\\current\\bin"
  ) | Where-Object { Test-Path $_ }
  foreach ($f in $flutterBins) { if ($isAdmin) { Add-PathEntry $f -Machine } else { Add-PathEntry $f }; Add-PathSession $f }
  # Android platform-tools (ensure in session)
  if ($env:ANDROID_HOME) {
    $pt = Join-Path $env:ANDROID_HOME 'platform-tools'
    if (Test-Path $pt) { if ($isAdmin) { Add-PathEntry $pt -Machine } else { Add-PathEntry $pt }; Add-PathSession $pt }
  }
}

function Configure-Android {
    if ($SkipAndroid) { Write-Warn "Android setup skipped"; return }
    Write-Section "Configuring Android SDK"
    $isAdmin = Test-IsAdmin
    $defaultSdk = Join-Path $env:LOCALAPPDATA 'Android\\Sdk'
    $altSdk = 'C:\\Android\\Sdk'
    $sdkPath = if (Test-Path $defaultSdk) { $defaultSdk } else { $altSdk }
    if (-not (Test-Path $sdkPath)) { New-Item -ItemType Directory -Force -Path $sdkPath | Out-Null }
    if ($isAdmin) { Set-Env 'ANDROID_HOME' $sdkPath -Machine; Set-Env 'ANDROID_SDK_ROOT' $sdkPath -Machine } else { Set-Env 'ANDROID_HOME' $sdkPath; Set-Env 'ANDROID_SDK_ROOT' $sdkPath }
    $env:ANDROID_HOME = $sdkPath; $env:ANDROID_SDK_ROOT = $sdkPath
    $paths = @(
        (Join-Path $sdkPath 'platform-tools'),
        (Join-Path $sdkPath 'emulator'),
        (Join-Path $sdkPath 'tools'),
        (Join-Path $sdkPath 'tools\\bin'),
        (Join-Path $sdkPath 'cmdline-tools\\latest\\bin')
    )
    foreach ($p in $paths) { if ($isAdmin) { Add-PathEntry $p -Machine } else { Add-PathEntry $p }; Add-PathSession $p }

    $sdkmgr = @(
        (Join-Path $sdkPath 'cmdline-tools\\latest\\bin\\sdkmanager.bat'),
        (Join-Path $sdkPath 'cmdline-tools\\bin\\sdkmanager.bat')
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $sdkmgr) {
        Write-Warn "sdkmanager not found yet; attempting to install Android SDK Tools"
        $androidPkg = @{ Name='Android SDK'; winget=@('AndroidSDK.AndroidSDK','Google.AndroidSDK'); choco=@('android-sdk'); scoop=@('android-sdk') }
        Install-Package $androidPkg | Out-Null
        $sdkmgr = @(
            (Join-Path $sdkPath 'cmdline-tools\\latest\\bin\\sdkmanager.bat'),
            (Join-Path $sdkPath 'cmdline-tools\\bin\\sdkmanager.bat')
        ) | Where-Object { Test-Path $_ } | Select-Object -First 1
    }
    if ($sdkmgr) {
        Write-Info "Installing Android components via sdkmanager"
        $items = @('cmdline-tools;latest','platform-tools','platforms;android-34','build-tools;34.0.0','emulator')
        try {
            foreach ($i in $items) { & $sdkmgr --install $i --sdk_root=$sdkPath | Out-Null }
            'y','y','y','y','y' | & $sdkmgr --licenses --sdk_root=$sdkPath | Out-Null
            Write-Ok "Android SDK components installed"
        } catch { Write-Warn "sdkmanager install step had issues: $($_.Exception.Message)" }
    } else {
        Write-Warn "Could not find sdkmanager after install attempts"
    }
}

function Configure-Flutter {
    Write-Section "Configuring Flutter targets"
    if (-not (Test-Cmd 'flutter')) { Write-Warn 'Flutter not found in PATH'; return }
    try { & flutter config --enable-web | Out-Null } catch {}
    try { & flutter config --enable-windows-desktop | Out-Null } catch {}
    $as = 'C:\\Program Files\\Android\\Android Studio'
    if (Test-Path $as) { try { & flutter config --android-studio-dir "$as" | Out-Null } catch {} }
    try { & flutter precache --windows --web | Out-Null } catch {}
    try { & flutter doctor -v | Out-Null } catch {}
    Write-Ok "Flutter configured"
}

function Verify-Environment {
    Write-Section "Verification"
    $checks = @(
        @{ Name='Git';            Test={ Test-Cmd 'git' }},
        @{ Name='Node.js';        Test={ Test-Cmd 'node' }},
        @{ Name='npm';            Test={ Test-Cmd 'npm' }},
        @{ Name='pnpm';           Test={ Test-Cmd 'pnpm' }},
        @{ Name='Yarn';           Test={ Test-Cmd 'yarn' }},
        @{ Name='Java';           Test={ try { (& java -version) 2>&1 | Out-Null; $true } catch { $false } }},
        @{ Name='Gradle';         Test={ Test-Cmd 'gradle' }},
        @{ Name='.NET SDK';       Test={ Test-Cmd 'dotnet' }},
        @{ Name='Flutter';        Test={ Test-Cmd 'flutter' }},
        @{ Name='Android SDK';    Test={ $env:ANDROID_HOME -and (Test-Path $env:ANDROID_HOME) }},
        @{ Name='ADB';            Test={ Test-Cmd 'adb' }}
    )
    $fail = 0
    foreach ($c in $checks) {
        $ok = & $c.Test
        if ($ok) { Write-Ok $c.Name } else { $fail++; Write-Err $c.Name }
    }
    if ($fail -eq 0) { Write-Ok 'All checks passed' } else { Write-Warn "$fail checks failed" }
}

function Is-Installed-VersionLine {
  param([string]$Cmd)
  try {
    $out = (& powershell -NoProfile -Command $Cmd) 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $out) { return $null }
    return ($out | Select-Object -First 1).ToString().Trim()
  } catch { return $null }
}

function Ensure-BaseTools {
  Write-Section "Ensuring base tools"
  $v = Is-Installed-VersionLine 'git --version'
  if ($v) { Write-Log ("Installed: Git ({0})" -f $v) } else { Install-Package @{Name='Git'; winget=@('Git.Git'); choco=@('git'); scoop=@('git')} | Out-Null }

  $v = Is-Installed-VersionLine 'py -3 --version'; if (-not $v) { $v = Is-Installed-VersionLine 'python --version'; if (-not $v) { $v = Is-Installed-VersionLine 'python3 --version' } }
  if ($v) { Write-Log ("Installed: Python ({0})" -f $v) } else { Install-Package @{Name='Python 3'; winget=@('Python.Python.3','Python.Python.3.12','Python.Python.3.11'); choco=@('python'); scoop=@('python')} | Out-Null }

  $v = Is-Installed-VersionLine 'code --version'
  if ($v) { Write-Log ("Installed: VS Code") } else { Install-Package @{Name='VS Code'; winget=@('Microsoft.VisualStudioCode'); choco=@('vscode'); scoop=@('vscode')} | Out-Null }

  $v = Is-Installed-VersionLine 'node --version'
  if ($v) { Write-Log ("Installed: Node.js ({0})" -f $v) } else { Install-Package @{Name='Node.js LTS'; winget=@('OpenJS.NodeJS.LTS','OpenJS.NodeJS'); choco=@('nodejs-lts'); scoop=@('nodejs-lts')} | Out-Null }

  $v = Is-Installed-VersionLine 'pnpm --version'
  if ($v) { Write-Log ("Installed: pnpm ({0})" -f $v) } else { Install-Package @{Name='pnpm'; winget=@('pnpm.pnpm'); choco=@('pnpm'); scoop=@('pnpm')} | Out-Null }

  $v = Is-Installed-VersionLine 'yarn --version'
  if ($v) { Write-Log ("Installed: Yarn ({0})" -f $v) } else { Install-Package @{Name='Yarn'; winget=@('Yarn.Yarn'); choco=@('yarn'); scoop=@('yarn')} | Out-Null }
}

function Ensure-DockerStack {
  if (-not $WithDocker) { Write-Warn 'Docker stack skipped (use -WithDocker to include)'; return }
  Write-Section "Ensuring Docker stack"
  $dv = Is-Installed-VersionLine 'docker --version'
  if ($dv) { Write-Log ("Installed: Docker Desktop ({0})" -f $dv) } else { Install-Package @{Name='Docker Desktop'; winget=@('Docker.DockerDesktop'); choco=@('docker-desktop'); scoop=@('docker')} | Out-Null }
  $kv = Is-Installed-VersionLine 'kubectl version --client --output=yaml'
  if ($kv) { Write-Log ("Installed: Kubectl") } else { Install-Package @{Name='kubectl'; winget=@('Kubernetes.kubectl'); choco=@('kubernetes-cli'); scoop=@('kubectl')} | Out-Null }
}

function Ensure-WebTools {
  Write-Section "Ensuring Web tools"
  Install-Package @{ Name='Postman'; winget=@('Postman.Postman'); choco=@('postman'); scoop=@('postman') } | Out-Null
  Install-Package @{ Name='Google Chrome'; winget=@('Google.Chrome'); choco=@('googlechrome'); scoop=@('googlechrome') } | Out-Null
  Install-Package @{ Name='Firefox'; winget=@('Mozilla.Firefox'); choco=@('firefox'); scoop=@('firefox') } | Out-Null
}

function Ensure-DevRuntimes {
  Write-Section "Ensuring developer runtimes"
  Install-Package @{ Name='OpenJDK 17'; winget=@('EclipseAdoptium.Temurin.17.JDK','Microsoft.OpenJDK.17'); choco=@('temurin17','microsoft-openjdk17'); scoop=@('temurin17-jdk') } | Out-Null
  Install-Package @{ Name='OpenJDK 21'; winget=@('EclipseAdoptium.Temurin.21.JDK','Microsoft.OpenJDK.21'); choco=@('temurin21','microsoft-openjdk21'); scoop=@('temurin21-jdk') } | Out-Null
  Install-Package @{ Name='Gradle'; winget=@('Gradle.Gradle'); choco=@('gradle'); scoop=@('gradle') } | Out-Null
  Install-Package @{ Name='Flutter'; winget=@('Flutter.Flutter','Google.Flutter'); choco=@('flutter'); scoop=@('flutter') } | Out-Null
  if (-not $SkipAndroid) { Install-Package @{ Name='Android Studio'; winget=@('Google.AndroidStudio'); choco=@('androidstudio'); scoop=@('android-studio') } | Out-Null }
  if (-not $SkipVSBuildTools) { Install-Package @{ Name='VS Build Tools 2022'; winget=@('Microsoft.VisualStudio.2022.BuildTools'); choco=@('visualstudio2022buildtools'); scoop=@() } | Out-Null }
}

# Project scaffolds
function Scaffold-NextApp {
  try {
    $root = Get-Location
    $pkg = Join-Path $root 'package.json'
    if (-not (Test-Path $pkg)) {
      $json = @'
{
  "name": "next-app",
  "private": true,
  "scripts": {
    "dev": "next dev",
    "build": "next build",
    "start": "next start"
  },
  "dependencies": {
    "next": "^14.2.5",
    "react": "^18.2.0",
    "react-dom": "^18.2.0"
  }
}
'@
      Set-Content -Path $pkg -Value $json -Encoding UTF8
    }
    $pagesDir = Join-Path $root 'pages'
    if (-not (Test-Path $pagesDir)) { New-Item -ItemType Directory -Path $pagesDir | Out-Null }
    $indexJs = Join-Path $pagesDir 'index.js'
    if (-not (Test-Path $indexJs)) {
      $src = 'export default function Home(){ return (<div style="font-family: sans-serif; padding: 20px">Hello Next.js</div>); }'
      Set-Content -Path $indexJs -Value $src -Encoding UTF8
    }
    $nextCfg = Join-Path $root 'next.config.js'
    if (-not (Test-Path $nextCfg)) { Set-Content -Path $nextCfg -Value "const nextConfig = {}; module.exports = nextConfig;" -Encoding UTF8 }
    Write-Log 'Next.js sample files created.'
  } catch { Write-Log "Next.js scaffold error: $($_.Exception.Message)" -Level ERROR }
}

function Scaffold-FastAPI {
  try {
    $root = Get-Location
    $req = Join-Path $root 'requirements.txt'
    if (-not (Test-Path $req)) { Set-Content -Path $req -Value "fastapi`nuvicorn[standard]" -Encoding UTF8 }
    $main = Join-Path $root 'main.py'
    if (-not (Test-Path $main)) {
      $code = @'
from fastapi import FastAPI
app = FastAPI()
@app.get("/")
def read_root():
    return {"hello": "fastapi"}
'@
      Set-Content -Path $main -Value $code -Encoding UTF8
    }
    Write-Log 'FastAPI sample files created.'
  } catch { Write-Log "FastAPI scaffold error: $($_.Exception.Message)" -Level ERROR }
}

function Install-Redis-Native {
  $v = Is-Installed-VersionLine 'redis-server --version'
  if ($v) { Write-Log ("Installed: Redis ({0})" -f $v); return }
  $ok = Install-Package @{Name='Redis'; winget=@('tporadowski.redis'); choco=@('redis-64'); scoop=@('redis') }
  if (-not $ok -and (Test-Cmd choco)) {
    Write-Log 'Redis winget failed; trying Chocolatey' -Level WARN
    $rc = Run-Cmd 'choco install -y redis-64'
    if ($rc -ne 0) { Write-Log ("Redis install failed (choco rc={0})" -f $rc) -Level ERROR } else { Write-Log 'Installed: Redis (Chocolatey)' }
  }
}

function Install-Databases-Native {
  Write-Section "Installing databases (native)"
  Install-Package @{ Name='PostgreSQL 17'; winget=@('PostgreSQL.PostgreSQL.17'); choco=@('postgresql'); scoop=@('postgresql') } | Out-Null
  Install-Redis-Native
  Install-Package @{ Name='MongoDB Server'; winget=@('MongoDB.Server'); choco=@('mongodb'); scoop=@('mongodb') } | Out-Null
}

function Compose-Write-Env {
  param([string]$File = (Join-Path (Get-Location) '.env'))
  $lines = @(
    "POSTGRES_USER=$DbUser",
    "POSTGRES_PASSWORD=$DbPass",
    "POSTGRES_DB=$DbName",
    "PG_PORT=$PgPort",
    "REDIS_PORT=$RedisPort",
    "MONGO_INITDB_ROOT_USERNAME=$MongoUser",
    "MONGO_INITDB_ROOT_PASSWORD=$MongoPass",
    "MONGO_PORT=$MongoPort",
    "TZ=UTC",
    "LANG=C.UTF-8"
  )
  if (-not (Test-Path $File)) { Set-Content -Path $File -Value ($lines -join "`n") -Encoding UTF8; Write-Log (".env written: {0}" -f $File); return }
  $existing = @{}
  Get-Content -Path $File | ForEach-Object { if ($_ -match '^(\w+)=(.*)$') { $existing[$matches[1]] = $matches[2] } }
  foreach ($ln in $lines) { $k,$v = $ln.Split('=',2); if (-not $existing.ContainsKey($k)) { Add-Content -Path $File -Value $ln } }
  Write-Log (".env updated: {0}" -f $File)
}

function Compose-Write-DBs {
  param([string]$File = (Join-Path (Get-Location) 'docker-compose.yml'))
  $yaml = @'
services:
  postgres:
    image: postgres:16-alpine
    container_name: postgres
    environment:
      POSTGRES_USER: ${POSTGRES_USER}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}
      POSTGRES_DB: ${POSTGRES_DB}
    ports:
      - "${PG_PORT}:5432"
    volumes:
      - pgdata:/var/lib/postgresql/data
  redis:
    image: redis:7-alpine
    container_name: redis
    ports:
      - "${REDIS_PORT}:6379"
  mongo:
    image: mongo:7
    container_name: mongo
    environment:
      MONGO_INITDB_ROOT_USERNAME: ${MONGO_INITDB_ROOT_USERNAME}
      MONGO_INITDB_ROOT_PASSWORD: ${MONGO_INITDB_ROOT_PASSWORD}
    ports:
      - "${MONGO_PORT}:27017"
    volumes:
      - mongodata:/data/db
volumes:
  pgdata:
  mongodata:
'@
  Set-Content -Path $File -Value $yaml -Encoding UTF8
  Write-Log ("docker-compose.yml written: {0}" -f $File)
}

function Compose-Up {
  param([string]$File = (Join-Path (Get-Location) 'docker-compose.yml'))
  if ($DryRun) { Write-Log "[DryRun] docker compose up -d"; return }
  if (Test-Cmd docker) {
    try { & docker compose -f $File up -d } catch { try { & docker-compose -f $File up -d } catch { Write-Log "Neither 'docker compose' nor 'docker-compose' available." -Level ERROR } }
  } else {
    Write-Log "Docker CLI not found; skipping compose up." -Level WARN
  }
}

function Open-Docs {
  $candidates = @('README.md')
  foreach ($f in $candidates) { if (Test-Path $f) { try { Start-Process $f | Out-Null } catch {} } }
}

function Show-MainMenu {
  while ($true) {
    Write-Host ""
    Write-Host "== Extra Menu =="
    Write-Host "  1) Base Tools"
    Write-Host "  2) Docker + Kubectl"
    Write-Host "  3) Web Tools (Postman/Chrome/Firefox)"
    Write-Host "  4) Databases (Native)"
    Write-Host "  5) Databases (Docker Compose)"
    Write-Host "  6) Android Setup"
    Write-Host "  7) Open Docs"
    Write-Host "  8) Scaffold Next.js"
    Write-Host "  9) Scaffold FastAPI"
    Write-Host "  0) Exit"
    $ch = Read-Host 'Your choice'
    switch ($ch) {
      '1' { Ensure-BaseTools }
      '2' { Ensure-DockerStack }
      '3' { Ensure-WebTools }
      '4' { Install-Databases-Native }
      '5' { Compose-Write-Env; Compose-Write-DBs; Compose-Up }
      '6' { Configure-Android }
      '7' { Open-Docs }
      '8' { Scaffold-NextApp }
      '9' { Scaffold-FastAPI }
      '0' { return }
      default { Write-Log 'Invalid selection' -Level WARN }
    }
  }
}

function Get-HardwareInfo {
  $ramGB = try { [Math]::Round(((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory/1GB),2) } catch { 0 }
  $freeGB = try { ([Math]::Round(((Get-PSDrive -Name C).Free/1GB),2)) } catch { 0 }
  $cores = try { (Get-CimInstance Win32_Processor | Measure-Object -Property NumberOfLogicalProcessors -Sum).Sum } catch { $env:NUMBER_OF_PROCESSORS }
  $virt = try { (Get-CimInstance -ClassName Win32_ComputerSystem).HypervisorPresent } catch { $false }
  $docker = Test-Cmd docker
  return @{ ramGB=$ramGB; freeGB=$freeGB; cores=$cores; virt=$virt; docker=$docker }
}

function Decide-Profile {
  $h = Get-HardwareInfo
  Write-Log ("HW: RAM={0}GB FreeC={1}GB Cores={2} Virt={3} Docker={4}" -f $h.ramGB,$h.freeGB,$h.cores,$h.virt,$h.docker)
  if (($h.ramGB -ge 16) -and ($h.freeGB -ge 60) -and $h.virt) { return 'Full' }
  return 'Light'
}

function Show-ProfileMenu {
  Write-Host ""
  Write-Host "Profil seçin:"
  Write-Host "  1) Tam (Native)"
  Write-Host "  2) Hafif (Client/Container)"
  $ch = Read-Host 'Seçiminiz (1/2)'
  if ($ch -eq '1') { return 'Full' }
  if ($ch -eq '2') { return 'Light' }
  return $null
}

function Profile-Full {
  Ensure-BaseTools
  Ensure-DockerStack
  Ensure-WebTools
  Install-Databases-Native
  Ensure-DevRuntimes
  if (-not $SkipAndroid) { Configure-Android }
  Configure-Java
  Configure-Flutter
}

function Profile-Light {
  Ensure-BaseTools
  Ensure-DockerStack
  Ensure-WebTools
  Compose-Write-Env
  Compose-Write-DBs
  Compose-Up
}

if ($Verify) {
    Verify-Environment
    return
}

Ensure-Admin

# Decide execution mode: profile flow or default base install
$selectedProfile = $null
if ($Full) { $selectedProfile = 'Full' }
elseif ($Light) { $selectedProfile = 'Light' }
elseif ($HardwareAware) { $selectedProfile = Decide-Profile }
elseif (-not $Yes) { $selectedProfile = Show-ProfileMenu }

if ($selectedProfile) {
    Write-Section ("Profile: {0}" -f $selectedProfile)
    if ($selectedProfile -eq 'Full') { Profile-Full }
    elseif ($selectedProfile -eq 'Light') { Profile-Light }
    if (-not $Yes) {
        $cont = Read-Host 'Open extra menu? [y/N]'
        if ($cont -and $cont.ToLower() -eq 'y') { Show-MainMenu }
    }
} else {
    Write-Section "Installing base tooling"
    $packages = @(
        @{ Name='Git'; winget=@('Git.Git'); choco=@('git'); scoop=@('git') },
        @{ Name='Node.js LTS'; winget=@('OpenJS.NodeJS.LTS','OpenJS.NodeJS'); choco=@('nodejs-lts'); scoop=@('nodejs-lts') },
        @{ Name='Yarn'; winget=@('Yarn.Yarn'); choco=@('yarn'); scoop=@('yarn') },
        @{ Name='pnpm'; winget=@('pnpm.pnpm'); choco=@('pnpm'); scoop=@('pnpm') },
        @{ Name='OpenJDK 17'; winget=@('EclipseAdoptium.Temurin.17.JDK','Microsoft.OpenJDK.17'); choco=@('temurin17','microsoft-openjdk17'); scoop=@('temurin17-jdk') },
        @{ Name='OpenJDK 21'; winget=@('EclipseAdoptium.Temurin.21.JDK','Microsoft.OpenJDK.21'); choco=@('temurin21','microsoft-openjdk21'); scoop=@('temurin21-jdk') },
        @{ Name='Gradle'; winget=@('Gradle.Gradle'); choco=@('gradle'); scoop=@('gradle') },
        @{ Name='.NET SDK 8'; winget=@('Microsoft.DotNet.SDK.8'); choco=@('dotnet-8.0-sdk'); scoop=@('dotnet-sdk') },
        @{ Name='Flutter'; winget=@('Flutter.Flutter','Google.Flutter'); choco=@('flutter'); scoop=@('flutter') }
    )
    if (-not $SkipAndroid) {
        $packages += @{ Name='Android Studio'; winget=@('Google.AndroidStudio'); choco=@('androidstudio'); scoop=@('android-studio') }
    }
    if (-not $SkipVSBuildTools) {
        $packages += @{ Name='VS Build Tools 2022'; winget=@('Microsoft.VisualStudio.2022.BuildTools'); choco=@('visualstudio2022buildtools'); scoop=@() }
    }
    if ($WithDocker) {
        $packages += @{ Name='Docker Desktop'; winget=@('Docker.DockerDesktop'); choco=@('docker-desktop'); scoop=@('docker') }
    }
    foreach ($p in $packages) { Install-Package $p | Out-Null }

    Configure-Java
    Configure-Android
    Configure-Flutter
}

# Ensure tools are available in current session PATH before verifying
try { Refresh-ToolPaths } catch {}

Verify-Environment

Write-Section "Done"
Write-Host "Close and reopen your terminal to load updated PATH."

