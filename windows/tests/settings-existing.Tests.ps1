# Run with Windows PowerShell. Uses temporary registry data and mocks changes.
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts/settings.ps1')
function Assert-Condition { param([bool]$Condition, [string]$Message) if (-not $Condition) { throw $Message } }

$testKey = 'HKCU:\Software\dev-choking-test-' + [guid]::NewGuid().ToString('N')
try {
    Set-RegistryValue $testKey 'Example' 1
    $key = Get-Item -LiteralPath $testKey
    $before = $key.GetValue('Example')
    Set-RegistryValue $testKey 'Example' 1
    Assert-Condition ($key.GetValue('Example') -eq $before) 'Existing registry value changed.'
    Set-RegistryValue $testKey 'Example' 0
    Assert-Condition ($key.GetValue('Example') -eq 0) 'Different registry value was not corrected.'
} finally { Remove-Item -LiteralPath $testKey -Force -ErrorAction SilentlyContinue }

& {
    function powercfg.exe {
        $global:LASTEXITCODE = 0
        'Minimum Possible Setting: 0x00000000'
        'Maximum Possible Setting: 0xffffffff'
        'Possible Settings increment: 0x00000001'
        "Current AC Power Setting Index: $script:acIndex"
        'Current DC Power Setting Index: 0x00000000'
    }
    $script:acIndex = '0x00000000'
    Assert-Condition (Test-AcPowerTimeoutZero 'SUB_SLEEP' 'STANDBYIDLE') 'Zero AC timeout was not detected.'
    $script:acIndex = '0x0000003c'
    Assert-Condition (-not (Test-AcPowerTimeoutZero 'SUB_SLEEP' 'STANDBYIDLE')) 'Minimum value was mistaken for the AC timeout.'
}
& {
    $script:sets = 0
    $script:notifications = 0
    function Get-UserLocaleFormat { param($LocaleType) return $script:formats[[int]$LocaleType] }
    function Set-UserLocaleFormat { param($LocaleType, $Value) $script:sets++; $script:formats[[int]$LocaleType] = $Value }
    function Update-RegionalFormatNotification { $script:notifications++ }
    $script:formats = @{0x1f='yyyy-MM-dd'; 0x20='yyyy-MM-dd'; 0x79='HH:mm'; 0x1003='HH:mm:ss'; 0x0d='0'; 0x100a='9'}
    Set-RegionalFormats
    Assert-Condition ($script:sets -eq 0 -and $script:notifications -eq 0) 'Matching formats should not be rewritten.'
    $script:formats[0x79] = 'h:mm tt'
    Set-RegionalFormats
    Assert-Condition ($script:sets -eq 1 -and $script:notifications -eq 1) 'Only the incorrect format should be updated.'
}
Write-Host 'PASS: existing registry, AC timeout, and regional values are checked before changes.'
