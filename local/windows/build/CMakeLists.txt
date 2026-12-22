# Windows build of the server (MSVC + vcpkg, triplet x64-windows-static).
# build-server.ps1 passes a patched copy of the sources in TFS_ROOT.
cmake_minimum_required(VERSION 3.16)
project(tfs_windows LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")

set(TFS_ROOT "${CMAKE_CURRENT_LIST_DIR}/../../.." CACHE PATH "Tree with src/ and windows.patch applied")

find_package(Boost CONFIG REQUIRED COMPONENTS filesystem)
find_package(pugixml CONFIG REQUIRED)
find_package(unofficial-libmariadb CONFIG REQUIRED)
find_path(LUAJIT_INCLUDE_DIR lua.hpp PATH_SUFFIXES luajit REQUIRED)
find_library(LUAJIT_LIBRARY NAMES lua51 luajit REQUIRED)
find_path(GMP_INCLUDE_DIR gmp.h REQUIRED)
find_library(GMP_LIBRARY NAMES gmp libgmp REQUIRED)
find_path(MYSQL_INCLUDE_DIR mysql.h PATH_SUFFIXES mysql mariadb REQUIRED)

include(${TFS_ROOT}/src/CMakeLists.txt)
list(REMOVE_ITEM tfs_SRC "${TFS_ROOT}/src/otserv.cpp")
add_executable(tfs ${tfs_SRC} ${TFS_ROOT}/src/otserv.cpp)

target_include_directories(tfs PRIVATE ${TFS_ROOT}/src ${LUAJIT_INCLUDE_DIR} ${GMP_INCLUDE_DIR} ${MYSQL_INCLUDE_DIR})
target_compile_definitions(tfs PRIVATE _WIN32_WINNT=0x0A00 NOMINMAX WIN32_LEAN_AND_MEAN BOOST_ALL_NO_LIB _CRT_SECURE_NO_WARNINGS _HAS_AUTO_PTR_ETC=1)
target_compile_options(tfs PRIVATE /FI${CMAKE_CURRENT_LIST_DIR}/asio_compat.h /bigobj /MP /utf-8 /W1 /EHsc)
target_link_libraries(tfs PRIVATE
	Boost::filesystem Boost::headers
	pugixml::pugixml
	unofficial::libmariadb
	${LUAJIT_LIBRARY} ${GMP_LIBRARY}
	ws2_32 mswsock)
