<#
Packs a UWP build of Warzone 2100 (made by build.cmd) into a signed .appx.

  package.ps1 [-Arch arm|x64] [-Version 4.7.0.0]

Output: build\Warzone2100_<arch>.appx, with the things it needs to install beside it in
build\Dependencies\<arch>\ (the VCLibs framework package) and build\Warzone2100W10M.cer.

Needs the Windows 10 SDK (makeappx, signtool). The package is signed with a
self-signed certificate kept in platforms\w10m\signing\ (made on first use; not
in git). Keep that file: a package signed with another certificate cannot update
an installed one.
#>
param(
    [ValidateSet('arm', 'x64')] [string]$Arch = 'arm',
    [string]$Version = '4.7.0.0',
    [string]$BuildRoot
)
$ErrorActionPreference = 'Stop'

$here = $PSScriptRoot
$src = (Resolve-Path (Join-Path $here '..\..')).Path
if (-not $BuildRoot) { $BuildRoot = Join-Path $src 'build' }
$build = Join-Path $BuildRoot $Arch
$installed = Join-Path $BuildRoot "vcpkg_installed_$Arch\$Arch-uwp-wz"
$stage = Join-Path $build 'appx'
$appx = Join-Path $BuildRoot "Warzone2100_$Arch.appx"
$publisher = 'CN=Warzone2100W10M'
$signing = Join-Path $here 'signing'
$pfx = Join-Path $signing 'Warzone2100W10M.pfx'
$pfxPassword = 'DevOnly'

$sdkBin = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin" -Directory |
    Where-Object { Test-Path (Join-Path $_.FullName 'x64\makeappx.exe') } |
    Sort-Object Name | Select-Object -Last 1
if (-not $sdkBin) { throw 'Windows 10 SDK (makeappx.exe) not found' }
$sdk = Join-Path $sdkBin.FullName 'x64'
$cmake = 'cmake'
if (-not (Get-Command cmake -ErrorAction SilentlyContinue)) {
    $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    $vs = & $vswhere -latest -property installationPath
    $cmake = Join-Path $vs 'Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe'
}

# 1. the game's own install step (bin\, data\, doc\) ...
$inst = Join-Path $build 'stage'
if (Test-Path $inst) { Remove-Item -Recurse -Force $inst }
& $cmake --install $build --prefix $inst | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'cmake --install failed' }

# 2. ... laid out as a package: the executable and its DLLs at the top, "data" beside them
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
New-Item -ItemType Directory -Force $stage, (Join-Path $stage 'Assets') | Out-Null
Copy-Item (Join-Path $inst 'bin\warzone2100.exe') $stage
# ANGLE: SDL loads these two by name. Microsoft's Windows Store build is used, since current
# ANGLE (the vcpkg port) needs CoreMessaging's DispatcherQueue (Windows 10 16299 and later)
# and so does not load on Windows 10 Mobile.
$angleVersion = '2.1.13'
$angle = Join-Path $BuildRoot "angle-ms\$angleVersion"
$angleArch = @{ arm = 'ARM'; x64 = 'x64' }[$Arch]
if (-not (Test-Path (Join-Path $angle "bin\UAP\$angleArch\libGLESv2.dll"))) {
    New-Item -ItemType Directory -Force $angle | Out-Null
    $zip = Join-Path $angle 'angle.zip'
    Invoke-WebRequest "https://www.nuget.org/api/v2/package/ANGLE.WindowsStore/$angleVersion" -OutFile $zip -UseBasicParsing
    Expand-Archive $zip $angle -Force
}
Copy-Item (Join-Path $angle "bin\UAP\$angleArch\libEGL.dll"), (Join-Path $angle "bin\UAP\$angleArch\libGLESv2.dll") $stage
Move-Item (Join-Path $inst 'data') (Join-Path $stage 'data')
Move-Item (Join-Path $inst 'doc') (Join-Path $stage 'doc')

# 3. logos, drawn from the game's icon
Add-Type -AssemblyName System.Drawing
$icon = [System.Drawing.Image]::FromFile((Join-Path $src 'icons\warzone2100.large.png'))
function New-Logo([string]$name, [int]$w, [int]$h, [double]$fill) {
    $bmp = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.Clear([System.Drawing.Color]::Transparent)
    $side = [int]([Math]::Min($w, $h) * $fill)
    $g.DrawImage($icon, [int](($w - $side) / 2), [int](($h - $side) / 2), $side, $side)
    $g.Dispose()
    $bmp.Save((Join-Path $stage "Assets\$name"), [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}
New-Logo 'StoreLogo.png' 50 50 1.0
New-Logo 'Square44x44Logo.png' 44 44 1.0
New-Logo 'Square44x44Logo.scale-200.png' 88 88 1.0
New-Logo 'Square150x150Logo.png' 150 150 0.7
New-Logo 'Square150x150Logo.scale-200.png' 300 300 0.7
New-Logo 'Wide310x150Logo.png' 310 150 0.8
New-Logo 'SplashScreen.png' 620 300 0.8
New-Logo 'SplashScreen.scale-200.png' 1240 600 0.8
$icon.Dispose()

# 4. manifest
$manifest = Get-Content (Join-Path $here 'AppxManifest.xml.in') -Raw
$manifest = $manifest.Replace('@PUBLISHER@', $publisher).Replace('@VERSION@', $Version).Replace('@ARCH@', $Arch)
[IO.File]::WriteAllText((Join-Path $stage 'AppxManifest.xml'), $manifest, (New-Object System.Text.UTF8Encoding($false)))

# 5. certificate
if (-not (Test-Path $pfx)) {
    New-Item -ItemType Directory -Force $signing | Out-Null
    $cert = New-SelfSignedCertificate -Type Custom -Subject $publisher -KeyUsage DigitalSignature `
        -FriendlyName 'Warzone 2100 W10M (dev)' -CertStoreLocation 'Cert:\CurrentUser\My' `
        -NotAfter (Get-Date).AddYears(10) `
        -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}')
    Export-PfxCertificate -Cert $cert -FilePath $pfx -Password (ConvertTo-SecureString $pfxPassword -AsPlainText -Force) | Out-Null
    Export-Certificate -Cert $cert -FilePath (Join-Path $signing 'Warzone2100W10M.cer') | Out-Null
    Remove-Item "Cert:\CurrentUser\My\$($cert.Thumbprint)"
}
Copy-Item (Join-Path $signing 'Warzone2100W10M.cer') $BuildRoot

# 6. pack and sign
if (Test-Path $appx) { Remove-Item $appx }
& "$sdk\makeappx.exe" pack /o /d $stage /p $appx | Select-Object -Last 1
if ($LASTEXITCODE -ne 0) { throw 'makeappx failed' }
& "$sdk\signtool.exe" sign /fd SHA256 /f $pfx /p $pfxPassword $appx | Select-Object -Last 1
if ($LASTEXITCODE -ne 0) { throw 'signtool failed' }

# 7. the framework package it depends on
$vclibs = "${env:ProgramFiles(x86)}\Microsoft SDKs\Windows Kits\10\ExtensionSDKs\Microsoft.VCLibs\14.0\Appx\Retail\$Arch\Microsoft.VCLibs.$Arch.14.00.appx"
$deps = Join-Path $BuildRoot "Dependencies\$Arch"
New-Item -ItemType Directory -Force $deps | Out-Null
if (Test-Path $vclibs) { Copy-Item $vclibs $deps } else { Write-Warning "VCLibs package not found: $vclibs" }

Get-Item $appx | ForEach-Object { '{0}  ({1:N0} MB)' -f $_.FullName, ($_.Length / 1MB) }
