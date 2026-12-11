#pragma once
// Place at include/omniscript/CompilationErrors.h
//
// How the compiler stops on a fatal error. Both types derive from std::runtime_error, so any existing
// `catch (const std::runtime_error&)` / `catch (const std::exception&)` keeps working.
//
//   CompilationAborted : the error was ALREADY reported (console.reportError / logError). The catcher only stops.
//   CompilationFailed  : nothing was reported yet. The catcher reports what() (and suggestion()) once.
//
// The backends catch everything at their public entry points (execute, emitAOTOutput, ...) with
// `catch (...) { failCompilation(); }`, which reports, flushes and exits with code 1, instead of letting the exception reach std::terminate ("terminate called after
// throwing an instance of 'std::runtime_error'").
#include <omniscript/Core/Console.h>
#include <cstdio>
#include <cstdlib>
#include <stdexcept>
#include <string>

namespace Omniscript {

class CompilationAborted : public std::runtime_error {
public:
    using std::runtime_error::runtime_error;
};

class CompilationFailed : public std::runtime_error {
public:
    explicit CompilationFailed(const std::string& message, std::string suggestion = "")
        : std::runtime_error(message), suggestion_(suggestion.empty()
              ? "Check the message above. Run with --debug for more detail." : std::move(suggestion)) {}
    const std::string& suggestion() const { return suggestion_; }
private:
    std::string suggestion_;
};

// Ends the process after a fatal compile error has been reported.
[[noreturn]] inline void exitCompileFailure(int code = 1) {
    std::fflush(stdout);
    std::fflush(stderr);
    std::exit(code);
}

// Call from `catch (...)` at a public entry point. Reports each failure exactly once, then exits with code 1.
//  - CompilationAborted / Console::FatalDiagnostic: already printed, nothing more to say.
//  - CompilationFailed: reported here with its suggestion.
//  - any other exception: reported as an internal compiler error.
// Reporting is itself guarded, because Console may throw FatalDiagnostic (setThrowOnFatal) or exit on its own.
[[noreturn]] inline void failCompilation() {
    auto report = [](Console::ErrorType type, const std::string& msg, const std::string& suggestion) {
        try { console.reportError(type, msg, suggestion); }
        catch (const Console::FatalDiagnostic&) {}
    };
    try { throw; }
    catch (const CompilationAborted&) {}
    catch (const Console::FatalDiagnostic&) {}
    catch (const CompilationFailed& e) { report(Console::ErrorType::RUNTIME_ERROR, e.what(), e.suggestion()); }
    catch (const std::exception& e) {
        report(Console::ErrorType::INTERNAL_ERROR, std::string("Internal compiler error: ") + e.what(),
               "This is a compiler bug, not a problem in your program. Run with --debug and report the last DEBUG line.");
    }
    catch (...) {
        report(Console::ErrorType::INTERNAL_ERROR, "Internal compiler error: unknown exception",
               "This is a compiler bug, not a problem in your program.");
    }
    exitCompileFailure();
}

} // namespace Omniscript