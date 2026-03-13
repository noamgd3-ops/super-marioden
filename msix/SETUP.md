# Microsoft Store: CLI-Only Publishing Guide

## Overview

```
Godot .exe  →  MakeAppx (.msix)  →  msstore-cli  →  Microsoft Store
                                                      ↓
                                          Users search "Super Marioden"
                                          in the Windows Store app and
                                          click Install
```

---

## Phase 1: Prerequisites (one-time, ~20 min)

### 1A. Install Windows SDK (provides MakeAppx + SignTool)

```powershell
winget install Microsoft.WindowsSDK.10.0.22621
# Restart terminal after install
```

### 1B. Install msstore-cli

```powershell
# Option A — winget (recommended)
winget install "Microsoft Store Developer CLI" --accept-source-agreements

# Option B — .NET global tool
dotnet tool install -g MSStore.CLI

# Verify
msstore --version
```

### 1C. Register as Microsoft Developer

This is the ONE step that requires a browser:

```
1. Go to https://developer.microsoft.com/microsoft-store/register
2. Pay $19 (one-time, individuals) or $99 (company)
3. Complete identity verification
```

### 1D. Reserve the app name "Super Marioden"

```powershell
# msstore-cli can do this from terminal:
msstore init

# When prompted:
#   App name: Super Marioden
#   Category: Games
#
# This reserves the name and creates a draft listing.
# Note the APP ID it returns — you need it for publishing.
```

### 1E. Create Azure AD credentials for CI automation

```powershell
# Install Azure CLI
winget install Microsoft.AzureCLI

# Login
az login

# Create a service principal for CI
az ad app create --display-name "SuperMarioden-CICD"
# Output → note the "appId" (this is CLIENT_ID)

# Get your tenant ID
az account show --query tenantId -o tsv
# Output → note this (this is TENANT_ID)

# Create a client secret
az ad app credential reset --id <appId-from-above> --years 2
# Output → note "password" (this is CLIENT_SECRET)

# Grant the app access to Partner Center
# In Partner Center: Settings → User management → Azure AD applications
# Add the app you just created, grant "Developer" role
```

---

## Phase 2: Build the MSIX Package

### 2A. Export the game from Godot (headless)

```bash
# From project root
make build-windows
# → exports/windows/SuperMarioden.exe + .pck
```

### 2B. Generate Store asset placeholders (first time only)

```powershell
pwsh msix/generate-placeholder-assets.ps1
# → msix/Assets/StoreLogo.png, Square44x44Logo.png, etc.
# Replace with real art before your actual Store submission
```

### 2C. Update AppxManifest.xml identity (first time only)

After `msstore init` gives you your Publisher ID:

```powershell
# Your Publisher CN is on Partner Center → Account Settings → Organization profile
# It looks like: CN=XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX

# Replace the placeholder in AppxManifest.xml:
(Get-Content msix/AppxManifest.xml -Raw) `
  -replace 'CN=YOUR_PUBLISHER_ID', 'CN=your-actual-publisher-cn' |
  Set-Content msix/AppxManifest.xml

# Also update the Identity Name if Partner Center gave you a different one:
(Get-Content msix/AppxManifest.xml -Raw) `
  -replace 'MariodenTeam.SuperMarioden', 'YourActual.PackageIdentityName' |
  Set-Content msix/AppxManifest.xml
```

### 2D. Build the .msix

```powershell
pwsh msix/build-msix.ps1 -Version "1.0.0.0"
# → exports/msix/SuperMarioden-1.0.0.0.msix
```

### 2E. Test locally (sideload)

```powershell
# Enable developer mode (one-time)
reg add "HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock" `
  /t REG_DWORD /f /v "AllowDevelopmentWithoutDevLicense" /d "1"

# Install the package
Add-AppPackage -Path exports/msix/SuperMarioden-1.0.0.0.msix

# Launch it
explorer.exe shell:AppsFolder\MariodenTeam.SuperMarioden_<hash>!SuperMarioden

# Uninstall when done testing
Get-AppPackage *SuperMarioden* | Remove-AppPackage
```

---

## Phase 3: Publish to Microsoft Store

### 3A. Authenticate msstore-cli

```powershell
# Interactive (local dev) — opens browser once
msstore reconfigure

# Non-interactive (CI/CD) — uses Azure AD credentials
msstore reconfigure `
  --tenantId "your-tenant-id" `
  --clientId "your-client-id" `
  --clientSecret "your-client-secret"
```

### 3B. Submit the package

```powershell
# Submit .msix to the Store
msstore publish -i exports/msix/SuperMarioden-1.0.0.0.msix

# That's it. This:
#   1. Uploads the .msix to Partner Center
#   2. Creates a new submission
#   3. Submits for certification
#
# Microsoft reviews it (typically 1-3 business days).
# Once approved, "Super Marioden" appears in the Windows Store.
```

### 3C. Check submission status

```powershell
msstore status
# Shows: In Progress / Certification / Published / Failed
```

---

## Phase 4: Automate Everything with CI/CD

### 4A. Store secrets in GitHub

```bash
# Secrets (encrypted)
gh secret set MSSTORE_TENANT_ID   --body "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
gh secret set MSSTORE_CLIENT_ID   --body "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
gh secret set MSSTORE_CLIENT_SECRET --body "your-client-secret-value"

# Variables (visible, non-sensitive)
gh variable set MSSTORE_APP_ID --body "your-app-id-from-partner-center"
```

### 4B. Release

```bash
# This single command triggers the entire pipeline:
#   build .exe → package .msix → submit to Store
make release V=1.0.0
```

The CI pipeline (already configured in `.github/workflows/build-and-deploy.yml`)
automatically runs the `package-msix` and `deploy-msstore` jobs on every tagged push.

---

## Quick Reference

```
COMMAND                                    WHAT IT DOES
─────────────────────────────────────────  ─────────────────────────────
msstore init                               Reserve app name, create listing
msstore reconfigure                        Set up authentication
msstore publish -i <file.msix>             Upload and submit to Store
msstore status                             Check certification status
make build-msix V=1.0.0                    Build .msix from Godot export
make deploy-msstore V=1.0.0               Build + submit in one step
make release V=1.0.0                       Tag + push → full CI/CD pipeline
```
