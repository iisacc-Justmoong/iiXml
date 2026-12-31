if(NOT SOURCE_ROOT)
    message(FATAL_ERROR "SOURCE_ROOT is required")
endif()
if(IS_DIRECTORY "${SOURCE_ROOT}/src/iiXml")
    message(FATAL_ERROR "The native source tree must not repeat the project name")
endif()
foreach(_file src/Xml.h src/Xml.cpp src/Matrix.h src/Matrix.cpp
        src/MatrixXml.h src/MatrixXml.cpp src/MatrixC.h src/MatrixC.cpp
        src/MatrixArithmetic.h src/MatrixArithmetic.cpp src/MatrixAlgebra.h src/MatrixAlgebra.cpp
        src/Markup/TagParser.h
        src/Markup/TagParser.cpp src/Markup/BlockRangeTracker.h
        src/Markup/BlockRangeTracker.cpp src/Markup/Diagnostics.h
        src/Markup/Diagnostics.cpp)
    if(NOT EXISTS "${SOURCE_ROOT}/${_file}")
        message(FATAL_ERROR "Missing adjacent native source or header: ${_file}")
    endif()
endforeach()
