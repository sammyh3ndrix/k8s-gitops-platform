# Turns on Hyper-V. Run as administrator. Takes effect after a restart, which this does not trigger.
$ErrorActionPreference = 'Stop'
Start-Transcript "$env:ProgramData\linux-lab-hyperv.log" -Append | Out-Null
try {
    $result = Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-All -All -NoRestart
    "Hyper-V enabled. Restart needed: $($result.RestartNeeded)"
} catch { "FAILED: $_" } finally { Stop-Transcript | Out-Null }
