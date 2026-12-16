# Run: powershell -NoProfile -ExecutionPolicy Bypass -File windows\tests\apps-essential.Tests.ps1
# All installation and discovery calls below are mocked; no apps are installed.
$ErrorActionPreference = 'Stop'
$setupScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts/apps-essential_amd64.ps1'
. $setupScript
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts/apps-optional.ps1')
$apps = @(Get-EssentialApps) + @(Get-OptionalApps)
$driveApp = $apps | Where-Object { $_.Id -eq 'Google.GoogleDrive' }

function Assert-Condition {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw $Message }
}

& {
    . $setupScript
    function Test-Path {
        param($LiteralPath, $PathType)
        return $LiteralPath -eq $script:registryPath -or $LiteralPath -eq $script:executablePath
    }
    function Get-ChildItem {
        param($LiteralPath, [switch]$Directory)
        if ($Directory) {
            return [pscustomobject]@{Name = '132.0.0.0'; FullName = (Join-Path $LiteralPath '132.0.0.0')}
        }
        $key = [pscustomobject]@{DisplayName = $script:displayName}
        $key | Add-Member -MemberType ScriptMethod -Name GetValue -Value {
            param($Name)
            if ($Name -eq 'DisplayName') { return $this.DisplayName }
        }
        return $key
    }
    function Get-Item {
        param($LiteralPath)
        $key = [pscustomobject]@{ExecutablePath = $script:executablePath}
        $key | Add-Member -MemberType ScriptMethod -Name GetValue -Value {
            param($Name)
            return '"' + $this.ExecutablePath + '"'
        }
        return $key
    }
    function Get-Command { param($Name, $CommandType, $ErrorAction) return $null }

    $script:executablePath = $null
    foreach ($root in @('HKLM:\Software', 'HKLM:\Software\WOW6432Node',
        'HKCU:\Software', 'HKCU:\Software\WOW6432Node')) {
        $script:registryPath = Join-Path $root 'Microsoft\Windows\CurrentVersion\Uninstall'
        foreach ($case in @(
            @{App = $apps[0]; Name = 'Microsoft Visual Studio Code (User)'},
            @{App = $apps[1]; Name = 'Google Chrome'},
            @{App = $driveApp; Name = 'Google Drive'}
        )) {
            $script:displayName = $case.Name
            $evidence = Get-LocalAppEvidence $case.App
            Assert-Condition ($evidence -like 'Windows installation record:*') "Missed $($case.Name) in $root"
        }
    }
    $script:displayName = 'Google Chrome Beta'
    Assert-Condition ($null -eq (Get-LocalAppEvidence $apps[1])) 'Chrome Beta must not count as stable Chrome'

    $script:registryPath = $null
    foreach ($path in @(
        (Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'),
        (Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe'),
        (Join-Path $env:LOCALAPPDATA 'Google\Chrome\Application\chrome.exe')
    )) {
        $script:executablePath = $path
        Assert-Condition ((Get-LocalAppEvidence $apps[1]) -like 'executable:*') "Missed Chrome executable: $path"
    }
    $script:registryPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe'
    $script:executablePath = 'C:\Custom Chrome\chrome.exe'
    Assert-Condition ((Get-LocalAppEvidence $apps[1]) -like 'registered executable:*') 'Missed custom Chrome App Paths registration'

    $script:registryPath = Join-Path $env:ProgramFiles 'Google\Drive File Stream'
    $script:executablePath = Join-Path $script:registryPath '132.0.0.0\GoogleDriveFS.exe'
    Assert-Condition ((Get-LocalAppEvidence $driveApp) -like 'executable:*') 'Missed versioned Google Drive executable'
    Write-Host 'PASS: machine/user registry views, Chrome executable paths, custom paths, versioned Drive, and Chrome Beta exclusion.'
}

& {
    . $setupScript
    function Get-LocalAppEvidence { param($App) return $script:evidence }
    function Get-Process { param($Name, $ErrorAction) return $null }
    function Set-VSCodeContextMenu { param([switch]$SkipIfMissing) $script:menuCalls++ }
    function Invoke-AppWinget {
        param([string[]]$Arguments, [switch]$ShowOutput)
        $script:calls.Add($Arguments -join ' ')
        if ($Arguments[0] -eq 'list') {
            return [pscustomobject]@{ExitCode = $script:lookupExit; Output = 'Simulated lookup'}
        }
        Assert-Condition $ShowOutput 'Installer output must be shown'
        if ($Arguments -contains 'Microsoft.VisualStudioCode') {
            Assert-Condition (-not ($Arguments -contains '--force') -and $Arguments -contains '--override' -and $Arguments -contains 'x64') 'Wrong VS Code installer options'
            $overrideIndex = [Array]::IndexOf($Arguments, '--override')
            Assert-Condition ($Arguments[$overrideIndex + 1] -ceq '/verysilent /suppressmsgboxes /norestart /log /mergetasks=!runcode,addcontextmenufiles,addcontextmenufolders,associatewithfiles,addtopath') 'VS Code override must reach WinGet as one argument without literal single quotes'
        } else {
            Assert-Condition ($Arguments -contains 'x64' -and $Arguments -contains 'machine') 'Wrong installer options'
        }
        return [pscustomobject]@{ExitCode = $script:installExit; Output = 'Simulated installer'}
    }
    foreach ($app in ($apps | Where-Object { $_.Id -ne 'Google.Chrome' })) {
        foreach ($case in @('local-installed', 'winget-installed', 'absent', 'lookup-error', 'install-error')) {
            $script:calls = [System.Collections.Generic.List[string]]::new()
            $script:menuCalls = 0
            $script:evidence = if ($case -eq 'local-installed') { 'Windows installation record' } else { $null }
            $script:lookupExit = if ($case -eq 'winget-installed') { 0 } elseif ($case -eq 'lookup-error') { -1978335217 } else { -1978335212 }
            $script:installExit = if ($case -eq 'install-error') { -1978335217 } else { 0 }
            $failed = $false
            try { Install-EssentialApp $app *> $null } catch { $failed = $true }
            $isVSCode = $app.Id -eq 'Microsoft.VisualStudioCode'
            $expectedFailure = $case -in @('install-error', 'lookup-error')
            Assert-Condition ($failed -eq $expectedFailure) "Wrong outcome for $($app.Id): $case"
            $expectedCalls = if ($case -eq 'local-installed') { 0 } elseif ($case -in @('absent', 'install-error')) { 2 } else { 1 }
            Assert-Condition ($script:calls.Count -eq $expectedCalls) "Unexpected download attempt for $($app.Id): $case"
            if ($isVSCode) { Assert-Condition ($script:menuCalls -eq [int](-not $expectedFailure)) "Wrong VS Code menu setup: $case" }
        }
    }
    Write-Host 'PASS: all apps skip existing installs; VS Code menu setup and errors are handled.'
}

& {
    . $setupScript
    function Get-LocalAppEvidence { param($App) return $null }
    function Invoke-AppWinget { return [pscustomobject]@{ExitCode = -1978335212; Output = 'Not found'} }
    function Get-Process { param($Name, $ErrorAction) return [pscustomobject]@{ProcessName = 'CodeSetup-stable'} }
    $failure = $null
    try { Install-EssentialApp $apps[0] *> $null } catch { $failure = $_ }
    Assert-Condition ($null -ne $failure -and $failure.Exception.Message -match 'Let any VS Code update finish') 'Missing instructions for an active VS Code updater'
    Write-Host 'PASS: an active VS Code updater prevents a conflicting installation.'
}

Assert-Condition (-not (@(Get-EssentialApps).Id -contains 'OpenAI.Codex')) 'Codex must be optional.'
Assert-Condition (@(Get-OptionalApps).Id -contains 'OpenAI.Codex') 'Optional apps must include Codex.'
Assert-Condition (-not (@(Get-EssentialApps).Id -contains 'Google.GoogleDrive')) 'Google Drive must be optional.'
Assert-Condition (@(Get-OptionalApps).Id -contains 'Google.GoogleDrive') 'Optional apps must include Google Drive.'

& {
    . $setupScript
    function Get-LocalAppEvidence { param($App) return $script:evidence }
    function Invoke-AppWinget { throw 'Chrome must not use WinGet.' }
    function Install-GoogleChrome { param($App) $script:chromeCalls++ }
    foreach ($installed in @($true, $false)) {
        $script:evidence = if ($installed) { 'Existing Chrome' } else { $null }
        $script:chromeCalls = 0
        Install-EssentialApp $apps[1] *> $null
        Assert-Condition ($script:chromeCalls -eq [int](-not $installed)) 'Chrome should install directly only when missing.'
    }
    Write-Host 'PASS: Chrome skips existing installations and never uses WinGet.'
}

& {
    . $setupScript
    function Invoke-WebRequest {
        param([switch]$UseBasicParsing, $Uri, $OutFile, $ErrorAction)
        Assert-Condition ($Uri -ceq 'https://dl.google.com/dl/chrome/install/googlechromestandaloneenterprise64.msi') 'Download must use Google.'
        $script:installerPath = $OutFile
        if ($case -eq 'download-error') { throw 'Simulated download failure' }
        [IO.File]::WriteAllBytes($OutFile, [byte[]]@(0))
    }
    function Get-AuthenticodeSignature {
        param($LiteralPath)
        $certificate = [pscustomobject]@{Publisher = $(if ($case -eq 'wrong-publisher') { 'Someone Else' } else { 'Google LLC' })}
        $certificate | Add-Member ScriptMethod GetNameInfo { param($Type, $Issuer) return $this.Publisher }
        return [pscustomobject]@{
            Status = $(if ($case -eq 'invalid-signature') { 'HashMismatch' } else { 'Valid' })
            SignerCertificate = $(if ($case -eq 'unsigned') { $null } else { $certificate })
        }
    }
    function Start-Process {
        param($FilePath, $ArgumentList, $WindowStyle, [switch]$Wait, [switch]$PassThru, $ErrorAction)
        $script:launches++
        Assert-Condition ($FilePath -like '*\msiexec.exe' -and $ArgumentList -contains '/qn' -and
            $ArgumentList -contains '/norestart' -and $ArgumentList -contains '/L*v' -and
            $ArgumentList -contains ('"' + $script:installerPath + '"') -and $Wait -and $PassThru -and $WindowStyle -eq 'Hidden') 'Wrong MSI launch.'
        return [pscustomobject]@{ExitCode = $(if ($case -eq 'install-error') { 1603 } elseif ($case -eq 'restart-required') { 3010 } else { 0 })}
    }
    function Get-LocalAppEvidence { param($App) if ($case -ne 'not-detected') { return 'Installed Chrome' } }
    foreach ($case in @('success', 'restart-required', 'invalid-signature', 'wrong-publisher', 'unsigned', 'download-error', 'install-error', 'not-detected')) {
        $script:launches = 0
        $script:installerPath = $null
        $failure = $null
        try { Install-GoogleChrome -App $apps[1] *> $null } catch { $failure = $_ }
        Assert-Condition (($null -ne $failure) -eq ($case -notin @('success', 'restart-required'))) "Wrong Chrome outcome: $case"
        $expectedLaunches = [int]($case -in @('success', 'restart-required', 'install-error', 'not-detected'))
        Assert-Condition ($script:launches -eq $expectedLaunches) "Unverified installer ran: $case"
        Assert-Condition (-not (Test-Path -LiteralPath $script:installerPath)) 'Temporary MSI must be removed.'
        if ($case -in @('install-error', 'not-detected')) { Assert-Condition ($failure.Exception.Message -match 'Installer log:') 'Missing installer log path.' }
    }
    Write-Host 'PASS: Google signature verification, MSI success/restart/failure, detection, and cleanup.'
}
