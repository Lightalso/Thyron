# =============================================================================
# Script: build.ps1
# Purpose: Builds Thyron Windows binaries and packages them as an MSI
#          installer and a portable ZIP archive
# 用途: 构建 Thyron Windows 二进制文件，并打包为 MSI 安装程序和便携 ZIP 压缩包
#
# Prerequisites / 前置要求:
#   - Rust 1.85+ (https://rustup.rs)
#   - WiX Toolset v4 (https://wixtoolset.org)
#   - Windows SDK (signtool.exe)
#   - Wintun DLL (https://wintun.net)
#   - Flutter 3.24+ with Windows desktop support
#
# Usage / 用法: powershell -File deploy\packaging\windows\build.ps1 -Version "0.1.0"
# =============================================================================

param(
    [string]$Version = "0.1.0",
    [string]$SignCert = "",
    [string]$SignPassword = ""
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
$OutputDir = "$Root\target\release"

Write-Host "Thyron Windows Build v$Version" -ForegroundColor Cyan

# 1. Build Rust binaries / 构建 Rust 二进制文件
Write-Host "[1/5] Building Rust binaries..." -ForegroundColor Yellow
Push-Location $Root
cargo build --release -p thyron-control -p thyron-relay -p thyron-stun -p thyron-daemon -p thyron-cli
if ($LASTEXITCODE -ne 0) { throw "Build failed" }
Pop-Location
Push-Location "$Root\apps\flutter"
flutter pub get
if ($LASTEXITCODE -ne 0) { throw "Flutter dependency resolution failed" }
flutter build windows --release
if ($LASTEXITCODE -ne 0) { throw "Flutter build failed" }
Pop-Location

# 2. Gather artifacts / 收集构建产物
Write-Host "[2/5] Gathering artifacts..." -ForegroundColor Yellow
$StageDir = "$OutputDir\thyron-$Version"
Remove-Item -Recurse -Force $StageDir -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Path $StageDir\bin -Force | Out-Null
New-Item -ItemType Directory -Path $StageDir\driver -Force | Out-Null
New-Item -ItemType Directory -Path $StageDir\config -Force | Out-Null
New-Item -ItemType Directory -Path $StageDir\app -Force | Out-Null

Copy-Item "$OutputDir\thyron-control.exe"  "$StageDir\bin\"
Copy-Item "$OutputDir\thyron-relay.exe"    "$StageDir\bin\"
Copy-Item "$OutputDir\thyron-stun.exe"     "$StageDir\bin\"
Copy-Item "$OutputDir\thyron-daemon.exe"   "$StageDir\bin\"
Copy-Item "$OutputDir\thyron.exe"          "$StageDir\bin\"
Copy-Item "$Root\apps\flutter\build\windows\x64\runner\Release\*" "$StageDir\app\" -Recurse

# Copy README and LICENSE
Copy-Item "$Root\README.md" $StageDir\
Copy-Item "$Root\LICENSE"   $StageDir\

# Wintun driver note / Wintun 驱动说明
@"
Wintun Driver
=============
Download wintun.dll from https://www.wintun.net/
Place in C:\Windows\System32\ or next to thyron-daemon.exe
"@ | Out-File -FilePath "$StageDir\driver\README.txt" -Encoding UTF8

# 3. Sign binaries (if certificate provided) / 签名二进制文件（如提供证书）
if ($SignCert -and $SignPassword) {
    Write-Host "[3/5] Signing binaries..." -ForegroundColor Yellow
    Get-ChildItem "$StageDir\bin\*.exe" | ForEach-Object {
        & signtool sign /f $SignCert /p $SignPassword /fd SHA256 /tr http://timestamp.digicert.com /td SHA256 $_.FullName
    }
    Get-ChildItem "$StageDir\app\*.exe", "$StageDir\app\*.dll" | ForEach-Object {
        & signtool sign /f $SignCert /p $SignPassword /fd SHA256 /tr http://timestamp.digicert.com /td SHA256 $_.FullName
    }
} else {
    Write-Host "[3/5] Skipping code signing (no certificate)" -ForegroundColor DarkYellow
}

# 4. Create MSI installer with WiX / 使用 WiX 创建 MSI 安装程序
Write-Host "[4/5] Creating MSI installer..." -ForegroundColor Yellow
if (Get-Command wix -ErrorAction SilentlyContinue) {
    # Generate <Component> elements for each exe
    $components = ""
    $compRefs = ""
    Get-ChildItem "$StageDir\bin\*.exe" | ForEach-Object {
        $name = [System.IO.Path]::GetFileNameWithoutExtension($_.Name)
        $safeName = $name -replace '-', '_'
        $components += @"

            <Component Id="comp_$safeName" Guid="*">
              <File Id="file_$safeName" Source="$($_.FullName)" />
            </Component>
"@
        $compRefs += @"

        <ComponentRef Id="comp_$safeName" />
"@
    }

    $WixSource = @"
<Wix xmlns="http://wixtoolset.org/schemas/v4/wxs">
  <Package Name="Thyron" Manufacturer="Thyron Contributors"
           Version="$Version" UpgradeCode="A1B2C3D4-E5F6-7890-ABCD-EF1234567890"
           Scope="perMachine">
    <MajorUpgrade DowngradeErrorMessage="A newer version is already installed." />
    <MediaTemplate EmbedCab="yes" />

    <Feature Id="Main" Title="Thyron" Level="1">$compRefs
        <ComponentRef Id="comp_flutter" />
    </Feature>

    <StandardDirectory Id="ProgramFiles64Folder">
      <Directory Id="INSTALLDIR" Name="Thyron">$components
        <Directory Id="FLUTTERDIR" Name="app">
          <Component Id="comp_flutter" Guid="*">
            <Files Include="$StageDir\app\**" />
          </Component>
        </Directory>
      </Directory>
    </StandardDirectory>
  </Package>
</Wix>
"@

    $WixSource | Out-File -FilePath "$StageDir\thyron.wxs" -Encoding UTF8
    Push-Location $StageDir
    $env:WIX_EULA_ACCEPTED = "true"
    wix build thyron.wxs -o "thyron-$Version-x64.msi"
    $wixOk = ($LASTEXITCODE -eq 0)
    if ($wixOk) {
        Move-Item -Force "thyron-$Version-x64.msi" "$OutputDir\" -ErrorAction SilentlyContinue
    }
    Pop-Location
    if ($wixOk) {
        Write-Host "  MSI     : $OutputDir\thyron-$Version-x64.msi"
    } else {
        Write-Host "  WiX build failed" -ForegroundColor DarkYellow
    }
} else {
    Write-Host "  WiX Toolset not found — skipping MSI (install: winget install WiXToolset.WiXToolset)" -ForegroundColor DarkYellow
}

# 5. Create portable ZIP / 创建便携 ZIP 压缩包
Write-Host "[5/5] Creating portable ZIP..." -ForegroundColor Yellow
Compress-Archive -Path "$StageDir\*" -DestinationPath "$OutputDir\thyron-$Version-portable.zip" -Force

Write-Host ""
Write-Host "Build complete!" -ForegroundColor Green
Write-Host "  ZIP     : $OutputDir\thyron-$Version-portable.zip"
