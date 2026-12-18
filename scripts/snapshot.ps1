<#
  snapshot.ps1 — VMware snapshot helper for the lab VM (run on the Windows host).
  vmrun is not on PATH, so we call it by full path and CHECK its exit code.

    .\snapshot.ps1 list
    .\snapshot.ps1 take   lab-ready
    .\snapshot.ps1 revert pre-demo
    .\snapshot.ps1 delete old-snap -Force
    .\snapshot.ps1 start
    .\snapshot.ps1 stop

  Override the VM path with -Vmx if yours differs.
#>
param(
  [Parameter(Position=0)][ValidateSet('list','take','revert','start','stop','delete')]
  [string]$Action = 'list',
  [Parameter(Position=1)][string]$Name = '',
  [switch]$Force,
  [string]$Vmx = 'E:\VMlab\docker-sec-lab\docker-sec-lab.vmx',
  [string]$VmRun = 'C:\Program Files (x86)\VMware\VMware Workstation\vmrun.exe'
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $VmRun)) { Write-Error "vmrun not found at $VmRun"; exit 1 }
if (-not (Test-Path $Vmx))   { Write-Error "VM not found at $Vmx — build it first."; exit 1 }

function Invoke-VmRun {
  param([string[]]$VmArgs)
  $out = & $VmRun @VmArgs 2>&1
  if ($LASTEXITCODE -ne 0) { Write-Error "vmrun $($VmArgs -join ' ') failed (exit $LASTEXITCODE): $out"; exit $LASTEXITCODE }
  return $out
}

switch ($Action) {
  'list'   { Invoke-VmRun @('listSnapshots', $Vmx) }
  'take'   {
    if (-not $Name) { Write-Error 'need a snapshot name'; exit 1 }
    Invoke-VmRun @('snapshot', $Vmx, $Name); "snapshot '$Name' taken"
    Invoke-VmRun @('listSnapshots', $Vmx)
  }
  'revert' {
    if (-not $Name) { Write-Error 'need a snapshot name'; exit 1 }
    Invoke-VmRun @('revertToSnapshot', $Vmx, $Name)   # if this fails, we exit above
    Invoke-VmRun @('start', $Vmx, 'nogui'); "reverted to '$Name' and started"
  }
  'delete' {
    if (-not $Name) { Write-Error 'need a snapshot name'; exit 1 }
    if (-not $Force) { Write-Error "refusing to delete '$Name' without -Force"; exit 1 }
    Invoke-VmRun @('deleteSnapshot', $Vmx, $Name); "deleted '$Name'"
  }
  'start'  { Invoke-VmRun @('start', $Vmx, 'nogui'); 'started (headless)' }
  'stop'   { Invoke-VmRun @('stop', $Vmx, 'soft'); 'stopped' }
}
