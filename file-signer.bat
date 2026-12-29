@echo off
title Self-Signer by Nahiyan Islam Joy
color 0A
mode con cols=75 lines=30
cls

echo.
echo  ========================================================
echo            Self-Signer by Nahiyan Islam Joy
echo  ========================================================
echo.

set "DevName="
set /p "DevName=  Enter Publisher / Developer Name: "
if not defined DevName echo  [ERROR] Name cannot be empty! & goto :end

set "FilePath="
set /p "FilePath=  Enter full path of the .exe file: "
if defined FilePath set "FilePath=%FilePath:"=%"
if not defined FilePath echo  [ERROR] File path cannot be empty! & goto :end
if not exist "%FilePath%" echo  [ERROR] File not found! & goto :end

set "SELF=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s = Get-Content -LiteralPath $env:SELF -Raw; iex ($s -split '(?m)^#PS#\r?$')[-1]"

:end
echo.
pause
exit /b

#PS#
$ErrorActionPreference = 'Stop'
try {
    $name = $env:DevName -replace '[,+;="<>\\]', ''
    $subject = "CN=$name"

    $cert = Get-ChildItem Cert:\CurrentUser\My -CodeSigningCert |
        Where-Object { $_.Subject -eq $subject -and $_.NotAfter -gt (Get-Date) } |
        Select-Object -First 1

    if (-not $cert) {
        Write-Host '  Creating new certificate...' -ForegroundColor Yellow
        $cert = New-SelfSignedCertificate -Type CodeSigningCert -Subject $subject `
            -CertStoreLocation Cert:\CurrentUser\My -HashAlgorithm SHA256 `
            -KeyLength 2048 -NotAfter (Get-Date).AddYears(10)
    }

    $result = Set-AuthenticodeSignature -LiteralPath $env:FilePath -Certificate $cert `
        -HashAlgorithm SHA256 -TimestampServer 'http://timestamp.digicert.com'

    if (-not $result.SignerCertificate) { throw $result.StatusMessage }

    Write-Host "  Status    : $($result.Status)"
    Write-Host "  Publisher : $name"
} catch {
    Write-Host "  [ERROR] $($_.Exception.Message)" -ForegroundColor Red
}
