-- Change this one value when upgrading LLVM.
-- It must match the files in dependencies/llvm (libLLVM-<version>.dll.a / .dll)
llvm_version = "23"

-- MSYS2 environment to pull LLVM from (override with the MSYS2_ROOT env var).
-- Packages named mingw-w64-x86_64-* install into C:/msys64/mingw64 (legacy msvcrt.dll runtime).
-- Packages named mingw-w64-ucrt-x86_64-* install into C:/msys64/ucrt64 (UCRT runtime).
-- Use ucrt64: the exe and libLLVM must share ONE C runtime, otherwise memory
-- allocated inside LLVM and freed in the exe corrupts the heap.
-- Install with: pacman -S mingw-w64-ucrt-x86_64-llvm mingw-w64-ucrt-x86_64-gcc
msys_root = os.getenv("MSYS2_ROOT") or "C:/msys64/ucrt64"

-- Release folder extras. Files in the repo root that are copied next to Osengine.exe,
-- so the bin/<cfg> folder can be zipped and shipped as it is.
release_files = { "LICENSE", "THIRD_PARTY.md", "README.md" }

-- Set to true to also ship docs/examples (can be large: tests, benchmarks, saved outputs).
ship_examples = false

-- Set to true to ship a smaller llvm-mingw: skips clangd, clang-tidy, clang-format, lldb*,
-- llvm-cov/profdata/pdbutil, make, widl, gendef, sanitizer/fuzzer runtimes (libclang_rt.*), and the i686 / aarch64 / armv7 / arm64ec
-- wrappers and sysroots, and the LLDB python folder (x86_64 Windows linking is kept). Delete bin/<cfg>/toolchain before
-- rebuilding (robocopy /MIR does not remove files that are already there), then test --make.
slim_toolchain = true

-- Copies the needed LLVM files from MSYS2 into dependencies/llvm,
-- but only the pieces that are missing. Runs when you run premake5.
local function sync_llvm()
    if os.host() ~= "windows" then return end

    local dest = path.translate(_SCRIPT_DIR .. "/dependencies/llvm", "\\")
    local src  = path.translate(msys_root, "\\")

    local dllA = "libLLVM-" .. llvm_version .. ".dll.a"
    local dll  = "libLLVM-" .. llvm_version .. ".dll"

    -- If the cached copy came from a different MSYS2 environment (e.g. switching
    -- mingw64 -> ucrt64), wipe it so stale headers/libs/DLLs are not reused.
    local marker = dest .. "\\.msys_source"
    if os.isdir(src) and os.isdir(dest) then
        local f = io.open(marker, "r")
        local prev = f and f:read("*l") or nil
        if f then f:close() end
        if prev ~= src then
            print("LLVM source changed (" .. tostring(prev) .. " -> " .. src .. "), clearing dependencies/llvm ...")
            os.execute('rmdir /S /Q "' .. dest .. '"')
        end
    end

    local needInclude = not os.isdir(dest .. "\\include\\llvm")
                     or not os.isdir(dest .. "\\include\\llvm-c")
    local needLib = not os.isfile(dest .. "\\lib\\" .. dllA)
    local needBin = not os.isfile(dest .. "\\bin\\" .. dll)

    if not os.isdir(src) then
        -- Only complain if something is actually missing; otherwise the
        -- existing copies in dependencies/llvm are fine to use as-is.
        if needInclude or needLib or needBin then
            print("WARNING: MSYS2 not found at " .. src .. " - cannot copy LLVM files.")
        end
        return
    end

    if needInclude or needLib or needBin then
        print("Copying missing LLVM " .. llvm_version .. " files from " .. src .. " ...")
    end

    -- robocopy exit codes below 8 mean success
    local function robo(from, to, extra)
        os.mkdir(to)
        os.execute('robocopy "' .. from .. '" "' .. to .. '" ' .. extra .. " /NFL /NDL /NJH /NJS /NP >nul")
    end

    if needInclude then
        robo(src .. "\\include\\llvm",   dest .. "\\include\\llvm",   "/E")
        robo(src .. "\\include\\llvm-c", dest .. "\\include\\llvm-c", "/E")
    end

    if needLib then
        robo(src .. "\\lib", dest .. "\\lib", dllA)
    end

    if needBin then
        robo(src .. "\\bin", dest .. "\\bin", dll)
    end

    -- Always refresh the runtime DLLs so they match the LLVM build.
    -- robocopy skips files that are already identical, so this is cheap.
    robo(src .. "\\bin", dest .. "\\bin",
        "libzstd.dll zlib1.dll libxml2-*.dll libffi-*.dll libstdc++-6.dll" ..
        " libgcc_s_seh-1.dll libwinpthread-1.dll libiconv-2.dll liblzma-5.dll")

    if not os.isfile(dest .. "\\lib\\" .. dllA) or not os.isfile(dest .. "\\bin\\" .. dll) then
        print("WARNING: " .. dllA .. " / " .. dll .. " not found in MSYS2. " ..
              "Check 'pacman -Q mingw-w64-ucrt-x86_64-llvm' and llvm_version.")
    else
        os.mkdir(dest)
        local f = io.open(marker, "w")
        if f then f:write(src, "\n") f:close() end
    end
