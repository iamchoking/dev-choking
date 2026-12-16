# Shared by setup scripts. Returns only when already elevated.
function Request-SetupElevation {
    param([string]$ScriptPath, [System.Collections.IDictionary]$Parameters)

    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if ($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { return }

    # Encode data and the command separately so paths and argument values do not
    # become PowerShell code when passed through the elevation boundary.
    $payload = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes(
        [Management.Automation.PSSerializer]::Serialize(@{ Path = $ScriptPath; Parameters = $Parameters })
    ))
    $command = @"
`$data = [Management.Automation.PSSerializer]::Deserialize([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('$payload')))
`$parameters = @{} + `$data.Parameters
`$result = 1
try {
    & `$data.Path @parameters
    if (`$?) { `$result = 0 } elseif (`$LASTEXITCODE) { `$result = `$LASTEXITCODE }
} catch { Write-Error `$_ -ErrorAction Continue }
Read-Host 'Press Enter to close this administrator window' | Out-Null
exit `$result
"@
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($command))
    try {
        $process = Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -Verb RunAs -WorkingDirectory (Get-Location).ProviderPath -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', $encoded) -Wait -PassThru -ErrorAction Stop
        exit $process.ExitCode
    } catch {
        Write-Error "Could not start the administrator window: $($_.Exception.Message)" -ErrorAction Continue
        exit 1
    }
}
