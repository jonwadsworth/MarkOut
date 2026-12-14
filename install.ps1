# MarkOut installer
# Source: https://github.com/jonwadsworth/MarkOut
#
# What it does:
#   1. Downloads markout.ps1 for one fixed release from GitHub Releases.
#   2. Checks its SHA-256 hash against the value below, and its digital signature when one is
#      configured. If either check fails, the file is deleted and nothing is installed.
#   3. Saves it to Documents\MarkOut and creates a Desktop shortcut bound to Ctrl+Shift+M.
# No admin rights, no PATH changes, no registry edits, no services, no startup entries.
# To remove MarkOut: delete the MarkOut shortcut from your Desktop and the Documents\MarkOut folder.
#
# Works in Windows PowerShell 5.1 and PowerShell 7. MarkOut itself needs PowerShell 7 (pwsh).

$ErrorActionPreference = 'Stop'

# Release pins. tools/check-pins.sh fails the build if these do not match markout.ps1.
$Version      = '1.0.0'
$ScriptSha256 = '11c1c4951492f6ca23f5e75e11eb1a5a52b62178a669b7ce65ba56d53acacd6c'
# Authenticode signer to require: the exact common name on the signing certificate
# (for example 'Jonathan Wadsworth'). Empty means the release is not code-signed yet,
# and the SHA-256 check above is the only check.
$ExpectedSigner = ''

$scriptUrl = "https://github.com/jonwadsworth/MarkOut/releases/download/v$Version/markout.ps1"

$pwsh = Get-Command pwsh -ErrorAction SilentlyContinue
if (-not $pwsh) {
    throw 'MarkOut needs PowerShell 7 (pwsh). Install it from https://aka.ms/powershell and run this again.'
}

$dir = Join-Path $HOME 'Documents\MarkOut'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$scriptPath = Join-Path $dir 'markout.ps1'
$tempPath = Join-Path ([System.IO.Path]::GetTempPath()) ("markout-" + [guid]::NewGuid().ToString('N') + '.ps1')

try {
    Invoke-WebRequest -Uri $scriptUrl -OutFile $tempPath -UseBasicParsing

    $actual = (Get-FileHash -Path $tempPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne $ScriptSha256) {
        throw "Download check failed: markout.ps1 v$Version has SHA-256 $actual, expected $ScriptSha256. Nothing was installed."
    }

    if ($ExpectedSigner) {
        $sig = Get-AuthenticodeSignature -FilePath $tempPath
        if ($sig.Status -ne 'Valid') {
            throw "Signature check failed: status is $($sig.Status). Nothing was installed."
        }
        $signer = $sig.SignerCertificate.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false)
        if ($signer -ne $ExpectedSigner) {
            throw "Signature check failed: signed by '$signer', expected '$ExpectedSigner'. Nothing was installed."
        }
    }

    Move-Item -Path $tempPath -Destination $scriptPath -Force
}
finally {
    if (Test-Path $tempPath) { Remove-Item $tempPath -Force }
}
Write-Host "Downloaded and verified markout.ps1 v$Version to $scriptPath" -ForegroundColor Green

$shell = New-Object -ComObject WScript.Shell
$desktop = $shell.SpecialFolders('Desktop')
$lnk = $shell.CreateShortcut((Join-Path $desktop 'MarkOut.lnk'))
$lnk.TargetPath = $pwsh.Source
# Hidden window so nothing flashes on screen; -NoProfile so no other scripts load with it.
$lnk.Arguments = "-NoProfile -WindowStyle Hidden -File `"$scriptPath`""
$lnk.Hotkey = 'CTRL+SHIFT+M'
$lnk.Description = 'Convert clipboard Markdown to rich text'
$lnk.Save()
Write-Host "Created Desktop shortcut with Ctrl+Shift+M" -ForegroundColor Green
Write-Host "`nDone! Copy Markdown, press Ctrl+Shift+M, paste into Outlook." -ForegroundColor Cyan
