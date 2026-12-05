# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Sinter contributors
#
# Android NDK CMake toolchain for the Sinter std library and generated projects.
#
# This is a thin wrapper around the NDK's own toolchain file.  It exists so a
# Sinter project can be configured with one stable path and so the Android link
# policy is explicit:
#
#   * libc / liblog / libandroid / libm / libdl stay dynamic (bionic .so),
#   * mbedTLS and LZ4 are archives (.a) selected with -Wl,-Bstatic,
#   * `-static` is rejected; Android apps are always PIE against bionic.
#
# Usage:
#   cmake -S . -B build-android -G Ninja \
#     -DCMAKE_TOOLCHAIN_FILE=tools/android/android.toolchain.cmake \
#     -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-24
#
# Optional static third-party archives:
#   -DSINTER_ANDROID_MBEDTLS_DIR=/path/to/abi/lib   (libmbedtls.a, ...)
#   -DSINTER_ANDROID_LZ4_DIR=/path/to/abi/lib       (liblz4.a)

cmake_minimum_required(VERSION 3.20)

if(NOT ANDROID_NDK)
    if(DEFINED ENV{ANDROID_NDK_HOME} AND NOT "$ENV{ANDROID_NDK_HOME}" STREQUAL "")
        set(ANDROID_NDK "$ENV{ANDROID_NDK_HOME}")
    elseif(DEFINED ENV{ANDROID_NDK_ROOT} AND NOT "$ENV{ANDROID_NDK_ROOT}" STREQUAL "")
        set(ANDROID_NDK "$ENV{ANDROID_NDK_ROOT}")
    elseif(EXISTS "$ENV{HOME}/Android/Sdk/ndk")
        file(GLOB _sinter_ndks LIST_DIRECTORIES true "$ENV{HOME}/Android/Sdk/ndk/*")
        list(SORT _sinter_ndks)
        list(REVERSE _sinter_ndks)
        if(_sinter_ndks)
            list(GET _sinter_ndks 0 ANDROID_NDK)
        endif()
    endif()
endif()

set(ANDROID_NDK "${ANDROID_NDK}" CACHE PATH "Android NDK root")
if(NOT ANDROID_NDK OR NOT EXISTS "${ANDROID_NDK}/build/cmake/android.toolchain.cmake")
    message(FATAL_ERROR
        "Android NDK not found. Set ANDROID_NDK_HOME or pass -DANDROID_NDK=<ndk>. "
        "Known layout: $HOME/Android/Sdk/ndk/<version> "
        "(28.0.13004108, 28.2.13676358, 30.0.14904198).")
endif()

if(NOT ANDROID_ABI)
    set(ANDROID_ABI "arm64-v8a" CACHE STRING "Target ABI" FORCE)
endif()
if(NOT ANDROID_PLATFORM)
    # API 24 is the Sinter default: it is the first NDK level with a complete
    # bionic sysroot for all four ABIs used here.
    set(ANDROID_PLATFORM "android-24" CACHE STRING "Minimum API level" FORCE)
endif()
set(ANDROID_STL "c++_static" CACHE STRING "C++ STL (never c++_shared)")
set(ANDROID_USE_LEGACY_TOOLCHAIN_FILE OFF CACHE BOOL "")

include("${ANDROID_NDK}/build/cmake/android.toolchain.cmake")

# --- Link policy -----------------------------------------------------------
# Reject `-static` early: static bionic binaries cannot be installed by an APK
# and are not supported by the NDK.  `-Wl,-Bstatic` for individual archives is
# fine and is what the third-party block below uses.
set(_sinter_bad_static OFF)
foreach(_flags "${CMAKE_EXE_LINKER_FLAGS}" "${CMAKE_SHARED_LINKER_FLAGS}"
               "${CMAKE_C_FLAGS}" "${CMAKE_CXX_FLAGS}")
    if(_flags MATCHES "(^|[ ;])-static([ ;]|$)")
        set(_sinter_bad_static ON)
    endif()
