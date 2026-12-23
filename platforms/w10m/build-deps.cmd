@echo off
rem Builds Warzone 2100's libraries for UWP with vcpkg.
rem   build-deps.cmd arm   (the phone)      build-deps.cmd x64   (this PC)
rem WZ_VCPKG_ROOT defaults to G:\vcpkg-wz, checked out at the "builtin-baseline" of vcpkg.json.
setlocal
set ARCH=%1
if "%ARCH%"=="" set ARCH=arm
rem WZ_VCPKG_ROOT, not VCPKG_ROOT: vcvarsall points VCPKG_ROOT at Visual Studio's own copy.
if "%WZ_VCPKG_ROOT%"=="" set WZ_VCPKG_ROOT=G:\vcpkg-wz
if "%VCPKG_DEFAULT_BINARY_CACHE%"=="" set VCPKG_DEFAULT_BINARY_CACHE=G:\vcpkg-wz-cache
set VCPKG_DISABLE_METRICS=1
if "%VCPKG_DOWNLOADS%"=="" set VCPKG_DOWNLOADS=%WZ_VCPKG_ROOT%\downloads
set SRC=%~dp0..\..
if "%WZ_BUILD%"=="" set WZ_BUILD=%SRC%\build
for /f "usebackq delims=" %%i in (`"%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" -latest -property installationPath`) do set VSDIR=%%i
set VCVARS_ARCH=x64
if /i "%ARCH%"=="arm" set VCVARS_ARCH=x64_arm
call "%VSDIR%\VC\Auxiliary\Build\vcvarsall.bat" %VCVARS_ARCH% uwp 10.0.22621.0 || exit /b 1
set VCPKG_ROOT=%WZ_VCPKG_ROOT%
"%VCPKG_ROOT%\vcpkg.exe" install --triplet=%ARCH%-uwp-wz --host-triplet=x64-windows-release ^
  --overlay-triplets="%~dp0triplets" --overlay-ports="%~dp0ports" --overlay-ports="%SRC%\.ci\vcpkg\overlay-ports" ^
  --x-manifest-root="%SRC%" --x-install-root="%WZ_BUILD%\vcpkg_installed_%ARCH%" ^
  --x-no-default-features --allow-unsupported --clean-buildtrees-after-build
