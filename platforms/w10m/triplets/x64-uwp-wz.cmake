# Windows 10 Mobile / UWP build of Warzone 2100: static libraries, dynamic CRT,
# release only. ANGLE stays a DLL because SDL2 loads libEGL/libGLESv2 by name.
set(VCPKG_TARGET_ARCHITECTURE x64)
set(VCPKG_CRT_LINKAGE dynamic)
set(VCPKG_LIBRARY_LINKAGE static)
set(VCPKG_CMAKE_SYSTEM_NAME WindowsStore)
set(VCPKG_CMAKE_SYSTEM_VERSION 10.0.22621.0)
set(VCPKG_BUILD_TYPE release)
if(PORT STREQUAL "angle")
	set(VCPKG_LIBRARY_LINKAGE dynamic)
endif()