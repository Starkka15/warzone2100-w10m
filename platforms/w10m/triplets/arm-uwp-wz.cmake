# Windows 10 Mobile / UWP build of Warzone 2100: static libraries, dynamic CRT,
# release only. ANGLE stays a DLL because SDL2 loads libEGL/libGLESv2 by name.
set(VCPKG_TARGET_ARCHITECTURE arm)
set(VCPKG_CRT_LINKAGE dynamic)
set(VCPKG_LIBRARY_LINKAGE static)
set(VCPKG_CMAKE_SYSTEM_NAME WindowsStore)
set(VCPKG_CMAKE_SYSTEM_VERSION 10.0.22621.0)
set(VCPKG_BUILD_TYPE release)
if(PORT STREQUAL "angle")
	set(VCPKG_LIBRARY_LINKAGE dynamic)
endif()
# vcpkg sets Visual Studio up with the newest Windows SDK, and 10.0.26100 has
# no 32-bit ARM import libraries. build-deps.cmd runs vcpkg from an environment
# set up for 10.0.22621 (the last SDK that has them); these variables carry its
# paths into each build, where they are searched after vcpkg's own.
set(VCPKG_ENV_PASSTHROUGH PATH INCLUDE LIB LIBPATH)