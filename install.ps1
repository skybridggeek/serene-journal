# Download and install the latest Serene Journal for the current Windows user.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$appName = 'Serene Journal'
$assetName = 'serene-journal-windows-x64-setup.exe'
$url = "https://github.com/skybridggeek/serene-journal/releases/latest/download/$assetName"
$installer = Join-Path $env:TEMP $assetName

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {
    # Newer PowerShell versions negotiate TLS automatically.
}

Write-Host "Downloading $appName..."
try {
    Invoke-WebRequest -Uri $url -OutFile $installer -UseBasicParsing
} catch {
    if (Test-Path $installer) {
        Remove-Item $installer -Force -ErrorAction SilentlyContinue
    }
    throw "Could not download $appName. $($_.Exception.Message)"
}

Write-Host "Installing $appName..."
try {
    $process = Start-Process -FilePath $installer -ArgumentList '/S' -Wait -PassThru
    if ($process.ExitCode -ne 0) {
        throw "The installer exited with code $($process.ExitCode)."
    }
} finally {
    Remove-Item $installer -Force -ErrorAction SilentlyContinue
}

Write-Host ''
Write-Host "$appName is installed. Open it from the Start menu."
