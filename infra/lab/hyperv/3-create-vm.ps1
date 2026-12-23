# Creates the Hyper-V VM from the copied disks. Run as administrator, after the restart.
# The VM gets 192.168.77.2 on a private network. These addresses on this PC reach it:
#   127.0.0.1:2222 -> SSH        127.0.0.1:8088 -> staging sites
param([string]$Folder = "$env:USERPROFILE\Hyper-V\Linux Lab", [string]$Name = 'Linux Lab')
$ErrorActionPreference = 'Stop'
Start-Transcript "$env:ProgramData\linux-lab-hyperv.log" -Append | Out-Null
try {
    if (Get-VM -Name $Name -ErrorAction SilentlyContinue) { throw "A VM named '$Name' already exists." }

    foreach ($disk in 'system', 'attach') {
        if (-not (Test-Path "$Folder\$disk.vhdx")) {
            Convert-VHD -Path "$Folder\$disk.vhd" -DestinationPath "$Folder\$disk.vhdx" -VHDType Dynamic
        }
    }

    if (-not (Get-VMSwitch -Name Lab -ErrorAction SilentlyContinue)) {
        New-VMSwitch -Name Lab -SwitchType Internal | Out-Null
    }
    if (-not (Get-NetIPAddress -IPAddress 192.168.77.1 -ErrorAction SilentlyContinue)) {
        New-NetIPAddress -IPAddress 192.168.77.1 -PrefixLength 24 -InterfaceAlias 'vEthernet (Lab)' | Out-Null
    }
    if (-not (Get-NetNat -Name Lab -ErrorAction SilentlyContinue)) {
        New-NetNat -Name Lab -InternalIPInterfaceAddressPrefix 192.168.77.0/24 | Out-Null
    }

    # Generation 1 because the VM boots with BIOS. Fixed memory because Kubernetes expects it.
    New-VM -Name $Name -Generation 1 -MemoryStartupBytes 6GB -VHDPath "$Folder\system.vhdx" -Path $Folder -SwitchName Lab | Out-Null
    Add-VMHardDiskDrive -VMName $Name -Path "$Folder\attach.vhdx"
    Set-VM -Name $Name -ProcessorCount 4 -StaticMemory -CheckpointType Production -AutomaticCheckpointsEnabled $false `
        -AutomaticStartAction StartIfRunning -AutomaticStopAction ShutDown

    netsh interface portproxy set v4tov4 listenaddress=127.0.0.1 listenport=2222 connectaddress=192.168.77.2 connectport=22
    netsh interface portproxy set v4tov4 listenaddress=127.0.0.1 listenport=8088 connectaddress=192.168.77.2 connectport=30080

    Start-VM -Name $Name
    "Created and started '$Name'."
} catch { "FAILED: $_" } finally { Stop-Transcript | Out-Null }
