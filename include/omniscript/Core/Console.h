#pragma once

#include <omniscript/Core/FileSpan.h>
#include <unordered_map>
#include <unordered_set>
#include <stdexcept>
#include <chrono>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <string>
#include <vector>
#include <utility>

namespace Omniscript {

class Console {
public:
    enum LogLevel {
        LOG,
        INFO,
        WARN,
        ERR,
        DEBUG_LOG,
        FATAL,
        NOTE,
        HELP
    };

    enum ErrorType {
        SYNTAX_ERROR,
        TYPE_ERROR,
        RUNTIME_ERROR,
        SEMANTIC_ERROR,
        PARSE_ERROR,
        LINK_ERROR,
        IO_ERROR,
        INTERNAL_ERROR,
        FATAL_ERROR
    };

    // Thrown instead of std::exit() for runtime/fatal/internal errors when setThrowOnFatal(true).
    struct FatalDiagnostic : std::runtime_error { using std::runtime_error::runtime_error; };

    static Console& instance();

    void enableDebug(bool state = true);
    bool isDebugging() const;

    // Debug log file: with a file open, debug lines (DEBUG_LOG and friends) go there instead of the terminal.
    // They are written without colour codes and flushed every 64 lines, on every reported error and at exit.
    bool openDebugLog(const std::string& path, std::string& error);
    size_t closeDebugLog();                          // returns the number of lines written
    const std::string& debugLogPath() const;         // "" when no file is open
    void setErrorLogPath(const std::string& path);   // where writeToLogFile appends (OMNISCRIPT_ERROR_LOG still wins)

    void log(const std::string& message = "", bool addNewline = true, LogLevel level = LOG);
    void info(const std::string& message = "", bool addNewline = true);
    void warn(const std::string& message = "", bool addNewline = true);
    void error(const std::string& message = "", bool addNewline = true);
    void debug(const std::string& message = "", bool addNewline = true);
    void fatal(const std::string& message = "", bool addNewline = true);
    void note(const std::string& message = "", bool addNewline = true);
    void help(const std::string& message = "", bool addNewline = true);

    void reportError(ErrorType errorType, const std::string& message, const FileSpan& span = getSpan());
    void reportError(ErrorType errorType, const std::string& message, const std::string& suggestion, const FileSpan& span = getSpan());
    void reportWarning(const std::string& message, const FileSpan& span = getSpan());
    void reportNote(const std::string& message, const FileSpan& span = getSpan());

    void reportErrorWithContext(ErrorType errorType, const std::string& message, const std::vector<std::pair<FileSpan, std::string>>& contexts);

    void showSourceContext(const FileSpan& span, int contextLines = 2);
    void showSourceLine(const std::string& filePath, int lineNumber, const std::string& marker = "");

    void beginDiagnostic(const std::string& phase);
    void endDiagnostic();
    void addDiagnosticNote(const std::string& note);

    void time(const std::string& label);
    void timeEnd(const std::string& label);

    template <typename T>
    void table(const std::vector<T>& items, const std::vector<std::string>& headers);

    void clear();
    void setColorEnabled(bool enabled);
    bool isColorEnabled() const;

    int getErrorCount() const;
    int getWarningCount() const;
    void resetCounts();

    // Per-build diagnostics hygiene (used by --watch, harmless otherwise).
    void beginBuild();                         // resets counts + the "already shown" set
    void setErrorDisplayLimit(int limit);      // 0 = unlimited; extra errors are counted but not printed
    void printSuppressedSummary();             // "... and N more error(s) not shown"
    void setThrowOnFatal(bool enable);
    // A --safety-warnings finding: an error when `strict` (inside `safe`), else a warning. Both carry help.
    void reportSafety(bool strict, const std::string& message, const std::string& help, const FileSpan& span);
    // Writes the collected --safety-check warnings to .omniscript/safety-report.txt and prints a summary.
    void writeSafetyReport();
    void setKeepGoing(bool enable) { keepGoing = enable; }   // dry runs: report on after a runtime-type error
    void setDiagJson(bool enable);             // --diag-json: one JSON object per diagnostic on stdout, logs to stderr
    bool isDiagJson() const;

    static std::string formatString(const char* format, ...);

private:
    Console(bool debugEnabled = false);
    ~Console() = default;
    Console(const Console&) = delete;
    Console& operator=(const Console&) = delete;

    std::string getErrorTypeName(ErrorType type) const;
    std::string getColorCode(LogLevel level) const;
    std::string formatSpan(const FileSpan& span) const;
    std::string loadSourceLine(const std::string& filePath, int lineNumber) const;
    void writeToLogFile(const std::string& content) const;