endforeach()
if(_sinter_bad_static)
    message(FATAL_ERROR
        "Android toolchain refuses '-static'. Use libc/liblog/libandroid/libm/libdl "
        "as shared bionic libraries and link third-party code with "
        "-Wl,-Bstatic <archive> -Wl,-Bdynamic.")
endif()

# --- Vendored prebuilts ----------------------------------------------------
# tools/android/prebuilt/<abi>/{lib,include} is produced by
# tools/android/build_prebuilt.sh.  It is the default source of the static
# mbedTLS/LZ4 archives, so a project only needs the toolchain path.  Explicit
# -DSINTER_ANDROID_MBEDTLS_DIR / -DSINTER_ANDROID_LZ4_DIR still win.
if(NOT SINTER_ANDROID_PREBUILT_DIR)
    set(SINTER_ANDROID_PREBUILT_DIR "${CMAKE_CURRENT_LIST_DIR}/prebuilt"
        CACHE PATH "Sinter Android prebuilt archives (per-ABI lib/include)")
endif()

set(_sinter_abi_prebuilt "${SINTER_ANDROID_PREBUILT_DIR}/${ANDROID_ABI}")
if(NOT SINTER_ANDROID_MBEDTLS_DIR AND EXISTS "${_sinter_abi_prebuilt}/lib/libmbedtls.a")
    set(SINTER_ANDROID_MBEDTLS_DIR "${_sinter_abi_prebuilt}/lib")
endif()
if(NOT SINTER_ANDROID_LZ4_DIR AND EXISTS "${_sinter_abi_prebuilt}/lib/liblz4.a")
    set(SINTER_ANDROID_LZ4_DIR "${_sinter_abi_prebuilt}/lib")
endif()

set(_sinter_static_libs "")
set(_sinter_static_dirs "")
set(_sinter_include_dirs "")

if(SINTER_ANDROID_MBEDTLS_DIR)
    foreach(_lib mbedtls mbedx509 mbedcrypto)
        if(EXISTS "${SINTER_ANDROID_MBEDTLS_DIR}/lib${_lib}.a")
            list(APPEND _sinter_static_libs "${SINTER_ANDROID_MBEDTLS_DIR}/lib${_lib}.a")
        else()
            message(FATAL_ERROR
                "SINTER_ANDROID_MBEDTLS_DIR=${SINTER_ANDROID_MBEDTLS_DIR} has no lib${_lib}.a. "
                "mbedTLS must be built as a static archive for this ABI.")
        endif()
    endforeach()
    list(APPEND _sinter_static_dirs "${SINTER_ANDROID_MBEDTLS_DIR}")
    if(NOT SINTER_ANDROID_MBEDTLS_INCLUDE)
        get_filename_component(_sinter_mbedtls_parent "${SINTER_ANDROID_MBEDTLS_DIR}" DIRECTORY)
        if(EXISTS "${_sinter_mbedtls_parent}/include/mbedtls/pk.h")
            set(SINTER_ANDROID_MBEDTLS_INCLUDE "${_sinter_mbedtls_parent}/include")
        endif()
    endif()
    if(SINTER_ANDROID_MBEDTLS_INCLUDE AND EXISTS "${SINTER_ANDROID_MBEDTLS_INCLUDE}/mbedtls/pk.h")
        list(APPEND _sinter_include_dirs "${SINTER_ANDROID_MBEDTLS_INCLUDE}")
    endif()
endif()

