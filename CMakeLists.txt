cmake_minimum_required(VERSION 3.24)
project(iiXml VERSION 0.1.2 LANGUAGES CXX)
include(./cmake/ModuleImports.cmake)
option(BUILD_SHARED_LIBS "Build native XML components as shared libraries" ON)
if(EMSCRIPTEN AND BUILD_SHARED_LIBS)
    set_property(GLOBAL PROPERTY TARGET_SUPPORTS_SHARED_LIBS TRUE)
endif()

if(PROJECT_IS_TOP_LEVEL AND CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
    set(_sdk_home "$ENV{HOME}")
    if(_sdk_home STREQUAL "")
        set(_sdk_home "$ENV{USERPROFILE}")
    endif()
    set(CMAKE_INSTALL_PREFIX "${_sdk_home}/.local/SDK/iiXml" CACHE PATH
        "Installation prefix for iiXml." FORCE)
    unset(_sdk_home)
endif()
include(CTest)
include(GNUInstallDirs)
include(CMakePackageConfigHelpers)
find_package(LibXml2 2.9 REQUIRED)
# Source-preserving markup is independent of libxml and document modules.
file(GLOB _markup_public_headers CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/src/Markup/*.h")
foreach(_header IN LISTS _markup_public_headers)
    get_filename_component(_name "${_header}" NAME)
    file(GENERATE OUTPUT "${CMAKE_CURRENT_BINARY_DIR}/include/iiXml/Markup/${_name}"
        CONTENT "#pragma once\n#include \"${_header}\"\n")
endforeach()
foreach(_native_header Xml.h Matrix.h MatrixXml.h MatrixC.h)
    file(GENERATE OUTPUT "${CMAKE_CURRENT_BINARY_DIR}/include/iiXml/${_native_header}"
        CONTENT "#pragma once\n#include \"${CMAKE_CURRENT_SOURCE_DIR}/src/${_native_header}\"\n")
endforeach()
add_library(iiXmlMarkup
    src/Markup/Diagnostics.cpp src/Markup/InlineProperties.cpp
    src/Markup/OpenTag.cpp src/Markup/Doctype.cpp
    src/Markup/TagParser.cpp src/Markup/GetTagInfo.cpp
    src/Markup/DivideBlock.cpp src/Markup/BlockRangeTracker.cpp)
add_library(iiXml::Markup ALIAS iiXmlMarkup)
set_target_properties(iiXmlMarkup PROPERTIES EXPORT_NAME Markup CXX_EXTENSIONS OFF POSITION_INDEPENDENT_CODE ON WINDOWS_EXPORT_ALL_SYMBOLS ON)
target_compile_features(iiXmlMarkup PUBLIC cxx_std_23)
target_include_directories(iiXmlMarkup PUBLIC $<BUILD_INTERFACE:${CMAKE_CURRENT_BINARY_DIR}/include>
    $<INSTALL_INTERFACE:${CMAKE_INSTALL_INCLUDEDIR}>)
add_library(iiXml src/Xml.cpp src/Matrix.cpp src/MatrixXml.cpp
    src/MatrixArithmetic.cpp src/MatrixAlgebra.cpp)
add_library(iiXml::iiXml ALIAS iiXml)
set_target_properties(iiXml PROPERTIES EXPORT_NAME iiXml CXX_EXTENSIONS OFF POSITION_INDEPENDENT_CODE ON WINDOWS_EXPORT_ALL_SYMBOLS ON)
target_compile_features(iiXml PUBLIC cxx_std_23)
target_include_directories(iiXml PUBLIC $<BUILD_INTERFACE:${CMAKE_CURRENT_BINARY_DIR}/include>
    $<INSTALL_INTERFACE:${CMAKE_INSTALL_INCLUDEDIR}>)
target_link_libraries(iiXml PRIVATE LibXml2::LibXml2)
foreach(_target IN ITEMS iiXmlMarkup iiXml)
    if(BUILD_SHARED_LIBS)
        if(CMAKE_SYSTEM_NAME STREQUAL "iOS")
            set_target_properties(${_target} PROPERTIES FRAMEWORK TRUE FRAMEWORK_VERSION A
                MACOSX_FRAMEWORK_IDENTIFIER "com.iisacc.${_target}")
        elseif(APPLE)
            set_property(TARGET ${_target} APPEND PROPERTY INSTALL_RPATH "@loader_path")
        elseif(UNIX AND NOT EMSCRIPTEN)
            set_property(TARGET ${_target} APPEND PROPERTY INSTALL_RPATH "$ORIGIN")
        endif()
        if(EMSCRIPTEN)
            target_compile_options(${_target} PRIVATE -fPIC -sSIDE_MODULE=1)
            target_link_options(${_target} PRIVATE -sSIDE_MODULE=1)
        endif()
    endif()
endforeach()
set(_matrix_python_default ON)
if(EMSCRIPTEN OR CMAKE_SYSTEM_NAME STREQUAL "iOS")
    set(_matrix_python_default OFF)
endif()
option(IIXML_BUILD_MATRIX_PYTHON "Build the matrix C bridge and Python module" ${_matrix_python_default})
if(IIXML_BUILD_MATRIX_PYTHON)
    add_library(iiXmlMatrixC SHARED src/MatrixC.cpp src/MatrixC.h)
    add_library(iiXml::MatrixC ALIAS iiXmlMatrixC)
    set_target_properties(iiXmlMatrixC PROPERTIES EXPORT_NAME MatrixC)
    target_compile_definitions(iiXmlMatrixC PRIVATE IIXML_MATRIX_C_BUILD)
    target_include_directories(iiXmlMatrixC PUBLIC $<BUILD_INTERFACE:${CMAKE_CURRENT_BINARY_DIR}/include>
        $<INSTALL_INTERFACE:${CMAKE_INSTALL_INCLUDEDIR}>)
    target_link_libraries(iiXmlMatrixC PRIVATE iiXml::iiXml)
    if(APPLE)
        set_property(TARGET iiXmlMatrixC APPEND PROPERTY INSTALL_RPATH "@loader_path")
    elseif(UNIX)
        set_property(TARGET iiXmlMatrixC APPEND PROPERTY INSTALL_RPATH "$ORIGIN")
    endif()
endif()
if(BUILD_TESTING)
    add_test(NAME iiXml.Native.SourceLayout COMMAND ${CMAKE_COMMAND}
        "-DSOURCE_ROOT=${CMAKE_CURRENT_SOURCE_DIR}" -P "${CMAKE_CURRENT_SOURCE_DIR}/Test/source_layout.cmake")
    add_executable(iiXmlMarkupContracts Test/markup_contract_test.cpp)
    target_link_libraries(iiXmlMarkupContracts PRIVATE iiXml::Markup)
    if(MSVC)
        target_compile_options(iiXmlMarkupContracts PRIVATE /utf-8)
    endif()
    add_test(NAME iiXml.Markup.Contracts COMMAND iiXmlMarkupContracts)
    add_executable(iiXmlContracts Test/native_test.cpp)
    target_link_libraries(iiXmlContracts PRIVATE iiXml::iiXml)
    add_test(NAME iiXml.Native.Contracts COMMAND iiXmlContracts)
    if(BUILD_SHARED_LIBS AND NOT CMAKE_CROSSCOMPILING)
        foreach(_component IN ITEMS iiXmlMarkup iiXml)
            add_test(NAME "iiXml.shared_type.${_component}" COMMAND "${CMAKE_COMMAND}"
                "-DTARGET_TYPE=$<TARGET_PROPERTY:${_component},TYPE>"
                -P "${CMAKE_CURRENT_SOURCE_DIR}/Test/shared_target_type.cmake")
            add_test(NAME "iiXml.shared_link.${_component}" COMMAND "${CMAKE_COMMAND}"
                "-DIMAGE=$<TARGET_FILE:${_component}Contracts>"
                "-DEXPECTED=$<TARGET_FILE:${_component}>"
                -P "${CMAKE_CURRENT_SOURCE_DIR}/Test/shared_link.cmake")
        endforeach()
    endif()
    add_executable(iiXmlMatrixContracts Test/matrix_test.cpp)
    target_link_libraries(iiXmlMatrixContracts PRIVATE iiXml::iiXml)
    add_test(NAME iiXml.Native.Matrix COMMAND iiXmlMatrixContracts)
    if(IIXML_BUILD_MATRIX_PYTHON)
        add_executable(iiXmlMatrixCContracts Test/matrix_c_test.cpp)
        target_link_libraries(iiXmlMatrixCContracts PRIVATE iiXml::MatrixC)
        add_test(NAME iiXml.Native.MatrixC COMMAND iiXmlMatrixCContracts)
    endif()
    find_package(Python3 COMPONENTS Interpreter QUIET)
    if(IIXML_BUILD_MATRIX_PYTHON AND Python3_Interpreter_FOUND)
        add_test(NAME iiXml.Native.MatrixPython COMMAND ${CMAKE_COMMAND} -E env
            "IIXML_MATRIX_LIBRARY=$<TARGET_FILE:iiXmlMatrixC>"
            "PYTHONPATH=${CMAKE_CURRENT_SOURCE_DIR}/src/Python"
            "${Python3_EXECUTABLE}" -B "${CMAKE_CURRENT_SOURCE_DIR}/Test/matrix_python_test.py")
        if(NOT IS_ABSOLUTE "${CMAKE_INSTALL_LIBDIR}" AND NOT IS_ABSOLUTE "${CMAKE_INSTALL_INCLUDEDIR}"
                AND NOT IS_ABSOLUTE "${CMAKE_INSTALL_DATADIR}" AND NOT IS_ABSOLUTE "${CMAKE_INSTALL_BINDIR}")
            add_test(NAME iiXml.Native.MatrixInstalled COMMAND ${CMAKE_COMMAND}
                "-DIIXML_SOURCE=${CMAKE_CURRENT_SOURCE_DIR}"
                "-DIIXML_BINARY=${CMAKE_BINARY_DIR}"
                "-DIIXML_PYTHON=${Python3_EXECUTABLE}"
                "-DIIXML_LIBDIR=${CMAKE_INSTALL_LIBDIR}"
                "-DIIXML_INCLUDEDIR=${CMAKE_INSTALL_INCLUDEDIR}"
                "-DIIXML_DATADIR=${CMAKE_INSTALL_DATADIR}"
                -P "${CMAKE_CURRENT_SOURCE_DIR}/Test/matrix_install_test.cmake")
            set_tests_properties(iiXml.Native.MatrixInstalled PROPERTIES RUN_SERIAL TRUE)
        endif()
    endif()
endif()
install(TARGETS iiXmlMarkup EXPORT iiXmlTargets
    ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR} LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR} FRAMEWORK DESTINATION ${CMAKE_INSTALL_LIBDIR})
install(DIRECTORY src/Markup/ DESTINATION ${CMAKE_INSTALL_INCLUDEDIR}/iiXml/Markup FILES_MATCHING PATTERN "*.h")
install(TARGETS iiXml EXPORT iiXmlTargets
    ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR} LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR} FRAMEWORK DESTINATION ${CMAKE_INSTALL_LIBDIR})
install(FILES src/Xml.h src/Matrix.h src/MatrixXml.h DESTINATION ${CMAKE_INSTALL_INCLUDEDIR}/iiXml)
if(IIXML_BUILD_MATRIX_PYTHON)
    install(TARGETS iiXmlMatrixC EXPORT iiXmlTargets
        LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
        RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
        ARCHIVE DESTINATION ${CMAKE_INSTALL_LIBDIR})
    install(FILES src/MatrixC.h DESTINATION ${CMAKE_INSTALL_INCLUDEDIR}/iiXml)
    install(FILES src/Python/iixml_matrix.py DESTINATION ${CMAKE_INSTALL_LIBDIR}/iiXml/python)
endif()
export(EXPORT iiXmlTargets NAMESPACE iiXml::)
install(EXPORT iiXmlTargets NAMESPACE iiXml:: DESTINATION ${CMAKE_INSTALL_LIBDIR}/cmake/iiXml)
set(IIXML_MATRIX_PYTHON_DIR "${CMAKE_INSTALL_LIBDIR}/iiXml/python")
configure_package_config_file(cmake/iiXmlConfig.cmake.in "${CMAKE_CURRENT_BINARY_DIR}/iiXmlConfig.cmake"
    INSTALL_DESTINATION ${CMAKE_INSTALL_LIBDIR}/cmake/iiXml PATH_VARS IIXML_MATRIX_PYTHON_DIR)
write_basic_package_version_file("${CMAKE_CURRENT_BINARY_DIR}/iiXmlConfigVersion.cmake"
    VERSION ${PROJECT_VERSION} COMPATIBILITY SameMajorVersion)
install(FILES "${CMAKE_CURRENT_BINARY_DIR}/iiXmlConfig.cmake" "${CMAKE_CURRENT_BINARY_DIR}/iiXmlConfigVersion.cmake"
    DESTINATION ${CMAKE_INSTALL_LIBDIR}/cmake/iiXml)
install(FILES docs/native.md docs/Markup.md docs/Matrix.md DESTINATION ${CMAKE_INSTALL_DATADIR}/iiXml/docs)
install(FILES docs/Markup.agent.json DESTINATION ${CMAKE_INSTALL_DATADIR}/iiXml/docs OPTIONAL)
install(FILES docs/Matrix.agent.json DESTINATION ${CMAKE_INSTALL_DATADIR}/iiXml/docs OPTIONAL)
install(FILES LICENSE DESTINATION ${CMAKE_INSTALL_DATADIR}/licenses/iiXml)