end

-- Copies shaderc_shared.dll (GLSL -> SPIR-V compiler used by Vulkan.os) from the installed
-- Vulkan SDK into dependencies/vk, but only if it is missing. The SDK installer sets the
-- VULKAN_SDK env var (e.g. C:\VulkanSDK\1.4.xxx.x); override the lookup with it if needed.
local function sync_vulkan()
    if os.host() ~= "windows" then return end

    local dest = path.translate(_SCRIPT_DIR .. "/dependencies/vk", "\\")
    local dll  = dest .. "\\shaderc_shared.dll"
    if os.isfile(dll) then return end

    local sdk = os.getenv("VULKAN_SDK")
    if not sdk or not os.isfile(sdk .. "\\Bin\\shaderc_shared.dll") then
        print("WARNING: shaderc_shared.dll not found. Install the Vulkan SDK (vulkan.lunarg.com) " ..
              "or copy shaderc_shared.dll into dependencies/vk. Vulkan shader compiling will not work without it.")
        return
    end

    print("Copying shaderc_shared.dll from " .. sdk .. " ...")
    os.mkdir(dest)
    os.copyfile(sdk .. "\\Bin\\shaderc_shared.dll", dll)
end

sync_llvm()
sync_vulkan()

workspace "OmniScript++"
    configurations { "Debug", "Release" }
    architecture "x64"

    outputdir = "%{cfg.buildcfg}-%{cfg.system}-%{cfg.architecture}"

    filter "configurations:Debug"
        defines { "DEBUG" }
        symbols "On"
        optimize "Off"

    filter "configurations:Release"
        defines { "NDEBUG" }
        optimize "On"

    filter { "configurations:Debug", "system:not windows", "toolset:gcc or clang" }
        buildoptions { "-fsanitize=address", "-fno-omit-frame-pointer" }
        linkoptions  { "-fsanitize=address" }

    filter { "configurations:Debug", "system:windows", "toolset:clang" }
        buildoptions { "-fsanitize=address", "-fno-omit-frame-pointer" }
        linkoptions  { "-fsanitize=address" }

    filter {}

