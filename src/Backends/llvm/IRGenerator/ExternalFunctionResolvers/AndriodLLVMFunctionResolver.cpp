#include <omniscript/Backends/LLVM/IRGenerator.h>
#include <omniscript/Backends/LLVM/LLVMExternalFunctionResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/AndroidLLVMResolver.h>

#include <cctype>
#include <string>
#include <string_view>
#include <unordered_set>

namespace Omniscript {

namespace {

bool startsWith(const std::string& s, std::string_view prefix) {
    return s.size() >= prefix.size() && s.compare(0, prefix.size(), prefix) == 0;
}

// "gl", "egl" and "vk" count only when an upper-case letter follows (glClear, eglSwapBuffers,
// vkCreateInstance). A plain prefix test also matched glob, globfree, global, vkey ...
bool hasApiPrefix(const std::string& s, std::string_view prefix) {
    return s.size() > prefix.size() && startsWith(s, prefix) &&
           std::isupper(static_cast<unsigned char>(s[prefix.size()])) != 0;
}

struct PrefixLibrary {
    std::string_view prefix;
    std::string_view library;   // name for -l, without "lib" and ".so"
};

// NDK system libraries, chosen by symbol prefix. Every entry is an NDK stable API.
constexpr PrefixLibrary kPrefixLibraries[] = {
    { "__android_log_",   "log"            },   // liblog
    { "ANativeWindow_",   "android"        },
    { "ANativeActivity_", "android"        },
    { "AAsset",           "android"        },   // AAssetManager_*, AAssetDir_*, AAsset_*
    { "AConfiguration_",  "android"        },
    { "ALooper_",         "android"        },
    { "AInputQueue_",     "android"        },
    { "AInputEvent_",     "android"        },
    { "AMotionEvent_",    "android"        },
    { "AKeyEvent_",       "android"        },
    { "ASensor",          "android"        },   // ASensorManager_*, ASensorEventQueue_*, ASensor_*
    { "AChoreographer_",  "android"        },
    { "ASharedMemory_",   "android"        },
    { "AAudio",           "aaudio"         },   // API 26+
    { "ANeuralNetworks",  "neuralnetworks" },
    { "AMedia",           "mediandk"       },
    { "AImageReader_",    "mediandk"       },
    { "AImage_",          "mediandk"       },   // not AImageDecoder_*, which lives in libjnigraphics
    { "ACamera",          "camera2ndk"     },
};

} // anonymous namespace

llvm::Function* AndroidResolver::resolve(IRGenerator& generator, const std::string& name,
                                         llvm::FunctionType* funcType, LinkDependencies& deps) {
    // Whether the build targets Android is decided by the caller, which only asks this resolver
    // for Android targets. The host OS says nothing about the target when cross-compiling
    // (Windows -> Android), so it must not gate anything here.
    const std::string requiredLib = getRequiredLibrary(name);
    if (requiredLib.empty()) {
        return nullptr; // Not a known Android / NDK function
    }

    // Reuse an existing declaration instead of creating "name.1".
    llvm::Module* module = generator.getCurrentModule();
    llvm::Function* func = module->getFunction(name);
    if (!func) {
        func = llvm::Function::Create(funcType, llvm::Function::ExternalLinkage, name, module);
    }

    // Bionic ("c") is always linked; everything else becomes a -l<lib> flag.
    if (requiredLib != "c") {
        LinkDependencies::LibraryInfo info;
        info.name = requiredLib;
        info.isSystemLib = true;
        deps.addRequiredLibrary(requiredLib, info);
    }

    return func;
}

bool AndroidResolver::isAndroidFunction(const std::string& name) {
    return !getRequiredLibrary(name).empty();
}

bool AndroidResolver::isBionicFunction(const std::string& name) {
    static const std::unordered_set<std::string> bionicFunctions = {
        "__android_log_print", "__android_log_write", "__android_log_vprint",
        "__system_property_get", "__system_property_find",
        "arc4random", "arc4random_uniform", "arc4random_buf",
        "getauxval", "pthread_gettid_np"
    };
    return bionicFunctions.find(name) != bionicFunctions.end();
}

bool AndroidResolver::isJNIFunction(const std::string& name) {
    return startsWith(name, "JNI_") || startsWith(name, "Java_");
}

std::string AndroidResolver::getRequiredLibrary(const std::string& name) {
    // JNI entry points are defined by the app, not imported.
    if (isJNIFunction(name)) return "";

    // The prefix table comes before the bionic list: __android_log_print is in both, and it
    // needs -llog.
    for (const auto& entry : kPrefixLibraries) {
        if (startsWith(name, entry.prefix)) return std::string(entry.library);
    }

    if (hasApiPrefix(name, "egl")) return "EGL";
    if (hasApiPrefix(name, "vk"))  return "vulkan";   // API 24+
    if (hasApiPrefix(name, "gl"))  return "GLESv2";
    if (name == "slCreateEngine")  return "OpenSLES";

    if (isBionicFunction(name) || startsWith(name, "android_")) return "c";

    return "";
}

} // namespace Omniscript