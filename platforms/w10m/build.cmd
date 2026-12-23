@echo off
rem Configures and builds Warzone 2100 for UWP.
rem   build.cmd arm [cmake --build options]   (the phone)      build.cmd x64 [...]   (this PC)
rem Run build-deps.cmd for the same architecture first.
setlocal
set ARCH=%1
if "%ARCH%"=="" set ARCH=arm
rem WZ_VCPKG_ROOT, not VCPKG_ROOT: vcvarsall points VCPKG_ROOT at Visual Studio's own copy.
if "%WZ_VCPKG_ROOT%"=="" set WZ_VCPKG_ROOT=G:\vcpkg-wz
set SRC=%~dp0..\..
if "%WZ_BUILD%"=="" set WZ_BUILD=%SRC%\build
for /f "usebackq delims=" %%i in (`"%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" -latest -property installationPath`) do set VSDIR=%%i
set VCVARS_ARCH=x64
if /i "%ARCH%"=="arm" set VCVARS_ARCH=x64_arm
rem 10.0.22621 is the last Windows SDK with 32-bit ARM libraries.
call "%VSDIR%\VC\Auxiliary\Build\vcvarsall.bat" %VCVARS_ARCH% uwp 10.0.22621.0 || exit /b 1
set VCPKG_ROOT=%WZ_VCPKG_ROOT%
set OUT=%WZ_BUILD%\%ARCH%
rem The two submodules that need changes for UWP get them as patches (skipped when already applied).
for %%p in (GameNetworkingSockets launchinfo) do (
  git -C "%SRC%\3rdparty\%%p" apply --reverse --check "%~dp0patches\%%p.patch" >nul 2>&1 || git -C "%SRC%\3rdparty\%%p" apply "%~dp0patches\%%p.patch" || exit /b 1
)
if not exist "%OUT%\build.ninja" (
  cmake -G Ninja -S "%SRC%" -B "%OUT%" ^
    -DCMAKE_BUILD_TYPE=RelWithDebInfo ^
    -DCMAKE_SYSTEM_NAME=WindowsStore -DCMAKE_SYSTEM_VERSION=10.0.22621.0 ^
    -DCMAKE_TOOLCHAIN_FILE="%VCPKG_ROOT%\scripts\buildsystems\vcpkg.cmake" ^
    -DVCPKG_CHAINLOAD_TOOLCHAIN_FILE="%VCPKG_ROOT%\scripts\toolchains\uwp.cmake" ^
    -DVCPKG_TARGET_ARCHITECTURE=%ARCH% -DVCPKG_CRT_LINKAGE=dynamic -DVCPKG_SET_CHARSET_FLAG=ON ^
    -DVCPKG_MSVC_CXX_WINRT_EXTENSIONS=OFF ^
    -DVCPKG_TARGET_TRIPLET=%ARCH%-uwp-wz -DVCPKG_HOST_TRIPLET=x64-windows-release ^
    -DVCPKG_OVERLAY_TRIPLETS="%~dp0triplets" ^
    -DVCPKG_INSTALLED_DIR="%WZ_BUILD%\vcpkg_installed_%ARCH%" -DVCPKG_MANIFEST_INSTALL=OFF ^
    -DProtobuf_USE_STATIC_LIBS=ON ^
    -DWZ_ENABLE_BACKEND_VULKAN=OFF -DENABLE_NLS=OFF -DENABLE_DOCS=OFF -DENABLE_DISCORD=OFF ^
    -DWZ_ENABLE_WARNINGS_AS_ERRORS=OFF || exit /b 1
)
rem anything after the architecture goes to "cmake --build" (for example: --target warzone2100)
cmake --build "%OUT%" %2 %3 %4 %5 %6 %7 %8 %9