    bool shouldDisplay(const std::string& key, bool isError);

    bool debugEnabled;
    mutable std::ofstream debugFile;
    std::vector<char> debugFileBuffer;
    std::string debugFilePath;
    std::string errorLogPath;
    size_t debugLinesWritten = 0;
    std::unordered_set<std::string> seenDiagnostics;
    int displayedErrors = 0;
    int suppressedErrors = 0;
    int errorDisplayLimit = 0;
    bool throwOnFatal = false;
    bool diagJson = false;
    bool keepGoing = false;
    std::vector<std::pair<std::string, std::string>> safetyFindings;   // kind, report text
    std::string warningHelp;   // handed from reportSafety to reportWarning
    bool lastDiagnosticShown = true;
    bool colorEnabled = true;
    int errorCount = 0;
    int warningCount = 0;
    std::string currentDiagnosticPhase;
    std::unordered_map<std::string, std::chrono::high_resolution_clock::time_point> timers;
};

template <typename T>
void Console::table(const std::vector<T>& items, const std::vector<std::string>& headers) {
    if (headers.size() != 2) {
        error("Error: Header size mismatch!");
        return;
    }

    const int colWidth = 15;

    std::cout << std::left;
    for (const auto& header : headers) {
        std::cout << std::setw(colWidth) << header;
    }

    std::cout << "\n" << std::string(colWidth * headers.size(), '-') << "\n";

    for (const auto& item : items) {
        std::cout << std::setw(colWidth) << item << "\n";
    }
}

}  // namespace Omniscript

#define console Omniscript::Console::instance()

// Debug macros
#ifdef DEBUG
    #define DEBUG_LOG(msg) console.debug(msg)
    #define DEBUG_LOG_SPAN(msg, span) console.debug(std::string(msg) + " at " + (span).toString())
    #define DEBUG_LOG_F(fmt, ...) console.debug(Console::formatString(fmt, __VA_ARGS__))
    #define DEBUG_TRACE() console.debug(std::string("TRACE: ") + __func__ + " (" + __FILE__ + ":" + std::to_string(__LINE__) + ")")
    #define DEBUG_VAR(var) console.debug(std::string(#var) + " = " + std::to_string(var))
    #define DEBUG_STR(var) console.debug(std::string(#var) + " = \"" + std::string(var) + "\"")
    #define DEBUG_SPAN(span) console.debug(std::string("Span: ") + (span).toString())
    #define DEBUG_PHASE(phase) console.beginDiagnostic(phase)
    #define DEBUG_PHASE_END() console.endDiagnostic()
    #define DEBUG_NOTE(note) console.addDiagnosticNote(note)
#else
    #define DEBUG_LOG(msg) ((void)0)
    #define DEBUG_LOG_SPAN(msg, span) ((void)0)
    #define DEBUG_LOG_F(fmt, ...) ((void)0)
    #define DEBUG_TRACE() ((void)0)
    #define DEBUG_VAR(var) ((void)0)
    #define DEBUG_STR(var) ((void)0)
    #define DEBUG_SPAN(span) ((void)0)
    #define DEBUG_PHASE(phase) ((void)0)
    #define DEBUG_PHASE_END() ((void)0)
    #define DEBUG_NOTE(note) ((void)0)
#endif

#define REPORT_ERROR(errorType, message) \
    console.reportError(errorType, \
        Console::formatString("%s (in %s at %s:%d)", \
            std::string(message).c_str(), __func__, __FILE__, __LINE__))

#define REPORT_ERROR_WITH_SUGGESTION(errorType, message, suggestion) \
    console.reportError(errorType, \
        Console::formatString("%s (in %s at %s:%d)", \
            std::string(message).c_str(), __func__, __FILE__, __LINE__), \
        suggestion)

#define REPORT_ERROR_WITH_SPAN(errorType, message, span) \
    console.reportError(errorType, \
        Console::formatString("%s (in %s at %s:%d)", \
            std::string(message).c_str(), __func__, __FILE__, __LINE__), \
        span)

#define REPORT_ERROR_WITH_SPAN_AND_SUGGESTION(errorType, message, suggestion, span) \
    console.reportError(errorType, \
        Console::formatString("%s (in %s at %s:%d)", \
            std::string(message).c_str(), __func__, __FILE__, __LINE__), \
        suggestion, span)

