#include <omniscript/Core/Console.h>
#include <omniscript/Diagnostics/FixSuggestions.h>
#include <omniscript/Safety/SafeRegions.h>
#include <omniscript/Diagnostics/WarningRange.h>
#include <filesystem>
#include <map>
#include <cstdarg>
#include <cstdlib>
#include <string_view>
#include <fstream> 
#include <limits>
#include <iostream>
#include <iomanip>
#include <chrono>
#include <ctime>
#include <algorithm>
#include <regex>

namespace Omniscript {

namespace {
// A default-constructed FileSpan holds the max value in every field; never print that as a location.
template <typename T> bool isUnset(T v) { return v == std::numeric_limits<T>::max(); }

bool isUsable(const FileSpan& s) {
    return s.isValid() && !isUnset(s.start.line) && !isUnset(s.start.col);
}

// If only the end is unset, collapse the span onto its start.
FileSpan normalized(FileSpan s) {
    if (isUnset(s.end.line) || isUnset(s.end.col)) {
        s.end.line = s.start.line;
        s.end.col = s.start.col;
        s.end.filePath = s.start.filePath;
    }
    return s;
}

// ---- --diag-json helpers ------------------------------------------------------------------
std::string g_jsonHelp; // help text handed from the suggestion overload to reportError

std::string jsonEscape(const std::string& s) {
    std::string o;
    o.reserve(s.size() + 8);
    for (unsigned char c : s) {
        switch (c) {
            case '"':  o += "\\\""; break;
            case '\\': o += "\\\\"; break;
            case '\n': o += "\\n"; break;
            case '\r': o += "\\r"; break;
            case '\t': o += "\\t"; break;
            default:
                if (c < 0x20) { char b[8]; snprintf(b, sizeof b, "\\u%04x", c); o += b; }
                else o += static_cast<char>(c);
        }
    }
    return o;
}

std::string jsonStr(const std::string& s) { return "\"" + jsonEscape(s) + "\""; }

// {"file":..,"line":..,"col":..,"endLine":..,"endCol":..} or null when the span has no usable location.
std::string spanJson(const FileSpan& raw) {
    const FileSpan s = normalized(raw);
    if (!isUsable(s)) return "null";
    return "{\"file\":" + jsonStr(s.start.filePath) +
           ",\"line\":" + std::to_string(s.start.line) +
           ",\"col\":" + std::to_string(s.start.col) +
           ",\"endLine\":" + std::to_string(s.end.line) +
           ",\"endCol\":" + std::to_string(s.end.col) + "}";
}
} // namespace

std::string Console::formatString(const char* format, ...) {
    va_list args;
    va_start(args, format);
    
    // Get required size
    int size = vsnprintf(nullptr, 0, format, args);
    va_end(args);
    
    if (size <= 0) return "";
    
    // Format the string
    std::string result(size, '\0');
    va_start(args, format);
    vsnprintf(&result[0], size + 1, format, args);
    va_end(args);
    
    return result;
}

Console& Console::instance() {
    static Console instance;
    return instance;
}

void Console::enableDebug(bool state) { 
    debugEnabled = state; 
}

bool Console::isDebugging() const { 
    return debugEnabled; 
}

bool Console::openDebugLog(const std::string& path, std::string& error) {
    closeDebugLog();
    debugFileBuffer.assign(1 << 20, 0);   // 1 MB: debug runs write millions of lines
    debugFile.rdbuf()->pubsetbuf(debugFileBuffer.data(), static_cast<std::streamsize>(debugFileBuffer.size()));
    debugFile.open(path, std::ios::out | std::ios::trunc | std::ios::binary);
    if (!debugFile.is_open()) {
        error = "cannot open the file for writing";
        debugFile.clear();
        return false;
    }
    debugFilePath = path;
    debugLinesWritten = 0;
    return true;
}

size_t Console::closeDebugLog() {
    const size_t lines = debugLinesWritten;
    if (debugFile.is_open()) debugFile.close();
    debugFile.clear();
    debugFilePath.clear();
    return lines;
}

const std::string& Console::debugLogPath() const { return debugFilePath; }

void Console::setErrorLogPath(const std::string& path) { errorLogPath = path; }

void Console::setColorEnabled(bool enabled) { 
    colorEnabled = enabled; 
}

bool Console::isColorEnabled() const { 
    return colorEnabled; 
}

int Console::getErrorCount() const { 
    return errorCount; 
}

int Console::getWarningCount() const { 
    return warningCount; 
}

void Console::resetCounts() { 
    errorCount = 0; 
    warningCount = 0; 
}

std::string Console::getColorCode(LogLevel level) const {
    if (!colorEnabled) return "";
    
    switch (level) {
        case LOG:       return "\033[0;37m";  // Gray
        case INFO:      return "\033[1;36m";  // Cyan
        case WARN:      return "\033[1;33m";  // Yellow
        case ERR:       return "\033[1;31m";  // Red
        case FATAL:     return "\033[1;41m";  // White on red background
        case DEBUG_LOG: return "\033[0;34m";  // Blue
        case NOTE:      return "\033[1;32m";  // Green
        case HELP:      return "\033[1;35m";  // Magenta
        default:        return "\033[0m";     // Reset
    }
}

std::string Console::getErrorTypeName(ErrorType type) const {
    switch (type) {
        case SYNTAX_ERROR:   return "syntax error";
        case TYPE_ERROR:     return "type error";
        case RUNTIME_ERROR:  return "runtime error";
        case SEMANTIC_ERROR: return "semantic error";
        case PARSE_ERROR:    return "parse error";
        case LINK_ERROR:     return "link error";
        case IO_ERROR:       return "I/O error";
        case INTERNAL_ERROR: return "internal error";
        default:             return "error";
    }
}

std::string Console::formatSpan(const FileSpan& rawSpan) const {
    const FileSpan span = normalized(rawSpan);
    if (!isUsable(span)) {
        return "unknown location";
    }
    
    if (span.start.line == span.end.line) {
        if (span.start.col == span.end.col) {
            return span.start.filePath + ":" + std::to_string(span.start.line) + 
                   ":" + std::to_string(span.start.col);
        } else {
            return span.start.filePath + ":" + std::to_string(span.start.line) + 
                   ":" + std::to_string(span.start.col) + "-" + std::to_string(span.end.col);
        }
    } else {
        return span.start.filePath + ":" + std::to_string(span.start.line) + 
               ":" + std::to_string(span.start.col) + " to " + 
               std::to_string(span.end.line) + ":" + std::to_string(span.end.col);
    }
}

void Console::log(const std::string& message, bool addNewline, LogLevel level) {
    if (level == DEBUG_LOG && !debugEnabled) return;

    if (level == DEBUG_LOG && debugFile.is_open()) {
        debugFile << message;
        if (addNewline) {
            debugFile << '\n';
            if ((++debugLinesWritten & 63) == 0) debugFile.flush();   // a crash loses at most the last 63 lines
        }
        return;
    }

    std::string colorCode = getColorCode(level);
    std::string resetCode = colorEnabled ? "\033[0m" : "";
    
    std::ostream& out = diagJson ? std::cerr : std::cout;
    out << colorCode << message << resetCode;
    
    if (addNewline) {
        out << std::endl;
    }
}

void Console::info(const std::string& message, bool addNewline) { 
    log(message, addNewline, INFO); 
}

void Console::warn(const std::string& message, bool addNewline) { 
    log(message, addNewline, WARN); 
}

void Console::error(const std::string& message, bool addNewline) { 
    log(message, addNewline, ERR); 
}

void Console::fatal(const std::string& message, bool addNewline) { 
    log(message, addNewline, FATAL); 
}

void Console::debug(const std::string& message, bool addNewline) { 
    if (debugEnabled) { 
        log(message, addNewline, DEBUG_LOG);
    }
}

void Console::note(const std::string& message, bool addNewline) { 
    log(message, addNewline, NOTE); 
}

void Console::help(const std::string& message, bool addNewline) { 
    log(message, addNewline, HELP); 
}

std::string Console::loadSourceLine(const std::string& filePath, int lineNumber) const {
    std::ifstream file(filePath);
    if (!file.is_open()) {
        return "<source unavailable>";
    }
    
    std::string line;
    int currentLine = 1;
    
    while (std::getline(file, line) && currentLine <= lineNumber) {
        if (currentLine == lineNumber) {
            return line;
        }
        currentLine++;
    }
    
    return "<line not found>";
}

void Console::showSourceLine(const std::string& filePath, int lineNumber, const std::string& marker) {
    std::string line = loadSourceLine(filePath, lineNumber);
    
    // Show line number and source
    std::cout << getColorCode(INFO) << std::setw(4) << lineNumber << " | " 
              << "\033[0m" << line << std::endl;
    
    // Show marker if provided
    if (!marker.empty()) {
        std::cout << "     | " << getColorCode(ERR) << marker << "\033[0m" << std::endl;
    }
}

void Console::showSourceContext(const FileSpan& rawSpan, int contextLines) {
    const FileSpan span = normalized(rawSpan);
    if (!isUsable(span)) return;
    if (span.start.filePath.empty() || !std::ifstream(span.start.filePath).is_open()) return; // no source to show
    
    int startLine = std::max(1, static_cast<int>(span.start.line - contextLines));
    int endLine = span.end.line + contextLines;
    
    for (int i = startLine; i <= endLine; i++) {
        std::string line = loadSourceLine(span.start.filePath, i);
        
        // Highlight the error line(s)
        if (i >= span.start.line && i <= span.end.line) {
            std::cout << getColorCode(ERR) << std::setw(4) << i << " | " 
                      << "\033[0m" << line << std::endl;
            
            // Show caret indicators
            if (i == span.start.line) {
                std::string caret(5, ' ');
                caret += "| ";
                
                int startCol = static_cast<int>(span.start.col) - 1;            // 0-based index
                int endCol = (i == span.end.line) ? static_cast<int>(span.end.col) - 1
                                                  : static_cast<int>(line.length());   // exclusive
                if (startCol < 0) startCol = 0;
                if (endCol <= startCol) endCol = startCol + 1;                   // always at least one caret
                
                for (int j = 0; j < startCol && j < static_cast<int>(line.length()); j++) {
                    caret += (line[j] == '\t') ? '\t' : ' ';
                }
                
                caret += getColorCode(ERR);
                for (int j = startCol; j < endCol && j < static_cast<int>(line.length()); j++) {
                    caret += '^';
                }
                caret += "\033[0m";
                
                std::cout << caret << std::endl;
            }
        } else {
            std::cout << getColorCode(INFO) << std::setw(4) << i << " | " 
                      << "\033[0m" << line << std::endl;
        }
    }
}

void Console::beginBuild() {
    resetCounts();
    seenDiagnostics.clear();
    FixSuggestions::pending().clear();   // fixes belong to the previous build's source
    displayedErrors = 0;
    suppressedErrors = 0;
    lastDiagnosticShown = true;
}

void Console::setErrorDisplayLimit(int limit) { errorDisplayLimit = limit < 0 ? 0 : limit; }
void Console::setThrowOnFatal(bool enable) { throwOnFatal = enable; }
void Console::setDiagJson(bool enable) { diagJson = enable; }
bool Console::isDiagJson() const { return diagJson; }

void Console::printSuppressedSummary() {
    if (suppressedErrors > 0) {
        std::cout << getColorCode(WARN) << "... and " << suppressedErrors
                  << " more error(s) not shown" << "\033[0m" << std::endl;
    }
    suppressedErrors = 0;
}

// Identical diagnostics (same text + location) print once; errors beyond the limit are only counted.
// errorCount is always incremented by the callers, so the "Gate" checks stay accurate.
bool Console::shouldDisplay(const std::string& key, bool isError) {
    if (!seenDiagnostics.insert(key).second) { lastDiagnosticShown = false; return false; }
    if (isError && errorDisplayLimit > 0 && displayedErrors >= errorDisplayLimit) {
        ++suppressedErrors;
        lastDiagnosticShown = false;
        return false;
    }
    if (isError) ++displayedErrors;
    lastDiagnosticShown = true;
    return true;
}

// Diagnostics are built from the compiler's internal type names (`Int32`, `* Char`, `Char*`). A beginner wrote
// `int` and `char*`, so show those. Set OMNISCRIPT_RAW_TYPE_NAMES=1 to see the internal names again (for example
// when a test compares message text).
static std::string tidyDiagnosticText(const std::string& in) {
    static const bool raw = std::getenv("OMNISCRIPT_RAW_TYPE_NAMES") != nullptr;
    if (raw || in.empty()) return in;

    std::string text = in;

    // Help text used to offer a conversion method `value.to_<type>()` that does not exist in the language: drop that line.
    {
        static const std::regex fakeMethod("[^\\n]*Conversion method: `value\\.to_[^\\n]*\\n?");
        text = std::regex_replace(text, fakeMethod, "");
    }
    // `(T)value` is C syntax; OmniScript writes `value as T`.
    {
        static const std::regex cCast("`\\(([^()`]+)\\)value`");
        text = std::regex_replace(text, cCast, "`value as $1`");
    }
    // Pointer written in front (`* Char`) -> behind (`Char*`).
    {
        static const std::regex prefixPtr("\\* ?(Int8|Int16|Int32|Int64|UInt8|UInt16|UInt32|UInt64|Float32|Float64|Char|Bool)\\b");
        text = std::regex_replace(text, prefixPtr, "$1*");
    }
    // Internal names -> the spelling used in source.
    static const std::pair<const char*, const char*> names[] = {
        {"Int8", "i8"}, {"Int16", "i16"}, {"Int32", "int"}, {"Int64", "i64"},
        {"UInt8", "u8"}, {"UInt16", "u16"}, {"UInt32", "u32"}, {"UInt64", "u64"},
        {"Float32", "f32"}, {"Float64", "f64"}, {"Char", "char"}, {"Bool", "bool"}};
    for (const auto& n : names) {
        text = std::regex_replace(text, std::regex(std::string("\\b") + n.first + "\\b"), n.second);
    }
    return text;
}

void Console::reportError(ErrorType errorType, const std::string& rawMessage, const FileSpan& span) {
    errorCount++;
    const std::string message = tidyDiagnosticText(rawMessage);

    std::string location = formatSpan(span);
    const std::string jsonHelp = std::move(g_jsonHelp);
    g_jsonHelp.clear();
    if (shouldDisplay(getErrorTypeName(errorType) + "\n" + message + "\n" + location, true)) {
      if (diagJson) {
        std::cout << "{\"severity\":\"error\",\"type\":" << jsonStr(getErrorTypeName(errorType))
                  << ",\"message\":" << jsonStr(message)
                  << ",\"help\":" << (jsonHelp.empty() ? "null" : jsonStr(jsonHelp))
                  << ",\"location\":" << spanJson(span)
                  << ",\"related\":[]"
                  << FixSuggestions::fixesJson(span.start.filePath, span.start.line, span.start.col, jsonStr)
                  << "}" << std::endl;
      } else {
        std::cout << getColorCode(ERR) << getErrorTypeName(errorType) << ": "
                  << "\033[0m" << message << std::endl;

        if (isUsable(span)) {
            std::cout << getColorCode(INFO) << "  --> " << location << "\033[0m" << std::endl;
            showSourceContext(span, 1);
        }
      }
        writeToLogFile(getErrorTypeName(errorType) + " at " + location + ": " + message);
    }

    if (keepGoing && errorType == RUNTIME_ERROR) return;
    if (errorType == RUNTIME_ERROR || errorType == FATAL_ERROR || errorType == INTERNAL_ERROR) {
        if (throwOnFatal) throw FatalDiagnostic(message);   // watch mode: keep the watcher alive
        std::exit(EXIT_FAILURE);
    }
}

void Console::reportError(ErrorType errorType, const std::string& message,
                         const std::string& rawSuggestion, const FileSpan& span) {
    const std::string suggestion = tidyDiagnosticText(rawSuggestion);
    if (diagJson) { g_jsonHelp = suggestion; reportError(errorType, message, span); return; }
    reportError(errorType, message, span);

    if (!suggestion.empty() && lastDiagnosticShown) {
        std::cout << getColorCode(HELP) << "help: " << "\033[0m" << suggestion << std::endl;
    }
}

void Console::reportSafety(bool strict, const std::string& message, const std::string& help,
                           const FileSpan& span) {
    if (strict) {
        reportError(TYPE_ERROR, message, help, span);
        return;
    }
    warningHelp = help;
    reportWarning(message, span);
}

void Console::reportWarning(const std::string& message, const FileSpan& rawSpan) {
    FileSpan span = normalized(rawSpan);
    if (isUsable(span)) {
        span.end.col = WarningRange::endColumn(span.start.filePath, span.start.line, span.start.col,
                                               span.end.col, span.end.line == span.start.line);
        span.end.line = span.start.line;
    }
    const std::string help = std::move(warningHelp);
    warningHelp.clear();
    // The safety pass is about the user's own code.
    if (SafeRegions::checkEverything() && SafeRegions::isStandardLibrary(span.start.filePath)) return;
    warningCount++;

    std::string location = formatSpan(span);
    if (!shouldDisplay("warning\n" + message + "\n" + location, false)) return;
    if (diagJson) {
        std::cout << "{\"severity\":\"warning\",\"type\":\"warning\",\"message\":" << jsonStr(message)
                  << ",\"help\":" << (help.empty() ? "null" : jsonStr(help))
                  << ",\"location\":" << spanJson(span) << ",\"related\":[]"
                  << FixSuggestions::fixesJson(span.start.filePath, span.start.line, span.start.col, jsonStr)
                  << "}" << std::endl;
        return;
    }
    // A safety check can find hundreds of these: they go to a file, not the terminal.
    if (SafeRegions::checkEverything()) {
        const char* kind = message.find("out of bounds") != std::string::npos ? "array bounds"
                         : message.find("null check") != std::string::npos    ? "null check"
                         : message.find("match is missing") != std::string::npos ? "match case"
                                                                              : "other";
        safetyFindings.emplace_back(kind, location + ": " + message + (help.empty() ? "" : "\n    help: " + help));
        return;
    }
    std::cout << getColorCode(WARN) << "warning: " << "\033[0m" << message << std::endl;

    if (isUsable(span)) {
        std::cout << getColorCode(INFO) << "  --> " << location << "\033[0m" << std::endl;
        showSourceContext(span, 1);
    }
    if (!help.empty()) std::cout << getColorCode(HELP) << "help: " << "\033[0m" << help << std::endl;
}

void Console::writeSafetyReport() {
    if (safetyFindings.empty()) return;
    std::map<std::string, size_t> counts;
    for (const auto& finding : safetyFindings) ++counts[finding.first];

    std::error_code ec;
    std::filesystem::create_directories(".omniscript", ec);
    const std::filesystem::path path = std::filesystem::path(".omniscript") / "safety-report.txt";
    std::ofstream out(path, std::ios::trunc);
    for (const auto& group : counts) {
        out << "== " << group.first << " (" << group.second << ") ==\n";
        for (const auto& finding : safetyFindings)
            if (finding.first == group.first) out << finding.second << "\n";
        out << "\n";
    }

    info(std::to_string(safetyFindings.size()) + " safety warning(s):");
    for (const auto& group : counts) info("  " + std::to_string(group.second) + "  " + group.first);
    if (out) info("Full list: " + path.string());
    else error("Could not write " + path.string());
    safetyFindings.clear();
}

void Console::reportNote(const std::string& message, const FileSpan& span) {
    std::string location = formatSpan(span);
    if (diagJson) {
        std::cout << "{\"severity\":\"note\",\"type\":\"note\",\"message\":" << jsonStr(message)
                  << ",\"help\":null,\"location\":" << spanJson(span) << ",\"related\":[]}" << std::endl;
        return;
    }
    std::cout << getColorCode(NOTE) << "note: " << "\033[0m" << message;
    
    if (isUsable(span)) {
        std::cout << " at " << location;
    }
    std::cout << std::endl;
}

void Console::reportErrorWithContext(ErrorType errorType, const std::string& message,
                                    const std::vector<std::pair<FileSpan, std::string>>& contexts) {
    errorCount++;

    std::string key = getErrorTypeName(errorType) + "\n" + message;
    for (const auto& c : contexts) key += "\n" + formatSpan(c.first);
    if (!shouldDisplay(key, true)) return;

    if (diagJson) {
        std::string rel;
        for (size_t i = 1; i < contexts.size(); ++i) {
            if (i > 1) rel += ",";
            rel += "{\"message\":" + jsonStr(contexts[i].second) + ",\"location\":" + spanJson(contexts[i].first) + "}";
        }
        const FileSpan primary = contexts.empty() ? FileSpan() : contexts[0].first;
        std::string primaryMsg = message;
        if (!contexts.empty() && !contexts[0].second.empty()) primaryMsg += ": " + contexts[0].second;
        std::cout << "{\"severity\":\"error\",\"type\":" << jsonStr(getErrorTypeName(errorType))
                  << ",\"message\":" << jsonStr(primaryMsg) << ",\"help\":null,\"location\":" << spanJson(primary)
                  << ",\"related\":[" << rel << "]}" << std::endl;
        return;
    }

    std::cout << getColorCode(ERR) << getErrorTypeName(errorType) << ": "
              << "\033[0m" << message << std::endl;

    for (const auto& context : contexts) {
        std::string location = formatSpan(context.first);
        std::cout << getColorCode(INFO) << "  --> " << location << "\033[0m";

        if (!context.second.empty()) {
            std::cout << ": " << context.second;
        }
        std::cout << std::endl;

        if (isUsable(context.first)) {
            showSourceContext(context.first, 1);
        }
    }
}

void Console::beginDiagnostic(const std::string& phase) {
    currentDiagnosticPhase = phase;
    if (debugEnabled) {
        debug("Begin " + phase);
    }
}

void Console::endDiagnostic() {
    if (debugEnabled && !currentDiagnosticPhase.empty()) {
        debug("End " + currentDiagnosticPhase);
    }
    currentDiagnosticPhase.clear();
}

void Console::addDiagnosticNote(const std::string& note) {
    if (debugEnabled) {
        debug("  " + note);
    }
}

void Console::writeToLogFile(const std::string& content) const {
    if (debugFile.is_open()) debugFile.flush();   // an error is the moment the debug log matters most
    // Tooling (the VS Code extension lints on every save) sets OMNISCRIPT_NO_ERROR_LOG=1 so that
    // those runs do not keep appending to omniscript_errors.log in the working directory.
    if (const char* off = std::getenv("OMNISCRIPT_NO_ERROR_LOG"); off && *off && std::string_view(off) != "0") return;
    // OMNISCRIPT_ERROR_LOG=<path> redirects the log (the VS Code extension uses it to keep one log per run in .omniscript/logs).
    std::string logPath = errorLogPath.empty() ? "omniscript_errors.log" : errorLogPath;
    if (const char* p = std::getenv("OMNISCRIPT_ERROR_LOG"); p && *p) logPath = p;
    std::ofstream logFile(logPath, std::ios::app);
    if (logFile.is_open()) {
        auto now = std::chrono::system_clock::now();
        auto time_t = std::chrono::system_clock::to_time_t(now);
        
        logFile << "[" << std::ctime(&time_t);
        logFile.seekp(-1, std::ios_base::cur); // Remove newline
        logFile << "] " << content << std::endl;
        logFile.close();
    }
}

void Console::time(const std::string& label) {
    timers[label] = std::chrono::high_resolution_clock::now();
}

void Console::timeEnd(const std::string& label) {
    auto end = std::chrono::high_resolution_clock::now();
    if (timers.find(label) != timers.end()) {
        auto start = timers[label];
        auto duration = std::chrono::duration_cast<std::chrono::milliseconds>(end - start).count();
        info(label + ": " + std::to_string(duration) + "ms");
        timers.erase(label);
    } else {
        warn("Timer \"" + label + "\" does not exist.");
    }
}

void Console::clear() {
    std::cout << "\033[2J\033[1;1H";
    info("Console cleared");
}

Console::Console(bool debugEnabled) : debugEnabled(debugEnabled) {}

} // namespace Omniscript