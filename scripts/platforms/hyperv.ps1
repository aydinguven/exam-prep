# Hyper-V on this PC: everything the lab does to its three VMs. Run by scripts/platforms/hyperv.mjs
# as   powershell -File hyperv.ps1 -Action <name> -ParamsFile <json file>
# Nothing from the app is ever pasted into this script: every value arrives in the JSON file.
# Each VM the lab makes carries the course's tag in its Notes, and no VM without that tag is ever
# started, stopped, restored or removed here.
param(
  [Parameter(Mandatory = $true)][string]$Action,
  [Parameter(Mandatory = $true)][string]$ParamsFile
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$P = Get-Content -Raw -Encoding UTF8 -LiteralPath $ParamsFile | ConvertFrom-Json
$Keys = @('cp1', 'w1', 'w2')
$script:Fail = $false

function Say([string]$Text) { [Console]::Out.WriteLine($Text) }
function Ok([string]$Text) { Say "  ok    $Text" }
function Warn([string]$Text) { Say "  warn  $Text" }
function Bad([string]$Text) { Say "  FAIL  $Text"; $script:Fail = $true }
function Die([string]$Text) { Say "ERROR: $Text"; exit 1 }

function Test-HyperV {
  return [bool](Get-Module -ListAvailable -Name Hyper-V) -and [bool](Get-Service vmms -ErrorAction SilentlyContinue)
}
function Get-LabDir {
  if ($P.dir) { return $P.dir }
  return (Join-Path (Get-VMHost).VirtualHardDiskPath $P.tag)
}
function Get-BasePath { return (Join-Path (Get-LabDir) $P.baseName) }
function Get-LabVm([string]$Key) { return Get-VM -Name $P.names.$Key -ErrorAction SilentlyContinue }
function Test-Mine($Vm) { return $Vm -and ($Vm.Notes -eq $P.tag) }
function Find-QemuImg {
  $cmd = Get-Command qemu-img.exe -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  foreach ($dir in @("$env:ProgramFiles\qemu", "$env:ProgramFiles\qemu-img", "${env:ProgramFiles(x86)}\qemu")) {
    $exe = Join-Path $dir 'qemu-img.exe'
    if (Test-Path -LiteralPath $exe) { return $exe }
  }
  return $null
}

function Invoke-Preflight {
  Say "Checking Hyper-V on $env:COMPUTERNAME ..."
  if (-not (Test-HyperV)) {
    Bad 'Hyper-V is not enabled on this PC. Turn on "Hyper-V" under Windows features (needs Windows Pro or Server), restart, then check again.'
    return
  }
  Ok 'Hyper-V is enabled'
  $id = [Security.Principal.WindowsIdentity]::GetCurrent()
  $who = New-Object Security.Principal.WindowsPrincipal $id
  $admin = $who.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
  $hvAdmin = $who.IsInRole((New-Object Security.Principal.SecurityIdentifier 'S-1-5-32-578'))
  if ($admin) { Ok 'the dev server runs as administrator' }
  elseif ($hvAdmin) { Warn 'the dev server is not elevated. Starting, stopping and snapshots work for Hyper-V Administrators, but creating the VMs formats a small disk, which usually needs an elevated PowerShell: start npm run dev from one for the create step.' }
  else { Bad 'the dev server may not manage Hyper-V. Start npm run dev from an elevated PowerShell (Run as administrator).' }

  $sw = Get-VMSwitch -Name $P.switch -ErrorAction SilentlyContinue
  if (-not $sw) {
    $have = (Get-VMSwitch | ForEach-Object { "$($_.Name) [$($_.SwitchType)]" }) -join ', '
    Bad "virtual switch '$($P.switch)' not found. Available: $have"
  }
  elseif ($sw.SwitchType -eq 'External') { Ok "switch '$($P.switch)' is external: the VMs sit on your LAN" }
  else { Warn "switch '$($P.switch)' is $($sw.SwitchType). The VMs keep the fixed addresses above, so this only works if that switch's network contains them and $($P.gateway) routes for it. The built-in Default Switch changes its network on restarts; use an external switch, or an internal one with your own NAT." }

  $base = Get-BasePath
  if (Test-Path -LiteralPath $base) { Ok "$($P.osName) image $($P.baseName) is already there and will be reused" }
  elseif (Find-QemuImg) { Ok "qemu-img found: $(Find-QemuImg)" }
  else { Bad 'qemu-img.exe was not found. It converts the cloud image to a Hyper-V disk. Install QEMU for Windows (or the qemu-img package), make sure qemu-img.exe is on PATH, and restart npm run dev.' }

  $freeMb = [int]((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1024)
  if ($freeMb -ge 12288) { Ok "$freeMb MB memory free (lab uses 12288)" } else { Warn "$freeMb MB memory free; the three VMs use 12288 MB" }

  foreach ($key in $Keys) {
    $name = $P.names.$key
    $vm = Get-LabVm $key
    if (-not $vm) {
      Ok "name $name is free for $key"
      if (Test-Connection -ComputerName $P.ips.$key -Count 1 -Quiet) { Bad "$($P.ips.$key) already answers ping: pick a free address for $key" }
      else { Ok "$($P.ips.$key) looks free" }
    }
    elseif (-not (Test-Mine $vm)) { Bad "a VM called $name exists but was not made by this lab (its Notes do not say $($P.tag)): rename or remove it" }
    elseif ($vm.State -eq 'Running') { Warn "VM $name already exists: it is kept, not recreated (only its lab ssh key and host names are refreshed)" }
    else { Bad "VM $name exists but is $($vm.State): start it or remove it with Remove lab VMs on this page" }
  }
  if ($script:Fail) { Say 'Fix the FAIL lines above, then check again.' } else { Say 'Ready to create the lab.' }
}

function New-BaseImage {
  $base = Get-BasePath
  if (Test-Path -LiteralPath $base) { Say "Template $($P.baseName) exists, reusing it."; return }
  $qemu = Find-QemuImg
  if (-not $qemu) { Die 'qemu-img.exe was not found on this PC (see the check step).' }
  $dir = Get-LabDir
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  $own = $P.imageUrl -notmatch '^https?://'
  if ($own) {
    # An image the user downloaded themselves is used where it lies.
    $img = $P.imageUrl
    if (-not (Test-Path -LiteralPath $img)) { Die "The $($P.osName) image $img is not on this PC. Correct the path in Lab setup." }
  } else {
    $img = Join-Path $dir (Split-Path -Leaf ([uri]$P.imageUrl).AbsolutePath)
  }
  if (-not (Test-Path -LiteralPath $img)) {
    Say "Downloading $($P.osName) cloud image ..."
    # Download to a .part file so an interrupted download is never mistaken for the image.
    Invoke-WebRequest -UseBasicParsing -Uri $P.imageUrl -OutFile "$img.part"
    Move-Item -Force -LiteralPath "$img.part" -Destination $img
  }
  Say "Creating template $($P.baseName) ..."
  & $qemu convert -f qcow2 $img -O vhdx -o subformat=dynamic "$base.part"
  if ($LASTEXITCODE -ne 0) { Die "qemu-img could not convert the image (exit $LASTEXITCODE)." }
  # Hyper-V refuses disks marked sparse, which qemu-img may do on Windows.
  & fsutil.exe sparse setflag "$base.part" 0 | Out-Null
  Move-Item -Force -LiteralPath "$base.part" -Destination $base
  # The download is no longer needed. A file the user supplied is theirs and stays.
  if (-not $own) { Remove-Item -Force -LiteralPath $img }
}

# A small FAT disk labelled CIDATA holding the VM's first-boot settings (cloud-init "NoCloud").
function New-SeedDisk([string]$Path, $Files) {
  if (Test-Path -LiteralPath $Path) { Remove-Item -Force -LiteralPath $Path }
  New-VHD -Path $Path -SizeBytes 64MB -Dynamic | Out-Null
  try {
    $disk = Mount-VHD -Path $Path -Passthru | Get-Disk
    Initialize-Disk -Number $disk.Number -PartitionStyle MBR
    $part = New-Partition -DiskNumber $disk.Number -UseMaximumSize
    $vol = Format-Volume -Partition $part -FileSystem FAT32 -NewFileSystemLabel 'CIDATA' -Confirm:$false
    $utf8 = New-Object System.Text.UTF8Encoding $false
    foreach ($f in $Files.PSObject.Properties) {
      # Unix line ends and no byte-order mark, or cloud-init does not read the files.
      [IO.File]::WriteAllText((Join-Path $vol.Path $f.Name), ($f.Value -replace "`r`n", "`n"), $utf8)
    }
  }
  finally {
    # A disk left mounted cannot be attached to the VM.
    Dismount-VHD -Path $Path -ErrorAction SilentlyContinue
  }
}

function Invoke-Create {
  if (-not (Test-HyperV)) { Die 'Hyper-V is not enabled on this PC.' }
  if (-not (Get-VMSwitch -Name $P.switch -ErrorAction SilentlyContinue)) { Die "virtual switch '$($P.switch)' not found." }
  New-BaseImage
  $base = Get-BasePath
  foreach ($key in $Keys) {
    $name = $P.names.$key
    $vm = Get-LabVm $key
    if ($vm) {
      if (-not (Test-Mine $vm)) { Die "a VM called $name exists but was not made by this lab." }
      Say "VM $name ($key) exists, leaving it alone."
      continue
    }
    Say "Creating $key ($name) at $($P.ips.$key) ..."
    $dir = Join-Path (Get-LabDir) $name
    if (Test-Path -LiteralPath $dir) { Die "the folder $dir is left over from an earlier VM. Remove it, then run this again." }
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $disk = Join-Path $dir "$name.vhdx"
    Copy-Item -LiteralPath $base -Destination $disk
    Resize-VHD -Path $disk -SizeBytes 30GB
    $seed = Join-Path $dir "$name-seed.vhdx"
    New-SeedDisk $seed $P.seeds.$key
    New-VM -Name $name -Generation 2 -MemoryStartupBytes 4GB -VHDPath $disk -SwitchName $P.switch -Path $dir | Out-Null
    Set-VM -Name $name -ProcessorCount 2 -StaticMemory -Notes $P.tag -AutomaticCheckpointsEnabled $false -CheckpointType Standard
    Set-VMFirmware -VMName $name -EnableSecureBoot On -SecureBootTemplate MicrosoftUEFICertificateAuthority
    # Empty disks for the course's storage tasks, before the seed disk so they come first in the guest.
    $n = 1
    foreach ($gb in @($P.extraDisks)) {
      $data = Join-Path $dir "$name-data$n.vhdx"
      New-VHD -Path $data -SizeBytes ([int64]$gb * 1GB) -Dynamic | Out-Null
      Add-VMHardDiskDrive -VMName $name -Path $data
      $n++
    }
    Add-VMHardDiskDrive -VMName $name -Path $seed
    $boot = Get-VMHardDiskDrive -VMName $name | Where-Object { $_.Path -eq $disk } | Select-Object -First 1
    Set-VMFirmware -VMName $name -FirstBootDevice $boot
    Start-VM -Name $name
  }
}

function Invoke-State {
  $out = @{ host = $env:COMPUTERNAME; hyperv = (Test-HyperV); base = $false; baseName = $P.baseName; vms = @{} }
  if ($out.hyperv) {
    $out.base = (Test-Path -LiteralPath (Get-BasePath))
    foreach ($key in $Keys) {
      $vm = Get-LabVm $key
      if (-not $vm) { $out.vms[$key] = @{ exists = $false }; continue }
      $snaps = @()
      if (Test-Mine $vm) {
        $snaps = @(Get-VMSnapshot -VMName $vm.Name | ForEach-Object {
            @{ name = $_.Name; time = [int][double]::Parse((Get-Date $_.CreationTime.ToUniversalTime() -UFormat %s), [Globalization.CultureInfo]::InvariantCulture) }
          })
      }
      $out.vms[$key] = @{ exists = $true; mine = (Test-Mine $vm); state = "$($vm.State)"; snapshots = $snaps }
    }
  }
  Say ('STATE ' + ($out | ConvertTo-Json -Depth 6 -Compress))
}

# The lab's VMs, each checked to be the lab's own right before it is touched.
function Get-MyVms {
  $list = @()
  foreach ($key in $Keys) {
    $vm = Get-LabVm $key
    if (-not $vm) { Say "$key ($($P.names.$key)): not there. Check Lab setup."; $script:Fail = $true; continue }
    if (-not (Test-Mine $vm)) { Say "SKIPPED $($vm.Name): its Notes do not say $($P.tag), so it is not a lab VM."; $script:Fail = $true; continue }
    $list += @{ key = $key; vm = $vm }
  }
  return $list
}

function Invoke-Power {
  foreach ($it in (Get-MyVms)) {
    $name = $it.vm.Name
    if ($P.op -eq 'on') {
      if ($it.vm.State -eq 'Running') { Say "$($it.key) ($name) is already running"; continue }
      Say "Starting $($it.key) ($name) ..."
      Start-VM -Name $name
      Say "  $($it.key) started"
    }
    else {
      if ($it.vm.State -eq 'Off') { Say "$($it.key) ($name) is already off"; continue }
      Say "Shutting down $($it.key) ($name) ..."
      # Asks the guest to stop cleanly; -Force turns it off if it has not done so after five minutes.
      Stop-VM -Name $name -Force
      Say "  $($it.key) is off"
    }
  }
}

function Invoke-Snapshot {
  $mine = Get-MyVms
  if ($script:Fail) { Say 'Nothing was changed.'; return }
  $has = @{}
  foreach ($it in $mine) { $has[$it.key] = [bool](Get-VMSnapshot -VMName $it.vm.Name -Name $P.snapshot -ErrorAction SilentlyContinue) }
  if ($P.op -eq 'save') {
    if (($has.Values | Where-Object { $_ }).Count -eq 3 -and $P.keep) { Say "Snapshot $($P.snapshot) already exists; keeping it."; return }
    foreach ($it in $mine) { if ($has[$it.key]) { Die "Snapshot $($P.snapshot) already exists on $($it.vm.Name). Delete it first or pick another name." } }
    foreach ($it in $mine) { Say "Snapshot $($P.snapshot) of $($it.vm.Name) ..."; Checkpoint-VM -Name $it.vm.Name -SnapshotName $P.snapshot }
    Say "Saved $($P.snapshot)."
  }
  elseif ($P.op -eq 'restore') {
    foreach ($it in $mine) { if (-not $has[$it.key]) { Die "$($it.vm.Name) has no snapshot $($P.snapshot). Nothing was changed." } }
    foreach ($it in $mine) { Say "Rolling $($it.vm.Name) back to $($P.snapshot) ..."; Restore-VMSnapshot -VMName $it.vm.Name -Name $P.snapshot -Confirm:$false }
    foreach ($it in $mine) { if ((Get-VM -Name $it.vm.Name).State -ne 'Running') { Start-VM -Name $it.vm.Name } }
    Say "Restored $($P.snapshot) and started the VMs. The cluster needs a minute or two before kubectl get nodes shows Ready."
  }
  else {
    foreach ($it in $mine) { if ($has[$it.key]) { Say "Deleting $($P.snapshot) from $($it.vm.Name) ..."; Remove-VMSnapshot -VMName $it.vm.Name -Name $P.snapshot } }
    Say "Deleted $($P.snapshot)."
  }
}

function Invoke-Destroy {
  foreach ($key in $P.targets) {
    if ($key -eq 'template') {
      $base = Get-BasePath
      if (Test-Path -LiteralPath $base) { Remove-Item -Force -LiteralPath $base; Say "Removed the $($P.osName) image $($P.baseName)." }
      else { Say 'The image is not there, nothing to remove.' }
      continue
    }
    $name = $P.names.$key
    $vm = Get-LabVm $key
    if (-not $vm) { Say "$key ($name): not there, nothing to remove"; continue }
    if (-not (Test-Mine $vm)) { Say "SKIPPED $name`: its Notes do not say $($P.tag), so it is not a lab VM"; $script:Fail = $true; continue }
    Say "Removing $key ($name) ..."
    if ($vm.State -ne 'Off') { Stop-VM -Name $name -TurnOff -Force }
    Get-VMSnapshot -VMName $name -ErrorAction SilentlyContinue | Remove-VMSnapshot -IncludeAllChildSnapshots -ErrorAction SilentlyContinue
    Remove-VM -Name $name -Force
    # Remove-VM keeps the disks. The VM's folder was made by this lab and holds nothing else.
    $dir = Join-Path (Get-LabDir) $name
    if ($name -and (Test-Path -LiteralPath (Join-Path $dir "$name.vhdx"))) { Remove-Item -Recurse -Force -LiteralPath $dir }
    Say '  removed'
  }
  if (-not $script:Fail) { Say 'Done.' }
}

try {
  switch ($Action) {
    'preflight' { Invoke-Preflight }
    'create' { Invoke-Create }
    'state' { Invoke-State }
    'power' { Invoke-Power }
    'snapshot' { Invoke-Snapshot }
    'destroy' { Invoke-Destroy }
    default { Die "Unknown action $Action" }
  }
}
catch {
  Say "ERROR: $($_.Exception.Message)"
  exit 1
}
if ($script:Fail) { exit 1 }
exit 0