// Formatted error reporting with printf-style formatting
#define REPORT_ERROR_F(errorType, format, ...) \
    console.reportError(errorType, \
        Console::formatString("%s (in %s at %s:%d)", \
            Console::formatString(format, __VA_ARGS__).c_str(), \
            __func__, __FILE__, __LINE__))

#define REPORT_ERROR_F_WITH_SUGGESTION(errorType, format, suggestion, ...) \
    console.reportError(errorType, \
        Console::formatString("%s (in %s at %s:%d)", \
            Console::formatString(format, __VA_ARGS__).c_str(), \
            __func__, __FILE__, __LINE__), \
        suggestion)

// Warning macros with source location
#define REPORT_WARNING(message) \
    console.reportWarning( \
        Console::formatString("%s (in %s at %s:%d)", \
            std::string(message).c_str(), __func__, __FILE__, __LINE__))

#define REPORT_WARNING_F(format, ...) \
    console.reportWarning( \
        Console::formatString("%s (in %s at %s:%d)", \
            Console::formatString(format, __VA_ARGS__).c_str(), \
            __func__, __FILE__, __LINE__))

// Fatal error macro that shows source location before terminating
#define FATAL_ERROR(message) \
    do { \
        console.reportError(Console::ErrorType::FATAL_ERROR, \
            Console::formatString("FATAL: %s (in %s at %s:%d)", \
                std::string(message).c_str(), __func__, __FILE__, __LINE__)); \
        std::exit(EXIT_FAILURE); \
    } while(0)

#define FATAL_ERROR_F(format, ...) \
    do { \
        console.reportError(Console::ErrorType::FATAL_ERROR, \
            Console::formatString("FATAL: %s (in %s at %s:%d)", \
                Console::formatString(format, __VA_ARGS__).c_str(), \
                __func__, __FILE__, __LINE__)); \
        std::exit(EXIT_FAILURE); \
    } while(0)

// Assert-style macros for internal errors
#define ASSERT_OR_INTERNAL_ERROR(condition, message) \
    do { \
        if (!(condition)) { \
            console.reportError(Console::ErrorType::INTERNAL_ERROR, \
                Console::formatString("Assertion failed: %s (in %s at %s:%d)", \
                    std::string(message).c_str(), __func__, __FILE__, __LINE__)); \
        } \
    } while(0)

// Quick error reporting for common cases
#define SYNTAX_ERROR(message) REPORT_ERROR(Console::ErrorType::SYNTAX_ERROR, message)
#define TYPE_ERROR(message) REPORT_ERROR(Console::ErrorType::TYPE_ERROR, message)
#define RUNTIME_ERROR(message) REPORT_ERROR(Console::ErrorType::RUNTIME_ERROR, message)
#define SEMANTIC_ERROR(message) REPORT_ERROR(Console::ErrorType::SEMANTIC_ERROR, message)
#define PARSE_ERROR(message) REPORT_ERROR(Console::ErrorType::PARSE_ERROR, message)
#define LINK_ERROR(message) REPORT_ERROR(Console::ErrorType::LINK_ERROR, message)
#define IO_ERROR(message) REPORT_ERROR(Console::ErrorType::IO_ERROR, message)
#define INTERNAL_ERROR(message) REPORT_ERROR(Console::ErrorType::INTERNAL_ERROR, message)

// Formatted versions
#define SYNTAX_ERROR_F(format, ...) REPORT_ERROR_F(Console::ErrorType::SYNTAX_ERROR, format, __VA_ARGS__)
#define TYPE_ERROR_F(format, ...) REPORT_ERROR_F(Console::ErrorType::TYPE_ERROR, format, __VA_ARGS__)
#define RUNTIME_ERROR_F(format, ...) REPORT_ERROR_F(Console::ErrorType::RUNTIME_ERROR, format, __VA_ARGS__)
#define SEMANTIC_ERROR_F(format, ...) REPORT_ERROR_F(Console::ErrorType::SEMANTIC_ERROR, format, __VA_ARGS__)
#define PARSE_ERROR_F(format, ...) REPORT_ERROR_F(Console::ErrorType::PARSE_ERROR, format, __VA_ARGS__)
#define LINK_ERROR_F(format, ...) REPORT_ERROR_F(Console::ErrorType::LINK_ERROR, format, __VA_ARGS__)
#define IO_ERROR_F(format, ...) REPORT_ERROR_F(Console::ErrorType::IO_ERROR, format, __VA_ARGS__)
#define INTERNAL_ERROR_F(format, ...) REPORT_ERROR_F(Console::ErrorType::INTERNAL_ERROR, format, __VA_ARGS__)