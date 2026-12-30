<#
.SYNOPSIS
    Self-Signer installer / launcher.

.DESCRIPTION
    Downloads signtool.bat from the GitHub repository to
    %LOCALAPPDATA%\signtool and runs it.

.EXAMPLE
    irm https://raw.githubusercontent.com/TheJSurfer/signtool/main/install.ps1 | iex
#>

$ErrorActionPreference = 'Stop'

# GitHub requires TLS 1.2 or newer; older Windows PowerShell defaults to TLS 1.0.
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$installDir = Join-Path $env:LOCALAPPDATA 'signtool'
$batPath = Join-Path $installDir 'signtool.bat'
$url = 'https://raw.githubusercontent.com/TheJSurfer/signtool/main/signtool.bat'

New-Item -ItemType Directory -Force -Path $installDir | Out-Null

Write-Host 'Downloading Self-Signer...' -ForegroundColor Cyan
Invoke-WebRequest -Uri $url -OutFile $batPath -UseBasicParsing

Write-Host "Installed to: $batPath" -ForegroundColor Green
Write-Host 'Starting Self-Signer...' -ForegroundColor Cyan
Write-Host ''

& $batPath
