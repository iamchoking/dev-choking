# Run apps-optional.cmd. Dot-source this file to inspect/test functions.
if ($MyInvocation.InvocationName -ne '.') {
    . (Join-Path $PSScriptRoot 'elevate.ps1')
    Request-SetupElevation -ScriptPath $PSCommandPath -Parameters @{}
}
# Load the shared app detection/installation functions without running essential setup.
. (Join-Path $PSScriptRoot 'apps-essential_amd64.ps1')

function Get-OptionalApps {
    [pscustomobject]@{ Id = 'OpenAI.Codex'; DisplayNamePattern = '^Codex CLI$'; Executable = 'codex.exe'
        MachinePath = 'WinGet\Links\codex.exe'; UserPath = 'Microsoft\WinGet\Links\codex.exe'; VersionedMachineDirectory = $null }
}

function Install-OptionalApps {
    foreach ($app in (Get-OptionalApps)) { Install-EssentialApp $app }
    Write-Host '[dev-choking] Codex CLI is installed. Open a new terminal and run codex to sign in.'
}

if ($MyInvocation.InvocationName -ne '.') {
    try { Install-OptionalApps } catch {
        Write-Error $_ -ErrorAction Continue
        exit 1
    }
}
