execute_process(
    COMMAND "${TREFOR_EXECUTABLE}" "${INPUT_FILE}" "." "0"
    WORKING_DIRECTORY "${WORKING_DIRECTORY}"
    RESULT_VARIABLE result
    OUTPUT_VARIABLE stdout
    ERROR_VARIABLE stderr
)

set(output "${stdout}\n${stderr}")
if(output MATCHES
    "ERROR: AddressSanitizer|AddressSanitizer:DEADLYSIGNAL|LeakSanitizer: detected memory leaks|runtime error:|UndefinedBehaviorSanitizer")
    message(FATAL_ERROR
        "Sanitizer diagnostic while processing ${INPUT_FILE}:\n${output}")
endif()

if(NOT "${result}" MATCHES "^[0-9]+$")
    message(FATAL_ERROR
        "Preprocessor terminated abnormally while processing ${INPUT_FILE}: ${result}\n${output}")
endif()

if(result EQUAL 32 AND output MATCHES "Internal buffer is full")
    return()
endif()

if(NOT result EQUAL 0 AND NOT result EQUAL 4 AND NOT result EQUAL 8)
    message(FATAL_ERROR
        "Unexpected exit code ${result} while processing ${INPUT_FILE}:\n${output}")
endif()
