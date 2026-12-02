#include <omniscript/Backends/LLVM/IRGenerator.h>
#include <omniscript/Backends/LLVM/LLVMExternalFunctionResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/CLLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/LinuxLLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/PosixLLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/DarwinLLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/AndroidLLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/WindowsAPILLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/WebAssemblyLLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/SmartPlatformLLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/StaticLibraryLLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/DynamicLibraryLLVMResolver.h>

#include <algorithm>
#include <cctype>
#include <filesystem>
#include <map>
#include <set>
#include <string>
#include <system_error>

#if defined(__APPLE__)
#include <TargetConditionals.h>   // used by PlatformInfo::getCurrentPlatform (an #include inside a function body does not compile)
#endif

namespace Omniscript {
bool ExternalFunctionResolver::isSystemLibrary(const std::string& libPath) {
    static const std::unordered_set<std::string> systemLibs = {
        // Windows System Libraries (.lib for static, .dll for dynamic)
        // Core Windows APIs
        "kernel32.lib", "kernel32.dll",
        "user32.lib", "user32.dll",
        "gdi32.lib", "gdi32.dll",
        "shell32.lib", "shell32.dll",
        "ntdll.lib", "ntdll.dll",
        "advapi32.lib", "advapi32.dll",
        "ole32.lib", "ole32.dll",
        "oleaut32.lib", "oleaut32.dll",
        "uuid.lib",
        "ws2_32.lib", "ws2_32.dll",
        "winmm.lib", "winmm.dll",
        "comctl32.lib", "comctl32.dll",
        "comdlg32.lib", "comdlg32.dll",
        "winspool.lib", "winspool.dll",
        "wininet.lib", "wininet.dll",
        "crypt32.lib", "crypt32.dll",
        "secur32.lib", "secur32.dll",
        "netapi32.lib", "netapi32.dll",
        "version.lib", "version.dll",
        "imm32.lib", "imm32.dll",
        "psapi.lib", "psapi.dll",
        "iphlpapi.lib", "iphlpapi.dll",
        "setupapi.lib", "setupapi.dll",
        "dbghelp.lib", "dbghelp.dll",
        "imagehlp.lib", "imagehlp.dll",
        "shlwapi.lib", "shlwapi.dll",
        "wtsapi32.lib", "wtsapi32.dll",
        "userenv.lib", "userenv.dll",
        "mpr.lib", "mpr.dll",
        "cabinet.lib", "cabinet.dll",
        "rpcrt4.lib", "rpcrt4.dll",
        "powrprof.lib", "powrprof.dll",
        "dwmapi.lib", "dwmapi.dll",
        "uxtheme.lib", "uxtheme.dll",
        "bcrypt.lib", "bcrypt.dll",
        "ncrypt.lib", "ncrypt.dll",
        
        // Windows CRT Libraries
        "msvcrt.lib", "msvcrt.dll",
        "ucrt.lib", "ucrtbase.dll",
        "vcruntime.lib", "vcruntime140.dll",
        "vcruntime140d.dll", "vcruntime140_1.dll",
        "concrt140.lib", "concrt140.dll",
        "msvcp140.lib", "msvcp140.dll",
        "vcomp140.lib", "vcomp140.dll",
        "msvcr120.lib", "msvcr120.dll",
        "msvcp120.lib", "msvcp120.dll",
        "msvcr110.lib", "msvcr110.dll",
        "msvcp110.lib", "msvcp110.dll",
        "msvcr100.lib", "msvcr100.dll",
        "msvcp100.lib", "msvcp100.dll",
        
        // Windows Graphics and Media
        "d3d9.lib", "d3d9.dll",
        "d3d11.lib", "d3d11.dll",
        "d3d12.lib", "d3d12.dll",
        "dxgi.lib", "dxgi.dll",
        "d3dcompiler.lib", "d3dcompiler_47.dll",
        "dinput8.lib", "dinput8.dll",
        "dsound.lib", "dsound.dll",
        "dxguid.lib",
        "opengl32.lib", "opengl32.dll",
        "glu32.lib", "glu32.dll",
        "gdi32.lib", "gdi32.dll",
        "mf.lib", "mf.dll",
        "mfplat.lib", "mfplat.dll",
        "mfreadwrite.lib", "mfreadwrite.dll",
        "mfuuid.lib",
        "strmiids.lib",
        "quartz.lib", "quartz.dll",
        "wmcodecdspuuid.lib",
        
        // Linux System Libraries (.so for shared, .a for static)
        // Core C libraries
        "libc.so", "libc.so.6", "libc.a",
        "libm.so", "libm.so.6", "libm.a",
        "libdl.so", "libdl.so.2", "libdl.a",
        "libpthread.so", "libpthread.so.0", "libpthread.a",
        "librt.so", "librt.so.1", "librt.a",
        "libresolv.so", "libresolv.so.2", "libresolv.a",
        "libutil.so", "libutil.so.1", "libutil.a",
        "libcrypt.so", "libcrypt.so.1", "libcrypt.a",
        "libnsl.so", "libnsl.so.1", "libnsl.a",
        "libz.so", "libz.so.1", "libz.a",
        "libbz2.so", "libbz2.so.1", "libbz2.a",
        
        // Linux system integration
        "libgcc_s.so", "libgcc_s.so.1",
        "libstdc++.so", "libstdc++.so.6", "libstdc++.a",
        "ld-linux.so", "ld-linux.so.2",
        "ld-linux-x86-64.so", "ld-linux-x86-64.so.2",
        "ld-linux-aarch64.so", "ld-linux-aarch64.so.1",
        "ld-linux-armhf.so", "ld-linux-armhf.so.3",
        
        // Linux X11 and graphics
        "libX11.so", "libX11.so.6", "libX11.a",
        "libXext.so", "libXext.so.6", "libXext.a",
        "libXrender.so", "libXrender.so.1", "libXrender.a",
        "libXrandr.so", "libXrandr.so.2", "libXrandr.a",
        "libXinerama.so", "libXinerama.so.1", "libXinerama.a",
        "libXcursor.so", "libXcursor.so.1", "libXcursor.a",
        "libXi.so", "libXi.so.6", "libXi.a",
        "libXxf86vm.so", "libXxf86vm.so.1", "libXxf86vm.a",
        "libGL.so", "libGL.so.1", "libGL.a",
        "libGLU.so", "libGLU.so.1", "libGLU.a",
        "libEGL.so", "libEGL.so.1", "libEGL.a",
        "libGLESv2.so", "libGLESv2.so.2", "libGLESv2.a",
        "libdrm.so", "libdrm.so.2", "libdrm.a",
        "libgbm.so", "libgbm.so.1", "libgbm.a",
        
        // Linux audio
        "libasound.so", "libasound.so.2", "libasound.a",
        "libpulse.so", "libpulse.so.0", "libpulse.a",
        "libpulse-simple.so", "libpulse-simple.so.0", "libpulse-simple.a",
        "libjack.so", "libjack.so.0", "libjack.a",
        
        // Linux network and security
        "libssl.so", "libssl.so.1.1", "libssl.so.3", "libssl.a",
        "libcrypto.so", "libcrypto.so.1.1", "libcrypto.so.3", "libcrypto.a",
        "libcurl.so", "libcurl.so.4", "libcurl.a",
        "libssh2.so", "libssh2.so.1", "libssh2.a",
        
        // Linux desktop integration
        "libgtk-3.so", "libgtk-3.so.0", "libgtk-3.a",
        "libgdk-3.so", "libgdk-3.so.0", "libgdk-3.a",
        "libglib-2.0.so", "libglib-2.0.so.0", "libglib-2.0.a",
        "libgobject-2.0.so", "libgobject-2.0.so.0", "libgobject-2.0.a",
        "libgio-2.0.so", "libgio-2.0.so.0", "libgio-2.0.a",
        "libpango-1.0.so", "libpango-1.0.so.0", "libpango-1.0.a",
        "libcairo.so", "libcairo.so.2", "libcairo.a",
        "libatk-1.0.so", "libatk-1.0.so.0", "libatk-1.0.a",
        "libgdk_pixbuf-2.0.so", "libgdk_pixbuf-2.0.so.0", "libgdk_pixbuf-2.0.a",
        "libfontconfig.so", "libfontconfig.so.1", "libfontconfig.a",
        "libfreetype.so", "libfreetype.so.6", "libfreetype.a",
        "libharfbuzz.so", "libharfbuzz.so.0", "libharfbuzz.a",
        "libpng16.so", "libpng16.so.16", "libpng16.a",
        "libjpeg.so", "libjpeg.so.8", "libjpeg.a",
        
        // macOS/Darwin System Libraries (.dylib for dynamic, .a for static)
        // Core system
        "libSystem.dylib", "libSystem.a",
        "libc.dylib", "libc.a",
        "libm.dylib", "libm.a",
        "libdl.dylib", "libdl.a",
        "libpthread.dylib", "libpthread.a",
        "libresolv.dylib", "libresolv.a",
        "libutil.dylib", "libutil.a",
        "libz.dylib", "libz.a",
        "libbz2.dylib", "libbz2.a",
        "libiconv.dylib", "libiconv.a",
        "libxml2.dylib", "libxml2.a",
        "libxslt.dylib", "libxslt.a",
        "libsqlite3.dylib", "libsqlite3.a",
        "libcurl.dylib", "libcurl.a",
        "libssl.dylib", "libssl.a",
        "libcrypto.dylib", "libcrypto.a",
        
        // macOS frameworks (as dylibs)
        "CoreFoundation.dylib", "CoreFoundation.a",
        "Foundation.dylib", "Foundation.a",
        "AppKit.dylib", "AppKit.a",
        "Cocoa.dylib", "Cocoa.a",
        "Carbon.dylib", "Carbon.a",
        "CoreServices.dylib", "CoreServices.a",
        "CoreGraphics.dylib", "CoreGraphics.a",
        "CoreText.dylib", "CoreText.a",
        "CoreImage.dylib", "CoreImage.a",
        "CoreAnimation.dylib", "CoreAnimation.a",
        "QuartzCore.dylib", "QuartzCore.a",
        "ImageIO.dylib", "ImageIO.a",
        "CoreVideo.dylib", "CoreVideo.a",
        "CoreMedia.dylib", "CoreMedia.a",
        "AVFoundation.dylib", "AVFoundation.a",
        "AudioToolbox.dylib", "AudioToolbox.a",
        "AudioUnit.dylib", "AudioUnit.a",
        "CoreAudio.dylib", "CoreAudio.a",
        "OpenGL.dylib", "OpenGL.a",
        "Metal.dylib", "Metal.a",
        "MetalKit.dylib", "MetalKit.a",
        "IOKit.dylib", "IOKit.a",
        "Security.dylib", "Security.a",
        "SystemConfiguration.dylib", "SystemConfiguration.a",
        "CFNetwork.dylib", "CFNetwork.a",
        "NetworkExtension.dylib", "NetworkExtension.a",
        
        // iOS specific (subset of macOS)
        "UIKit.dylib", "UIKit.a",
        "CoreLocation.dylib", "CoreLocation.a",
        "CoreMotion.dylib", "CoreMotion.a",
        "CoreBluetooth.dylib", "CoreBluetooth.a",
        "GameKit.dylib", "GameKit.a",
        "StoreKit.dylib", "StoreKit.a",
        "MapKit.dylib", "MapKit.a",
        "MessageUI.dylib", "MessageUI.a",
        "AddressBook.dylib", "AddressBook.a",
        "AddressBookUI.dylib", "AddressBookUI.a",
        "EventKit.dylib", "EventKit.a",
        "EventKitUI.dylib", "EventKitUI.a",
        "Photos.dylib", "Photos.a",
        "PhotosUI.dylib", "PhotosUI.a",
        "HealthKit.dylib", "HealthKit.a",
        "WatchKit.dylib", "WatchKit.a",
        "CloudKit.dylib", "CloudKit.a",
        
        // Android System Libraries (.so)
        "libc.so", "libm.so", "libdl.so", "liblog.so",
        "libz.so", "libcutils.so", "libutils.so",
        "libandroid.so", "libandroid_runtime.so",
        "libbinder.so", "libui.so", "libgui.so",
        "libEGL.so", "libGLESv1_CM.so", "libGLESv2.so", "libGLESv3.so",
        "libOpenSLES.so", "libmediandk.so", "libcamera2ndk.so",
        "libjnigraphics.so", "libaaudio.so", "libamidi.so",
        "libneuralnetworks.so", "libvulkan.so",
        
        // FreeBSD System Libraries
        "libc.so", "libc.so.7", "libc.a",
        "libm.so", "libm.so.5", "libm.a",
        "libpthread.so", "libpthread.so.3", "libpthread.a",
        "librt.so", "librt.so.1", "librt.a",
        "libutil.so", "libutil.so.9", "libutil.a",
        "libkvm.so", "libkvm.so.7", "libkvm.a",
        "libprocstat.so", "libprocstat.so.1", "libprocstat.a",
        "libgeom.so", "libgeom.so.1", "libgeom.a",
        "libjail.so", "libjail.so.1", "libjail.a",
        "libdevstat.so", "libdevstat.so.7", "libdevstat.a",
        "libelf.so", "libelf.so.2", "libelf.a",
        "libdwarf.so", "libdwarf.so.3", "libdwarf.a",
        "libexecinfo.so", "libexecinfo.so.1", "libexecinfo.a",
        "libthr.so", "libthr.so.3", "libthr.a",
        "libgcc_s.so", "libgcc_s.so.1",
        "libstdc++.so", "libstdc++.so.6", "libstdc++.a",
        "libcxxrt.so", "libcxxrt.so.1", "libcxxrt.a",
        "libc++.so", "libc++.so.1", "libc++.a",
        
        // OpenBSD System Libraries
        "libc.so", "libc.so.96", "libc.a",
        "libm.so", "libm.so.10", "libm.a",
        "libpthread.so", "libpthread.so.26", "libpthread.a",
        "libutil.so", "libutil.so.13", "libutil.a",
        "libkvm.so", "libkvm.so.18", "libkvm.a",
        "libossaudio.so", "libossaudio.so.7", "libossaudio.a",
        
        // NetBSD System Libraries
        "libc.so", "libc.so.12", "libc.a",
        "libm.so", "libm.so.0", "libm.a",
        "libpthread.so", "libpthread.so.1", "libpthread.a",
        "libutil.so", "libutil.so.7", "libutil.a",
        "libkvm.so", "libkvm.so.7", "libkvm.a",
        "libossaudio.so", "libossaudio.so.1", "libossaudio.a",
        
        // WebAssembly System Libraries (WASI)
        "libc.wasm", "libc.a",
        "libm.wasm", "libm.a",
        "libwasi-emulated-mman.wasm", "libwasi-emulated-mman.a",
        "libwasi-emulated-process-clocks.wasm", "libwasi-emulated-process-clocks.a",
        "libwasi-emulated-getpid.wasm", "libwasi-emulated-getpid.a",
        "libwasi-emulated-signal.wasm", "libwasi-emulated-signal.a",
        "libdl.wasm", "libdl.a",
        "libpthread.wasm", "libpthread.a",
        
        // Emscripten specific
        "libgl.js", "libgl.a",
        "libal.js", "libal.a",
        "libhtml5.js", "libhtml5.a",
        "libembind.js", "libembind.a",
        "libnodefs.js", "libnodefs.a",
        "libproxyfs.js", "libproxyfs.a",
        "libworkerfs.js", "libworkerfs.a",
        "libidbfs.js", "libidbfs.a",
        "libwebgl.js", "libwebgl.a",
        "libwebgpu.js", "libwebgpu.a",
        
        // Solaris/Illumos System Libraries
        "libc.so", "libc.so.1", "libc.a",
        "libm.so", "libm.so.2", "libm.a",
        "libpthread.so", "libpthread.so.1", "libpthread.a",
        "librt.so", "librt.so.1", "librt.a",
        "libsocket.so", "libsocket.so.1", "libsocket.a",
        "libnsl.so", "libnsl.so.1", "libnsl.a",
        "libdl.so", "libdl.so.1", "libdl.a",
        "libkstat.so", "libkstat.so.1", "libkstat.a",
        "libproc.so", "libproc.so.1", "libproc.a",
        "libcontract.so", "libcontract.so.1", "libcontract.a",
        "libscf.so", "libscf.so.1", "libscf.a",
        "libnvpair.so", "libnvpair.so.1", "libnvpair.a",
        "libzfs.so", "libzfs.so.1", "libzfs.a",
        "libzpool.so", "libzpool.so.1", "libzpool.a",
        
        // Haiku System Libraries
        "libroot.so", "libroot.a",
        "libnetwork.so", "libnetwork.a",
        "libbe.so", "libbe.a",
        "libtracker.so", "libtracker.a",
        "libtranslation.so", "libtranslation.a",
        "libmedia.so", "libmedia.a",
        "libgame.so", "libgame.a",
        "libdevice.so", "libdevice.a",
        "libmail.so", "libmail.a",
        "libmidi.so", "libmidi.a",
        "libmidi2.so", "libmidi2.a",
        "libGL.so", "libGL.a",
        "libGLU.so", "libGLU.a"
    };
    
    std::filesystem::path path(libPath);
    std::string filename = path.filename().string();
    
    return systemLibs.find(filename) != systemLibs.end();
}

void LinkDependencies::addRequiredLibrary(const std::string& libName, const LibraryInfo& info) {
    requiredLibraries_.insert(libName);
    libraryInfo_[libName] = info;
}

void LinkDependencies::addLibrarySearchPath(const std::string& path) {
    if (!path.empty()) {
        librarySearchPaths_.insert(path);
    }
}

std::vector<std::string> LinkDependencies::getLinkerFlags() const {
    namespace fs = std::filesystem;

    std::vector<std::string> flags;
    std::set<std::string> libDirs;                               // deduplicated -L paths
    static std::map<std::string, std::string> importLibCache;    // dll path -> import library ("" = none)

    // Everything below judges a library by its own file name, never by the host OS. The old code
    // chose extensions with #if _WIN32 / __linux__ / __APPLE__, which is the host, so a Windows
    // host linking for Linux or Android looked for ".dll.a" files next to a ".so".
    enum class Kind { None, WindowsDll, ElfShared, MachOShared, Archive };

    auto lower = [](std::string s) {
        std::transform(s.begin(), s.end(), s.begin(),
                       [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
        return s;
    };
    auto onlyDigitsAndDots = [](const std::string& s) {
        return !s.empty() && s.find_first_not_of("0123456789.") == std::string::npos;
    };
    // Position of ".so" in "libfoo.so", "libfoo.so.1", "libfoo.so.1.2.3"; npos for anything else.
    auto soPos = [&](const std::string& l) -> std::size_t {
        if (l.size() >= 3 && l.compare(l.size() - 3, 3, ".so") == 0) return l.size() - 3;
        const std::size_t p = l.rfind(".so.");
        if (p != std::string::npos && onlyDigitsAndDots(l.substr(p + 4))) return p;
        return std::string::npos;
    };
    auto kindOf = [&](const std::string& path) -> Kind {
        const std::string l = lower(fs::path(path).filename().string());
        if (l.ends_with(".dll"))            return Kind::WindowsDll;
        if (l.ends_with(".dylib"))          return Kind::MachOShared;
        if (soPos(l) != std::string::npos)  return Kind::ElfShared;
        if (l.ends_with(".a") || l.ends_with(".lib")) return Kind::Archive;   // includes ".dll.a"
        return Kind::None;
    };
    auto isVersionedElf = [&](const std::string& name) {
        const std::string l = lower(fs::path(name).filename().string());
        const std::size_t p = soPos(l);
        return p != std::string::npos && p + 3 < l.size();   // something follows ".so"
    };

    // Name for "-l": directory, extension, "lib" prefix and version suffix removed.
    //   glfw3.dll -> glfw3     libcurl.so.4 -> curl     libcurl.4.dylib -> curl
    //   libpython3.11.so.1.0 -> python3.11   (the old code cut at the first dot and gave python3)
    auto linkName = [&](const std::string& libPath) -> std::string {
        const std::string n = fs::path(libPath).filename().string();
        const std::string l = lower(n);
        std::string stem = n;
        bool dylib = false;
        if      (l.ends_with(".dll.a"))               stem = n.substr(0, n.size() - 6);
        else if (l.ends_with(".dll"))                 stem = n.substr(0, n.size() - 4);
        else if (l.ends_with(".lib"))                 stem = n.substr(0, n.size() - 4);
        else if (l.ends_with(".dylib"))             { stem = n.substr(0, n.size() - 6); dylib = true; }
        else if (soPos(l) != std::string::npos)       stem = n.substr(0, soPos(l));
        else if (l.ends_with(".a"))                   stem = n.substr(0, n.size() - 2);

        if (dylib) {   // libfoo.4.5.dylib: the version sits before the extension
            for (;;) {
                const std::size_t dot = stem.rfind('.');
                if (dot == std::string::npos || dot + 1 >= stem.size()) break;
                if (stem.find_first_not_of("0123456789", dot + 1) != std::string::npos) break;
                stem.erase(dot);
            }
        }
        if (stem.size() > 3 && lower(stem.substr(0, 3)) == "lib") stem.erase(0, 3);
        return stem;
    };

    // A Windows DLL needs an import library next to it for -l-style linking. Import libraries are
    // named in several ways, and a plain libfoo.a is a STATIC library, never a stand-in for the DLL:
    //   glfw3.dll        -> libglfw3dll.a  (libglfw3.a beside it is the static build)
    //   avformat-62.dll  -> libavformat.dll.a, in ../lib   (the version is not in the import library's name)
    //   libcurl.dll      -> libcurl.lib
    auto findImportLibrary = [&](const std::string& dllPath) -> std::string {
        if (auto c = importLibCache.find(dllPath); c != importLibCache.end()) return c->second;

        const std::string base = linkName(dllPath);

        // "avformat-62" -> "avformat", "crypto-3-x64" -> "crypto": drop trailing -<digits> / -<arch> parts.
        std::string unversioned = base;
        for (;;) {
            const std::size_t dash = unversioned.rfind('-');
            if (dash == std::string::npos || dash == 0) break;
            const std::string tail = lower(unversioned.substr(dash + 1));
            if (tail == "x64" || tail == "x86" || tail == "x32" || tail == "arm64" ||
                (!tail.empty() && tail.find_first_not_of("0123456789") == std::string::npos)) {
                unversioned.erase(dash);
            } else {
                break;
            }
        }

        std::vector<std::string> names = { base };
        if (unversioned != base) names.push_back(unversioned);

        // Most specific first: MinGW import libraries, then MSVC ones. Static ".a" archives are skipped.
        std::vector<std::string> files;
        for (const auto& n : names) {
            files.insert(files.end(), { "lib" + n + ".dll.a", n + ".dll.a",
                                        "lib" + n + "dll.a",  n + "dll.a" });
        }
        for (const auto& n : names) {
            files.insert(files.end(), { n + ".lib", "lib" + n + ".lib", n + "dll.lib" });
        }

        const fs::path dllDir = fs::path(dllPath).parent_path();
        const std::vector<fs::path> dirs = { dllDir, dllDir.parent_path() / "lib", dllDir.parent_path() / "libs" };

        std::string found;
        std::error_code ec;
        for (const auto& f : files) {
            for (const auto& d : dirs) {
                const fs::path cand = d / f;
                if (fs::is_regular_file(cand, ec)) { found = cand.string(); break; }
            }
            if (!found.empty()) break;
        }
        importLibCache[dllPath] = found;
        return found;
    };

    // "-l" form for a library we only know by name.
    auto nameFlag = [&](const std::string& name) -> std::string {
        // A versioned runtime library (libcurl.so.4, libz.so.1): ask the linker for that exact file.
        // "-lcurl" only works when the -dev package has installed the unversioned libcurl.so link.
        // ld and lld accept -l:<file>; Mach-O's ld64 does not, and does not use .so names anyway.
        if (isVersionedElf(name)) return "-l:" + fs::path(name).filename().string();
        return "-l" + linkName(name);
    };

    for (const auto& libName : requiredLibraries_) {
        auto it = libraryInfo_.find(libName);

        // 1. Custom linker flags win (user override).
        if (it != libraryInfo_.end() && !it->second.linkerFlags.empty()) {
            flags.insert(flags.end(), it->second.linkerFlags.begin(), it->second.linkerFlags.end());
            continue;
        }

        const std::string libPath = (it != libraryInfo_.end()) ? it->second.path : std::string();

        // 2. No path: a bare or system library name (glfw3.dll, libcurl.so.4, log, android, vulkan).
        if (libPath.empty()) {
            flags.push_back(nameFlag(libName));
            continue;
        }

        // 3. Explicit path.
        std::error_code ec;
        const bool exists = fs::is_regular_file(libPath, ec);

        switch (kindOf(libPath)) {
            case Kind::WindowsDll: {
                const std::string imp = findImportLibrary(libPath);
                if (!imp.empty()) {
                    flags.push_back(imp);                                   // e.g. libglfw3.dll.a
                    libDirs.insert(fs::path(imp).parent_path().string());
                } else if (exists) {
                    flags.push_back(libPath);                               // MinGW ld / lld link a DLL directly
                } else {
                    flags.push_back(nameFlag(libPath));
                }
                break;
            }
            case Kind::ElfShared:
            case Kind::MachOShared:
                // Shared objects need no import library: link the file we were given. This also works
                // when only libfoo.so.1 exists (no libfoo.so symlink) and when cross-linking.
                flags.push_back(exists ? libPath : nameFlag(libPath));
                break;
            case Kind::Archive:
            case Kind::None:
                flags.push_back(libPath);                                   // static library: link directly
                break;
        }
    }

    // Search paths registered through addLibrarySearchPath() were collected but never emitted.
    for (const auto& dir : librarySearchPaths_) {
        if (!dir.empty()) libDirs.insert(dir);
    }

    for (const auto& dir : libDirs) {
        flags.push_back("-L" + dir);
    }

    return flags;
}

bool LinkDependencies::hasLibrary(const std::string& libName) const {
    return requiredLibraries_.find(libName) != requiredLibraries_.end();
}

void LinkDependencies::clear() {
    requiredLibraries_.clear();
    libraryInfo_.clear();
    librarySearchPaths_.clear();
}

std::vector<std::string> LinkDependencies::getRequiredLibraries() const {
    return std::vector<std::string>(requiredLibraries_.begin(), requiredLibraries_.end());
}

const LinkDependencies::LibraryInfo* LinkDependencies::getLibraryInfo(const std::string& libName) const {
    auto it = libraryInfo_.find(libName);
    return (it != libraryInfo_.end()) ? &it->second : nullptr;
}

// Platform detection implementation
PlatformInfo::Platform PlatformInfo::getCurrentPlatform() {
#ifdef _WIN32
    return Windows;
#elif defined(__ANDROID__)
    return Android;
#elif defined(__APPLE__)
    #if TARGET_OS_IPHONE
        return iOS;
    #else
        return MacOS;
    #endif
#elif defined(__linux__)
    return Linux;
#elif defined(__FreeBSD__)
    return FreeBSD;
#elif defined(__EMSCRIPTEN__)
    return WebAssembly;
#else
    return Unknown;
#endif
}

PlatformInfo::Architecture PlatformInfo::getCurrentArchitecture() {
#if defined(_M_X64) || defined(__x86_64__)
    return x86_64;
#elif defined(_M_IX86) || defined(__i386__)
    return x86;
#elif defined(_M_ARM64) || defined(__aarch64__)
    return ARM64;
#elif defined(_M_ARM) || defined(__arm__)
    return ARM;
#elif defined(__mips__)
    return MIPS;
#elif defined(__riscv)
    return RISC_V;
#elif defined(__EMSCRIPTEN__)
    return WebAsm;
#else
    return UnknownArch;
#endif
}

bool PlatformInfo::isUnixLike() {
    auto platform = getCurrentPlatform();
    return platform == Linux || platform == MacOS || platform == FreeBSD || platform == Android;
}

bool PlatformInfo::isApple() {
    auto platform = getCurrentPlatform();
    return platform == MacOS || platform == iOS;
}

std::string PlatformInfo::getPlatformString() {
    switch (getCurrentPlatform()) {
        case Windows: return "windows";
        case Linux: return "linux";
        case MacOS: return "macos";
        case Android: return "android";
        case iOS: return "ios";
        case FreeBSD: return "freebsd";
        case WebAssembly: return "wasm";
        default: return "unknown";
    }
    return "unknown";
}

std::string PlatformInfo::getArchString() {
    switch (getCurrentArchitecture()) {
        case x86: return "x86";
        case x86_64: return "x86_64";
        case ARM: return "ARM";
        case ARM64: return "ARM64";
        case MIPS: return "MIPS";
        case RISC_V: return "RISC-V";
        case WebAsm: return "WebAssembly";
        default: return "Unknown";
    }
    return "Unknown";
}

}