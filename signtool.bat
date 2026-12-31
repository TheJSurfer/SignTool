@echo off
setlocal EnableExtensions DisableDelayedExpansion
title Self-Signer by Nahiyan Islam Joy
color 0A
cls

echo.
echo  ========================================================
echo            Self-Signer by Nahiyan Islam Joy
echo  ========================================================
echo.

set "RC=0"
set "PSEXE=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PSEXE%" set "PSEXE=powershell.exe"

set "SELF=%~f0"
set "SIGN_ARG=%~1"
set "PSModulePath="

"%PSEXE%" -NoProfile -ExecutionPolicy Bypass -Command "$p = (Get-Content -LiteralPath $env:SELF -Raw) -split '(?m)^#PS#[ \t]*\r?$'; if ($p.Count -lt 2) { Write-Host '  [ERROR] Script marker not found. Save this file as ANSI/ASCII with CRLF line endings.' -ForegroundColor Red; exit 1 }; Invoke-Expression ($p[-1])"
set "RC=%errorlevel%"
if not "%RC%"=="0" echo  Signing did not complete.

echo.
pause
endlocal & exit /b %RC%

#PS#
$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'

$backup      = $null
$path        = $null
$done        = $false
$wasReadOnly = $false
$check       = $null
$usedServer  = ''

function Resolve-Target([string]$text) {
    $t = "$text".Trim().Trim('"').Trim("'").Trim()
    if (-not $t) { return $null }
    $candidates = @($t, [Environment]::ExpandEnvironmentVariables($t))
    foreach ($c in $candidates) {
        try {
            if ([IO.File]::Exists($c)) { return [IO.Path]::GetFullPath($c) }
        } catch { }
    }
    return $null
}

