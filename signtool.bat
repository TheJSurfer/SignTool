@echo off
title Self-Signer by Nahiyan Islam Joy
color 0A
cls

echo.
echo  ========================================================
echo            Self-Signer by Nahiyan Islam Joy
echo  ========================================================
echo.

set "DevName="
set /p "DevName=  Enter Publisher / Developer Name: "
set "FilePath="
set /p "FilePath=  Enter full path of the .exe file: "

set "SELF=%~f0"
set "PSModulePath="
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s = Get-Content -LiteralPath $env:SELF -Raw; iex ($s -split '(?m)^#PS#\r?$')[-1]"
if errorlevel 1 echo  Signing did not complete.

echo.
pause
exit /b

#PS#
$ErrorActionPreference = 'Stop'
$backup = $null
$path = $null
$done = $false
try {
    $name = ("$env:DevName" -replace '[,+;="<>\\#]', '').Trim()
    if (-not $name) { throw 'Publisher name cannot be empty.' }
    if ($name.Length -gt 64) { throw 'Publisher name must be 64 characters or fewer.' }

    $path = "$env:FilePath".Trim().Trim('"').Trim()
    if (-not $path) { throw 'File path cannot be empty.' }
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "File not found: $path" }
    $file = Get-Item -LiteralPath $path -Force
    $path = $file.FullName
    if ($file.Extension -ne '.exe') { throw 'Please choose an .exe file.' }
    if ($file.IsReadOnly) { throw 'File is read-only. Untick Read-only in its Properties.' }

    $subject = "CN=$name"
    $cert = Get-ChildItem Cert:\CurrentUser\My -CodeSigningCert |
        Where-Object { $_.Subject -eq $subject -and $_.HasPrivateKey -and
                       $_.NotBefore -le (Get-Date) -and $_.NotAfter -gt (Get-Date) } |
        Sort-Object NotAfter -Descending |
        Select-Object -First 1

    if (-not $cert) {
        Write-Host '  Creating new certificate...' -ForegroundColor Yellow
        $cert = New-SelfSignedCertificate -Type CodeSigningCert -Subject $subject `
            -CertStoreLocation Cert:\CurrentUser\My -HashAlgorithm SHA256 `
            -KeyLength 2048 -NotAfter (Get-Date).AddYears(10)
    }

    $backup = Join-Path $env:TEMP ([guid]::NewGuid().ToString() + '.bak')
    Copy-Item -LiteralPath $path -Destination $backup

    # Try several timestamp servers, then sign without one
    $servers = 'http://timestamp.digicert.com',
               'http://timestamp.sectigo.com',
               'http://timestamp.globalsign.com/tsa/r6advanced1',
               ''
    $lastError = 'Unknown signing error.'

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
            $check = Get-AuthenticodeSignature -LiteralPath $path

            if ($check.SignerCertificate -and
                $check.SignerCertificate.Thumbprint -eq $cert.Thumbprint -and
                $check.Status -ne 'HashMismatch' -and
                (-not $server -or $check.TimeStamperCertificate)) {
                $done = $true
                break
            }
            $lastError = $result.StatusMessage
        } catch {
            $lastError = $_.Exception.Message
        }
        Copy-Item -LiteralPath $backup -Destination $path -Force
    }

    if (-not $done) { throw $lastError }

    Write-Host ''
    Write-Host '  [OK] File signed.' -ForegroundColor Green
    Write-Host "  Publisher : $name"
    Write-Host "  Status    : $($check.Status)"
    if (-not $server) {
        Write-Host '  Note: no timestamp, so the signature expires with the certificate.' -ForegroundColor Yellow
    }
    if ($check.Status -ne 'Valid') {
        Write-Host '  Note: this is normal for self-signed files. Windows does not trust the certificate.'
    }
} catch {
    Write-Host "  [ERROR] $($_.Exception.Message)" -ForegroundColor Red
} finally {
    if ($backup -and (Test-Path -LiteralPath $backup)) {
        try {
            if (-not $done) { Copy-Item -LiteralPath $backup -Destination $path -Force }
            Remove-Item -LiteralPath $backup -Force
        } catch {
            Write-Host "  Backup of your file kept at: $backup" -ForegroundColor Yellow
        }
    }
}
if (-not $done) { exit 1 }
