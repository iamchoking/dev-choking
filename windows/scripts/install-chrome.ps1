# Loaded by apps-essential_amd64.ps1; Chrome uses Google's stable x64 MSI directly.
function Install-GoogleChrome {
    param($App)
    $installer = Join-Path ([IO.Path]::GetTempPath()) ('dev-choking-chrome-' + [guid]::NewGuid().ToString('N') + '.msi')
    $log = [IO.Path]::ChangeExtension($installer, '.log')
    $previousProgress = $ProgressPreference
    $previousTls = [Net.ServicePointManager]::SecurityProtocol
    try {
        Write-Host '[dev-choking] Downloading Chrome from Google...'
        $ProgressPreference = 'SilentlyContinue'
        [Net.ServicePointManager]::SecurityProtocol = $previousTls -bor [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -UseBasicParsing -Uri 'https://dl.google.com/dl/chrome/install/googlechromestandaloneenterprise64.msi' -OutFile $installer -ErrorAction Stop
        $signature = Get-AuthenticodeSignature -LiteralPath $installer
        if ($signature.Status -ne 'Valid' -or $null -eq $signature.SignerCertificate -or
            $signature.SignerCertificate.GetNameInfo([Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false) -notin @('Google LLC', 'Google Inc')) {
            throw 'Chrome installer does not have a valid Google signature. Installation stopped.'
        }
        Write-Host '[dev-choking] Verified Google signature; installing Chrome...'
        $process = Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\msiexec.exe') -ArgumentList @('/i', ('"' + $installer + '"'), '/qn', '/norestart', '/L*v', ('"' + $log + '"')) -WindowStyle Hidden -Wait -PassThru -ErrorAction Stop
        if ($process.ExitCode -notin @(0, 3010)) {
            throw "Chrome installation failed (exit $($process.ExitCode)). Installer log: $log"
        }
        if (-not (Get-LocalAppEvidence $App)) { throw "Chrome installation finished, but Chrome was not found. Installer log: $log" }
        if ($process.ExitCode -eq 3010) { Write-Host '[dev-choking] Chrome installed; restart Windows to finish.' }
        else { Write-Host '[dev-choking] Chrome installed.' }
    } finally {
        $ProgressPreference = $previousProgress
        [Net.ServicePointManager]::SecurityProtocol = $previousTls
        if (Test-Path -LiteralPath $installer) { Remove-Item -LiteralPath $installer -Force }
    }
}
