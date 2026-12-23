vcpkg_minimum_required(VERSION 2022-10-12) # for ${VERSION}
vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO icculus/physfs
    REF "release-${VERSION}"
    SHA512 e0d84d6ac6bd8f0973149a5add54ed5ed890b5fabb4592ba61b59a3b3e01c05e05f1754f18d7a1c8d72e68777a23cda0c50dc0512cf57a8310a950bf908f54b1
)

string(COMPARE EQUAL "${VCPKG_LIBRARY_LINKAGE}" "static" PHYSFS_STATIC)
string(COMPARE EQUAL "${VCPKG_LIBRARY_LINKAGE}" "dynamic" PHYSFS_SHARED)

set(generator_param "")
# physfs_platform_winrt.cpp is C++/CX. vcpkg's UWP flags compile everything
# with /ZW:nostdlib, which leaves the Windows metadata out; plain /ZW finds
# it through LIBPATH, as a Visual Studio project would.
if(VCPKG_TARGET_IS_UWP)
    vcpkg_replace_string("${SOURCE_PATH}/CMakeLists.txt"
        "list(APPEND PHYSFS_CPP_SRCS src/physfs_platform_winrt.cpp)"
        [[list(APPEND PHYSFS_CPP_SRCS src/physfs_platform_winrt.cpp)
    if(NOT CMAKE_GENERATOR MATCHES "Visual Studio")
        set_source_files_properties(src/physfs_platform_winrt.cpp PROPERTIES COMPILE_OPTIONS "/ZW")
    endif()]])
endif()
# Warzone 2100 UWP: built with Ninja like everything else. The Visual Studio
# generator wants the UWP C++ workload installed; the compiler and libraries
# that come with the plain C++ tools are enough for PhysFS.

vcpkg_cmake_configure(
    SOURCE_PATH "${SOURCE_PATH}"
    ${generator_param}
    OPTIONS
        -DPHYSFS_BUILD_STATIC=${PHYSFS_STATIC}
        -DPHYSFS_BUILD_SHARED=${PHYSFS_SHARED}
        -DPHYSFS_BUILD_TEST=OFF
        -DPHYSFS_BUILD_DOCS=OFF
)

vcpkg_cmake_install()
vcpkg_copy_pdbs()

vcpkg_cmake_config_fixup(CONFIG_PATH lib/cmake/PhysFS)
vcpkg_fixup_pkgconfig()

if(PHYSFS_STATIC)
    vcpkg_replace_string("${CURRENT_PACKAGES_DIR}/include/physfs.h" "defined(PHYSFS_STATIC)" "1")
else()
    vcpkg_replace_string("${CURRENT_PACKAGES_DIR}/include/physfs.h" "dllexport" "dllimport")
endif()

file(REMOVE_RECURSE "${CURRENT_PACKAGES_DIR}/debug/include")

file(INSTALL "${CMAKE_CURRENT_LIST_DIR}/vcpkg-cmake-wrapper.cmake" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")
file(INSTALL "${CMAKE_CURRENT_LIST_DIR}/usage" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")
file(INSTALL "${SOURCE_PATH}/LICENSE.txt" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}" RENAME copyright)