if(SINTER_ANDROID_LZ4_DIR)
    if(EXISTS "${SINTER_ANDROID_LZ4_DIR}/liblz4.a")
        list(APPEND _sinter_static_libs "${SINTER_ANDROID_LZ4_DIR}/liblz4.a")
        list(APPEND _sinter_static_dirs "${SINTER_ANDROID_LZ4_DIR}")
    else()
        message(FATAL_ERROR
            "SINTER_ANDROID_LZ4_DIR=${SINTER_ANDROID_LZ4_DIR} has no liblz4.a. "
            "LZ4 must be built as a static archive for this ABI.")
    endif()
    if(NOT SINTER_ANDROID_LZ4_INCLUDE)
        get_filename_component(_sinter_lz4_parent "${SINTER_ANDROID_LZ4_DIR}" DIRECTORY)
        if(EXISTS "${_sinter_lz4_parent}/include/lz4.h")
            set(SINTER_ANDROID_LZ4_INCLUDE "${_sinter_lz4_parent}/include")
        endif()
    endif()
    if(SINTER_ANDROID_LZ4_INCLUDE AND EXISTS "${SINTER_ANDROID_LZ4_INCLUDE}/lz4.h")
        list(APPEND _sinter_include_dirs "${SINTER_ANDROID_LZ4_INCLUDE}")
    endif()
endif()

# Include search paths are placed in CMAKE_C_FLAGS, which CMake emits before
# the target's own -I entries.  The prebuilt headers therefore win over a host
# /usr/include/mbedtls3 that the Sinter frontend may have recorded while
# running on the build host.  Link search paths live in the linker flags, which
# CMake also emits before the target's -L entries, so the prebuilt archives win
# over /usr/lib/mbedtls3.  A toolchain file can be processed more than once;
# every append is guarded to keep the final command line free of duplicates.
foreach(_inc ${_sinter_include_dirs})
    string(FIND "${CMAKE_C_FLAGS}" " -I${_inc}" _sinter_have_inc)
    if(_sinter_have_inc EQUAL -1)
        string(APPEND CMAKE_C_FLAGS " -I${_inc}")
        string(APPEND CMAKE_CXX_FLAGS " -I${_inc}")
    endif()
endforeach()
if(SINTER_ANDROID_LZ4_DIR)
    # lz4.sinter gates its embed-C body on this macro.  The frontend only adds
    # it when it finds a host liblz4.a, which an Android build may not have.
    string(FIND "${CMAKE_C_FLAGS}" "SINTER_LZ4_STATIC=1" _sinter_have_lz4def)
    if(_sinter_have_lz4def EQUAL -1)
        string(APPEND CMAKE_C_FLAGS " -DSINTER_LZ4_STATIC=1")
        string(APPEND CMAKE_CXX_FLAGS " -DSINTER_LZ4_STATIC=1")
    endif()
endif()
foreach(_dir ${_sinter_static_dirs})
    string(FIND "${CMAKE_EXE_LINKER_FLAGS}" " -L${_dir}" _sinter_have_ld)
    if(_sinter_have_ld EQUAL -1)
        string(APPEND CMAKE_EXE_LINKER_FLAGS " -L${_dir}")
        string(APPEND CMAKE_SHARED_LINKER_FLAGS " -L${_dir}")
    endif()
endforeach()

# Third-party archives go first, each explicitly in a -Bstatic window, then
# bionic is selected again.  System libraries are never named in the static
# window, so no Android .so can be picked up as a static archive by accident.
if(_sinter_static_libs)
    string(REPLACE ";" " " _sinter_archive_flags "${_sinter_static_libs}")
    string(JOIN " " _sinter_bstatic -Wl,-Bstatic ${_sinter_archive_flags} -Wl,-Bdynamic)
    set(CMAKE_C_STANDARD_LIBRARIES "${_sinter_bstatic} ${CMAKE_C_STANDARD_LIBRARIES}"
        CACHE STRING "" FORCE)
    set(CMAKE_CXX_STANDARD_LIBRARIES "${_sinter_bstatic} ${CMAKE_CXX_STANDARD_LIBRARIES}"
        CACHE STRING "" FORCE)
    message(STATUS "Sinter Android: static third-party archives: ${_sinter_archive_flags}")
else()
    message(STATUS "Sinter Android: no static mbedTLS/LZ4 dirs configured")
endif()

message(STATUS "Sinter Android: NDK=${ANDROID_NDK} ABI=${ANDROID_ABI} platform=${ANDROID_PLATFORM} prebuilt=${SINTER_ANDROID_PREBUILT_DIR}")
