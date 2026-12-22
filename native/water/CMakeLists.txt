cmake_minimum_required(VERSION 3.22)
project(PetriverseWater LANGUAGES CXX)
include(FetchContent)

# Pin both the bindings and the API. The game still targets Godot 4.7.
set(GODOTCPP_API_VERSION "4.7" CACHE STRING "")
set(GODOTCPP_TARGET "template_release" CACHE STRING "")
set(GODOTCPP_BUILD_PROFILE "${CMAKE_CURRENT_SOURCE_DIR}/profile.json" CACHE FILEPATH "")
FetchContent_Declare(godot_cpp
    GIT_REPOSITORY https://github.com/godotengine/godot-cpp.git
    GIT_TAG 7d69bf214ce5f4bd2a75ce9047f606bdd536e679
    GIT_SUBMODULES "")
FetchContent_MakeAvailable(godot_cpp)

add_library(petriverse_water SHARED water.cpp)
target_link_libraries(petriverse_water PRIVATE godot::cpp)
target_compile_features(petriverse_water PRIVATE cxx_std_17)
set_target_properties(petriverse_water PROPERTIES CXX_VISIBILITY_PRESET hidden VISIBILITY_INLINES_HIDDEN ON)
if(MSVC)
    target_compile_options(petriverse_water PRIVATE /fp:precise)
else()
    target_compile_options(petriverse_water PRIVATE -fno-fast-math -ffp-contract=off)
endif()

# Only install a descriptor for the platform that has a matching library.
if(APPLE)
    set(WATER_PLATFORM macos)
elseif(WIN32)
    set(WATER_PLATFORM windows)
elseif(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    set(WATER_PLATFORM linux)
else()
    message(FATAL_ERROR "Unsupported desktop platform. Run the GDScript solver on this system.")
endif()
# The two other desktop presets omit the bundled Mac descriptor on Godot 4.7.
set(WATER_DESCRIPTOR "petriverse_water.gdextension")
if(NOT APPLE)
    set(WATER_DESCRIPTOR "petriverse_water.${WATER_PLATFORM}.gdextension")
endif()
configure_file(water.gdextension.in "${WATER_DESCRIPTOR}" @ONLY)
install(TARGETS petriverse_water LIBRARY DESTINATION . RUNTIME DESTINATION .)
install(FILES "${CMAKE_CURRENT_BINARY_DIR}/${WATER_DESCRIPTOR}" DESTINATION .)
install(FILES "${godot_cpp_SOURCE_DIR}/LICENSE.md" DESTINATION . RENAME godot-cpp-LICENSE.txt)