try {
    # ---------- Publisher name (re-asks instead of failing) ----------
    $name = ''
    for ($i = 0; $i -lt 5 -and -not $name; $i++) {
        $raw  = Read-Host '  Enter Publisher / Developer Name'
        $name = ("$raw" -replace '[\x00-\x1F\x7F,+;="<>\\#]', '').Trim()
        if (-not $name) {
            Write-Host '  Publisher name cannot be empty. Try again.' -ForegroundColor Yellow
        } elseif ($name.Length -gt 64) {
            Write-Host '  Publisher name must be 64 characters or fewer. Try again.' -ForegroundColor Yellow
            $name = ''
        }
    }
    if (-not $name) { throw 'No valid publisher name was entered.' }

    # ---------- File path (drag-and-drop onto the .bat also works) ----------
    $candidate = "$env:SIGN_ARG"
    for ($i = 0; $i -lt 5 -and -not $path; $i++) {
        if (-not $candidate.Trim()) {
            $candidate = "$(Read-Host '  Enter full path of the .exe file (or drag it into this window)')"
        }
        $path = Resolve-Target $candidate
        if (-not $path) {
            Write-Host "  File not found: $candidate" -ForegroundColor Yellow
            $candidate = ''
        }
    }
    if (-not $path) { throw 'No valid file was provided.' }

    if ([IO.Path]::GetExtension($path) -ne '.exe') { throw "Please choose an .exe file. Got: $path" }

    # ---------- Read-only attribute: clear now, restore at the end ----------
    $info = New-Object System.IO.FileInfo -ArgumentList $path
    if ($info.IsReadOnly) {
        $info.IsReadOnly = $false
        $wasReadOnly = $true
    }

    # ---------- Make sure the file is writable and not locked ----------
    try {
        $fs = [IO.File]::Open($path, [IO.FileMode]::Open, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
        $fs.Close()
    } catch {
        throw "Cannot modify the file. It may be running, open in another program, or in a protected folder (close it, or run this as administrator). $($_.Exception.Message)"
    }

    # ---------- Find or create the certificate ----------
    $subject = "CN=$name"
    $now = Get-Date
    $cert = Get-ChildItem -Path Cert:\CurrentUser\My -CodeSigningCert -ErrorAction SilentlyContinue |
        Where-Object { $_.Subject -eq $subject -and $_.HasPrivateKey -and
                       $_.NotBefore -le $now -and $_.NotAfter -gt $now } |
        Sort-Object NotAfter -Descending |
        Select-Object -First 1

    if (-not $cert) {
        if (-not (Get-Command New-SelfSignedCertificate -ErrorAction SilentlyContinue)) {
            throw 'New-SelfSignedCertificate is not available. Windows 10 / Server 2016 or newer is required.'
        }
        Write-Host '  Creating new certificate...' -ForegroundColor Yellow
        $cert = New-SelfSignedCertificate -Type CodeSigningCert -Subject $subject `
            -CertStoreLocation Cert:\CurrentUser\My -HashAlgorithm SHA256 `
            -KeyLength 2048 -NotBefore (Get-Date).AddMinutes(-10) -NotAfter (Get-Date).AddYears(10)
    } else {
        Write-Host '  Using existing certificate.' -ForegroundColor Yellow
    }
    if (-not $cert) { throw 'Could not obtain a code-signing certificate.' }

    # ---------- Backup of the original file ----------
    try {
        $backup = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString() + '.bak')
        [IO.File]::Copy($path, $backup, $true)
    } catch {
        $backup = $path + '.' + [guid]::NewGuid().ToString() + '.bak'
        [IO.File]::Copy($path, $backup, $true)
    }

    # ---------- Sign: try several timestamp servers, then none ----------
    $servers = @(
        'http://timestamp.digicert.com',
        'http://timestamp.sectigo.com',
        'http://timestamp.comodoca.com/authenticode',
        'http://timestamp.globalsign.com/tsa/r6advanced1',
        'http://timestamp.globalsign.com/scripts/timstamp.dll',
        'http://tsa.starfieldtech.com',
        ''
    )
    $lastError = 'Signing failed for an unknown reason.'

    foreach ($server in $servers) {
        try {
            $options = @{ LiteralPath = $path; Certificate = $cert; HashAlgorithm = 'SHA256' }
            if ($server) {
                Write-Host "  Signing with timestamp: $server"
                $options.TimestampServer = $server
            } else {
                Write-Host '  Signing without timestamp...' -ForegroundColor Yellow
            }

            $result = Set-AuthenticodeSignature @options
            $check  = Get-AuthenticodeSignature -LiteralPath $path

            $ok = $check -and $check.SignerCertificate -and
                  ($check.SignerCertificate.Thumbprint -eq $cert.Thumbprint) -and
                  ($check.Status -ne 'HashMismatch') -and
                  ($check.Status -ne 'NotSigned') -and
                  ((-not $server) -or $check.TimeStamperCertificate)

            if ($ok) {
                $done = $true
                $usedServer = $server
                break
            }
            if ($result -and $result.StatusMessage) { $lastError = $result.StatusMessage }
        } catch {
            if ($_.Exception.Message) { $lastError = $_.Exception.Message }
        }

        # Failed attempt: put the original file back before trying the next option
        try {
            [IO.File]::Copy($backup, $path, $true)
        } catch {
            $lastError = "Could not restore the original file: $($_.Exception.Message)"
            break
        }
    }

    if (-not $done) { throw $lastError }

    Write-Host ''
    Write-Host '  [OK] File signed.' -ForegroundColor Green
    Write-Host "  Publisher : $name"
    Write-Host "  File      : $path"
    Write-Host "  Status    : $($check.Status)"
    if (-not $usedServer) {
        Write-Host '  Note: no timestamp, so the signature expires with the certificate.' -ForegroundColor Yellow
    }
    if ($check.Status -ne 'Valid') {
        Write-Host '  Note: this is normal for self-signed files. Windows does not trust the certificate.'
    }
} catch {
    Write-Host "  [ERROR] $($_.Exception.Message)" -ForegroundColor Red
} finally {
    try {
        if ($backup -and [IO.File]::Exists($backup)) {
            if (-not $done -and $path) { [IO.File]::Copy($backup, $path, $true) }
            [IO.File]::Delete($backup)
        }
    } catch {
        Write-Host "  Backup of your original file kept at: $backup" -ForegroundColor Yellow
    }
    try {
        if ($wasReadOnly -and $path) { (New-Object System.IO.FileInfo -ArgumentList $path).IsReadOnly = $true }
    } catch { }
}
if (-not $done) { exit 1 }
