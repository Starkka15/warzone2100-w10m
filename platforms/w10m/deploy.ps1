<#
  Installs the built package on a Windows 10 Mobile phone through its Device Portal,
  and can start the game and fetch its newest log and crash dump.

    .\deploy.ps1 -Phone 192.168.1.20 -Pin 123456    # first time: code from the phone's
                                                    # Settings > Update & security > For developers > Pair
    .\deploy.ps1 -Phone 192.168.1.20 -Launch        # install, then start the game
    .\deploy.ps1 -Phone 192.168.1.20 -NoInstall -Log -Dump

  The pairing is kept in the cookie jar; a code works once.
  A package with new contents needs a new version (package.ps1 -Version) to install as an update.
#>
param(
    [Parameter(Mandatory)][string]$Phone,
    [string]$Pin,
    [string]$Arch = 'arm',
    [string]$Package,
    [string]$CookieJar = (Join-Path $env:LOCALAPPDATA 'W10MLuna\portal.cookies'),
    [string]$OutDir = (Join-Path $env:TEMP 'warzone2100-w10m'),
    [switch]$NoInstall,
    [switch]$WithCertificate,   # send the .cer too (first install of a new signing certificate)
    [string[]]$LaunchArgs,          # written to LocalState\launch-args.txt ('' removes the file)
    [switch]$Launch,
    [switch]$Log,
    [switch]$Dump
)
$ErrorActionPreference = 'Stop'
$base = "https://$Phone"
$buildRoot = Join-Path (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path 'build'
if (-not $Package) { $Package = Join-Path $buildRoot "Warzone2100_$Arch.appx" }
New-Item -ItemType Directory -Force (Split-Path $CookieJar), $OutDir | Out-Null

function Invoke-Portal([string[]]$CurlArgs) {
    $out = & curl.exe -sk --noproxy '*' -b $CookieJar -c $CookieJar -w "`n%{http_code}" @CurlArgs
    $lines = @($out)
    [pscustomobject]@{ Code = [int]$lines[-1]; Body = ($lines[0..([Math]::Max(0, $lines.Count - 2))] -join "`n") }
}
function Get-Csrf {
    Invoke-Portal @("$base/") | Out-Null
    $line = Get-Content $CookieJar | Where-Object { $_ -match "`tCSRF-Token`t" } | Select-Object -Last 1
    if (-not $line) { throw 'The portal gave no CSRF token.' }
    ($line -split "`t")[-1]
}
function ConvertTo-Base64([string]$s) { [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($s)) }

if ($Pin) {
    $r = Invoke-Portal @('-X', 'POST', '-H', 'Content-Length: 0', '-H', "X-CSRF-Token: $(Get-Csrf)",
        "$base/api/authorize/pair?pin=$Pin&persistent=0")
    if ($r.Code -ne 200) { throw "Pairing failed (HTTP $($r.Code)); get a new code from the phone." }
}
$r = Invoke-Portal @('-m', '10', "$base/api/os/machinename")
if ($r.Code -eq 0) { throw "The phone doesn't answer at $Phone." }
if ($r.Code -ne 200) { throw "Not paired (HTTP $($r.Code)); run again with -Pin <code from the phone>." }

if (-not $NoInstall) {
    $name = Split-Path $Package -Leaf
    $form = @('-F', "$name=@$Package")
    if ($WithCertificate) {
        $cer = Get-ChildItem (Split-Path $Package) -Filter *.cer | Select-Object -First 1
        if ($cer) { $form += @('-F', "$($cer.Name)=@$($cer.FullName)") }
    }
    $deps = Join-Path (Split-Path $Package) "Dependencies\$Arch"
    if (Test-Path $deps) {
        Get-ChildItem $deps -Filter *.appx | ForEach-Object { $form += @('-F', "$($_.Name)=@$($_.FullName)") }
    }
    Write-Host "Installing $name"
    $r = Invoke-Portal (@('-m', '1800', '-X', 'POST', '-H', "X-CSRF-Token: $(Get-Csrf)") + $form +
        @("$base/api/app/packagemanager/package?package=$name"))
    if ($r.Code -ne 202 -and $r.Code -ne 200) { throw "Upload refused (HTTP $($r.Code)): $($r.Body)" }
    do {
        Start-Sleep -Seconds 3
        $r = Invoke-Portal @("$base/api/app/packagemanager/state")
    } while ($r.Code -eq 204)
    if ($r.Body -notmatch '"Success"\s*:\s*true') { throw "Install failed (HTTP $($r.Code)): $($r.Body)" }
    Write-Host 'Installed.'
}

$pk = ((Invoke-Portal @("$base/api/app/packagemanager/packages")).Body | ConvertFrom-Json).InstalledPackages |
    Where-Object { $_.PackageFullName -like 'Warzone2100.W10M_*' } | Select-Object -First 1
if (-not $pk) { throw 'The game is not installed on the phone.' }
$full = $pk.PackageFullName

if ($PSBoundParameters.ContainsKey('LaunchArgs')) {
    $q = "knownfolderid=LocalAppData&packagefullname=$full&path=%5C%5CLocalState"
    $real = @($LaunchArgs | Where-Object { $_ })
    if ($real.Count) {
        $tmp = Join-Path $OutDir 'launch-args.txt'
        [IO.File]::WriteAllLines($tmp, $real)
        $r = Invoke-Portal @('-X', 'POST', '-H', "X-CSRF-Token: $(Get-Csrf)", '-F', "launch-args.txt=@$tmp", "$base/api/filesystem/apps/file?$q")
    } else {
        $r = Invoke-Portal @('-X', 'DELETE', '-H', "X-CSRF-Token: $(Get-Csrf)", "$base/api/filesystem/apps/file?$q&filename=launch-args.txt")
    }
    Write-Host "Launch arguments: $($real -join ' ') (HTTP $($r.Code))"
}

if ($Launch) {
    $csrf = Get-Csrf
    # keep a crash dump if it falls over
    Invoke-Portal @('-X', 'POST', '-H', 'Content-Length: 0', '-H', "X-CSRF-Token: $csrf",
        "$base/api/debug/dump/usermode/crashcontrol?packageFullName=$full") | Out-Null
    $r = Invoke-Portal @('-X', 'POST', '-H', 'Content-Length: 0', '-H', "X-CSRF-Token: $csrf",
        "$base/api/taskmanager/app?appid=$(ConvertTo-Base64 $pk.PackageRelativeId)&package=$(ConvertTo-Base64 $full)")
    if ($r.Code -ne 200) { throw "Launch failed (HTTP $($r.Code)): $($r.Body)" }
    Write-Host "Started $full"
}

if ($Log) {
    $q = "knownfolderid=LocalAppData&packagefullname=$full&path=%5C%5CLocalState%5C%5Clogs"
    $last = ((Invoke-Portal @("$base/api/filesystem/apps/files?$q")).Body | ConvertFrom-Json).Items |
        Sort-Object Name | Select-Object -Last 1
    if ($last) {
        $dest = Join-Path $OutDir $last.Name
        & curl.exe -sk --noproxy '*' -b $CookieJar -c $CookieJar -o $dest "$base/api/filesystem/apps/file?$q&filename=$($last.Name)"
        Write-Host "Log: $dest"
    } else { Write-Host 'No log on the phone.' }
}

if ($Dump) {
    $last = ((Invoke-Portal @("$base/api/debug/dump/usermode/dumps")).Body | ConvertFrom-Json).CrashDumps |
        Where-Object { $_.PackageFullName -eq $full } | Select-Object -Last 1
    if ($last) {
        $dest = Join-Path $OutDir $last.FileName
        & curl.exe -sk --noproxy '*' -b $CookieJar -c $CookieJar -o $dest "$base/api/debug/dump/usermode/crashdump?packageFullName=$full&fileName=$($last.FileName)"
        Write-Host "Dump ($($last.FileDate)): $dest"
    } else { Write-Host "No crash dump for $full." }
}
