#include <omniscript/Core/Application.h>
#include <omniscript/Core/utils.h>
#include <string>
#include <vector>
#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <shellapi.h>
#ifdef _MSC_VER
#pragma comment(lib, "shell32.lib")
#endif

// The narrow argv is in the ANSI code page: "café" loses its é and "日本語" becomes "???". Take the
// UTF-16 command line instead and hand the engine UTF-8. Works with `main` on MSVC and MinGW (no wmain).
static std::string wideToUtf8(const wchar_t* w) {
    if (!w || !*w) return std::string();
    int n = WideCharToMultiByte(CP_UTF8, 0, w, -1, nullptr, 0, nullptr, nullptr);
    if (n <= 1) return std::string();
    std::string out(static_cast<size_t>(n - 1), '\0');
    WideCharToMultiByte(CP_UTF8, 0, w, -1, out.data(), n, nullptr, nullptr);
    return out;
}
#endif

int main(int argc, char* argv[]) noexcept {
    // argv[0] stays as the OS gave it: findToolchainRoot treats it as a path in the ANSI code page.
    std::vector<std::string> utf8Args;
#ifdef _WIN32
    int wargc = 0;
    if (wchar_t** wargv = CommandLineToArgvW(GetCommandLineW(), &wargc)) {
        for (int i = 1; i < wargc; ++i) utf8Args.push_back(wideToUtf8(wargv[i]));
        LocalFree(wargv);
    }
#endif
    std::vector<char*> args;
    args.push_back(argv[0]);
    if (!utf8Args.empty() || argc == 1) {
        for (auto& a : utf8Args) args.push_back(a.data());
    } else {
        for (int i = 1; i < argc; ++i) args.push_back(argv[i]);   // non-Windows, or the wide parse failed
    }
    args.push_back(nullptr);

    Omniscript::setToolchainRoot(Omniscript::findToolchainRoot(argv[0]));
    Omniscript::Application app(static_cast<int>(args.size()) - 1, args.data());
    return app.run();
}