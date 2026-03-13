# ┌─────────────────────────────────────────────────────────────┐
# │  Super Marioden — MSIX Package Builder                     │
# │                                                            │
# │  Takes the Godot .exe export and wraps it into a signed    │
# │  .msix package ready for Microsoft Store submission.       │
# │                                                            │
# │  Usage:                                                    │
# │    pwsh msix/build-msix.ps1 -Version "0.1.0.0"            │
# │    pwsh msix/build-msix.ps1 -Version "0.1.0.0" `          │
# │         -PfxPath "cert.pfx" -PfxPassword "pass"           │
# └─────────────────────────────────────────────────────────────┘

param(
    [Parameter(Mandatory=$true)]
    [string]$Version,

    [string]$ExeDir = "exports/windows",
    [string]$OutputDir = "exports/msix",
    [string]$PfxPath = "",
    [string]$PfxPassword = ""
)

$ErrorActionPreference = "Stop"
$PackageName = "SuperMarioden"

Write-Host "── Building MSIX for $PackageName v$Version ──" -ForegroundColor Cyan

# 0. Resolve MakeAppx and SignTool from Windows SDK
$sdkBinRoot = "C:\Program Files (x86)\Windows Kits\10\bin"
if (Test-Path $sdkBinRoot) {
    $sdkVer = Get-ChildItem $sdkBinRoot -Directory | Where-Object { $_.Name -match '^\d+' } |
              Sort-Object Name -Descending | Select-Object -First 1
    $sdkBin = Join-Path $sdkVer.FullName "x64"
    if (Test-Path "$sdkBin\makeappx.exe") {
        $env:PATH = "$sdkBin;$env:PATH"
        Write-Host "  Using SDK: $($sdkVer.Name)" -ForegroundColor DarkGray
    }
}

# Verify tools exist
$makeappx = Get-Command MakeAppx -ErrorAction SilentlyContinue
if (-not $makeappx) {
    throw @"
MakeAppx.exe not found. Install the Windows 10/11 SDK:
  winget install Microsoft.WindowsSDK.10.0.22621
Then restart your terminal.
"@
}

# 1. Create staging directory with required MSIX layout
$stagingDir = "$OutputDir/staging"
if (Test-Path $stagingDir) { Remove-Item -Recurse -Force $stagingDir }
New-Item -ItemType Directory -Force -Path $stagingDir | Out-Null

# 2. Copy game files
Write-Host "  Copying game files from $ExeDir..."
Copy-Item -Recurse -Path "$ExeDir/*" -Destination $stagingDir

# 3. Copy and patch AppxManifest with correct version
Write-Host "  Patching AppxManifest.xml with version $Version..."
$manifest = Get-Content "msix/AppxManifest.xml" -Raw
$manifest = $manifest -replace 'Version="[\d\.]+"', "Version=`"$Version`""
Set-Content -Path "$stagingDir/AppxManifest.xml" -Value $manifest

# 4. Copy store assets (logos, splash screens)
$assetsDir = "$stagingDir/Assets"
New-Item -ItemType Directory -Force -Path $assetsDir | Out-Null
if (Test-Path "msix/Assets") {
    Copy-Item -Recurse -Path "msix/Assets/*" -Destination $assetsDir
    Write-Host "  Copied Store assets."
} else {
    Write-Host "  WARNING: msix/Assets/ not found — create placeholder logos" -ForegroundColor Yellow
    Write-Host "  Required: StoreLogo.png (50x50), Square44x44Logo.png, Square150x150Logo.png,"
    Write-Host "            Wide310x150Logo.png, Square310x310Logo.png, SplashScreen.png (620x300)"
}

# 5. Generate .msix with MakeAppx
$msixPath = "$OutputDir/$PackageName-$Version.msix"
New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null

Write-Host "  Packing with MakeAppx..."
& MakeAppx pack /d $stagingDir /p $msixPath /o
if ($LASTEXITCODE -ne 0) { throw "MakeAppx failed with exit code $LASTEXITCODE" }

# 6. Sign if certificate provided
if ($PfxPath -and (Test-Path $PfxPath)) {
    Write-Host "  Signing with $PfxPath..."
    if ($PfxPassword) {
        & SignTool sign /fd SHA256 /a /f $PfxPath /p $PfxPassword $msixPath
    } else {
        & SignTool sign /fd SHA256 /a /f $PfxPath $msixPath
    }
    if ($LASTEXITCODE -ne 0) { throw "SignTool failed with exit code $LASTEXITCODE" }
    Write-Host "  Signed successfully." -ForegroundColor Green
} else {
    Write-Host "  Skipping signing (no PFX provided — CI will sign, or use msstore-cli)" -ForegroundColor Yellow
}

# 7. Cleanup staging
Remove-Item -Recurse -Force $stagingDir

Write-Host "── Done: $msixPath ──" -ForegroundColor Green
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Cyan
Write-Host "  Local test:     Add-AppPackage -Path $msixPath"
Write-Host "  Store submit:   msstore publish -i $msixPath"