project "Osengine"
    kind "ConsoleApp"
    language "C++"
    cppdialect "C++23"
    targetdir ("bin/" .. outputdir)
    objdir ("bin-int/" .. outputdir)

    local std_src = path.translate(_SCRIPT_DIR .. "/standard", "\\")
    local dep_src = path.translate(_SCRIPT_DIR .. "/dependencies", "\\")
    local tc_src  = path.translate(_SCRIPT_DIR .. "/dependencies/toolchain/llvm-mingw", "\\")
    local tc_slim = slim_toolchain
        and (" /XF clangd.exe clang-tidy.exe clang-format.exe lldb*.exe llvm-cov.exe llvm-profdata.exe"
          .. " llvm-pdbutil.exe mingw32-make.exe widl.exe gendef.exe i686-*.exe aarch64-*.exe armv7-*.exe"
          .. " liblldb.dll libpython3*.dll"
          .. " libclang_rt.asan* libclang_rt.tsan* libclang_rt.msan* libclang_rt.lsan* libclang_rt.ubsan*"
          .. " libclang_rt.dfsan* libclang_rt.hwasan* libclang_rt.fuzzer* libclang_rt.memprof* libclang_rt.xray*"
          .. " libclang_rt.scudo* libclang_rt.rtsan* libclang_rt.nsan* libclang_rt.gwp_asan*"
          .. " arm64ec-*.exe *uwp*.exe"
          .. " /XD i686-w64-mingw32 aarch64-w64-mingw32 armv7-w64-mingw32 arm64ec-w64-mingw32"
          .. " '" .. tc_src .. "\\python'")
        or ""

    files { "src/**.cpp" }

    includedirs {
        "include",
        "dependencies/llvm/include",
        "dependencies/zlib",
        "dependencies/libcurl/include"
    }

    libdirs { "dependencies/llvm/lib" }

    links {
        "LLVM-" .. llvm_version,
        "pthread",
        "quadmath",
        "zlib"
    }

    filter "system:not windows"
        links { "curl" }

    filter "system:windows"
        defines { "PLATFORM_WINDOWS" }
        systemversion "latest"
        -- buildoptions { "-mno-stack-arg-probe" }
        linkoptions { "-Wl,--stack,8388608" }

        -- libcurl: the release x64 DLL is used for both configurations
        libdirs { "dependencies/libcurl/lib/dll-release-x64" }
        links { "libcurl" }

        -- No explicit "ucrt"/"msvcrt" links: the ucrt64 toolchain already links
        -- UCRT, and naming both pulls two C runtimes into the exe.

        postbuildcommands {
            "powershell -Command \"if (-not (Test-Path -Path 'bin/%{cfg.buildcfg}-%{cfg.system}-%{cfg.architecture}')) { New-Item -ItemType Directory -Force -Path 'bin/%{cfg.buildcfg}-%{cfg.system}-%{cfg.architecture}' }\"",
            "powershell -Command \"Copy-Item 'dependencies/llvm/bin/*.dll' -Destination 'bin/%{cfg.buildcfg}-%{cfg.system}-%{cfg.architecture}' -Force\"",
            -- shaderc_shared.dll must sit next to the exe (shaderc.os loads it by bare name)
            "powershell -Command \"if (Test-Path 'dependencies/vk/shaderc_shared.dll') { Copy-Item 'dependencies/vk/shaderc_shared.dll' -Destination 'bin/%{cfg.buildcfg}-%{cfg.system}-%{cfg.architecture}' -Force } else { Write-Warning 'shaderc_shared.dll missing in dependencies/vk' }\"",
            -- standard/ travels with the exe so findToolchainRoot() finds it at
            -- exe.parent_path()/standard wherever bin/ is moved. /MIR also deletes files
            -- removed from the source. robocopy exits 0-7 on success, 8+ on failure,
            -- so mask the low codes or every successful copy would fail the build.
            -- No "$" in the command: make would expand $LASTEXITCODE as its own variable.
            "powershell -NoProfile -Command \"robocopy '" .. std_src .. "' 'bin/%{cfg.buildcfg}-%{cfg.system}-%{cfg.architecture}/standard' /MIR /NFL /NDL /NJH /NJS /NP; if ((Get-Variable LASTEXITCODE -ValueOnly) -ge 8) { exit 1 } else { exit 0 }\"",
            -- Runtime DLLs of dependencies/ (glfw, stb, libcurl, ...) keep their relative layout
            -- under bin/<cfg>/dependencies so extern paths like "dependencies/glfw/.../glfw3.dll"
            -- still resolve (relative to the toolchain root). Only *.dll are copied; headers,
            -- import libs, the (already flattened) llvm folder, dependencies/toolchain and the OpenAL
            -- settings GUI (alsoft-config, Qt5 DLLs) are skipped
            -- (llvm-mingw is copied separately below; jdk/android are downloaded by the engine on demand).
            "powershell -NoProfile -Command \"robocopy '" .. dep_src .. "' 'bin/%{cfg.buildcfg}-%{cfg.system}-%{cfg.architecture}/dependencies' *.dll /S /XD llvm include toolchain alsoft-config /NFL /NDL /NJH /NJS /NP; if ((Get-Variable LASTEXITCODE -ValueOnly) -ge 8) { exit 1 } else { exit 0 }\"",
            -- Bundled linker toolchain (llvm-mingw) -> bin/<cfg>/toolchain, used by --make before PATH.
            -- Skipped when dependencies/toolchain/llvm-mingw is absent (PATH linkers still work).
            "powershell -NoProfile -Command \"if (Test-Path '" .. tc_src .. "') { robocopy '" .. tc_src .. "' 'bin/%{cfg.buildcfg}-%{cfg.system}-%{cfg.architecture}/toolchain' /MIR" .. tc_slim .. " /NFL /NDL /NJH /NJS /NP; if ((Get-Variable LASTEXITCODE -ValueOnly) -ge 8) { exit 1 } else { exit 0 } }\"",
            -- libcurl.dll must sit next to the exe
            "powershell -NoProfile -Command \"Copy-Item 'dependencies/libcurl/lib/dll-release-x64/libcurl.dll' -Destination 'bin/%{cfg.buildcfg}-%{cfg.system}-%{cfg.architecture}' -Force\""
        }

        -- Docs, license and third-party notices for the release folder.
        -- No "$" in these commands (make would expand it), so each file gets its own command.
        local out_dir = "bin/%{cfg.buildcfg}-%{cfg.system}-%{cfg.architecture}"
        local docs_src = path.translate(_SCRIPT_DIR .. "/docs", "\\")

        -- docs/ -> bin/<cfg>/docs (/MIR keeps it in step; examples skipped unless ship_examples)
        local xd = ship_examples and "" or " /XD examples"
        postbuildcommands {
            "powershell -NoProfile -Command \"if (Test-Path '" .. docs_src .. "') { robocopy '" .. docs_src .. "' '" .. out_dir .. "/docs' /MIR" .. xd .. " /NFL /NDL /NJH /NJS /NP; if ((Get-Variable LASTEXITCODE -ValueOnly) -ge 8) { exit 1 } else { exit 0 } } else { Write-Warning 'docs folder missing' }\""
        }

        -- LICENSE, THIRD_PARTY.md, README.md -> bin/<cfg>
        for _, name in ipairs(release_files) do
            postbuildcommands {
                "powershell -NoProfile -Command \"if (Test-Path '" .. name .. "') { Copy-Item '" .. name .. "' -Destination '" .. out_dir .. "' -Force } else { Write-Warning '" .. name .. " missing in repo root' }\""
            }
        end

    filter {}

project "zlib"
    kind "StaticLib"
    language "C"
    targetdir ("bin-int/" .. outputdir .. "/lib")
    objdir ("bin-int/" .. outputdir .. "/zlib")
    files { "dependencies/zlib/*.c", "dependencies/zlib/*.h" }
    warnings "Off"