# Manifest of third-party headers used to stress the extern importer.
# Read by ..\fetch_headers.ps1 (download) and ..\stress.ps1 (test). Paths are relative to this folder.
#   Repo/Ref   GitHub repository and a tag (pinned) - or a branch name (not pinned)
#   Files      Remote = path inside the repository, Local = path under third_party
#   Entry      main header(s) to feed to the importer
#   Defines    extra -D macros for ffi_dump only (the engine cannot pass defines from an .os file)
@{
    Headers = @(
        @{ Name = 'glfw'; Repo = 'glfw/glfw'; Ref = '3.4'
           Notes   = 'C. 300+ macros, callbacks, structs by value, <GL/gl.h> include'
           Entry   = @('glfw/GLFW/glfw3.h'); Defines = @('GLFW_INCLUDE_NONE')
           Files   = @(@{ Remote = 'include/GLFW/glfw3.h'; Local = 'glfw/GLFW/glfw3.h' },
                       @{ Remote = 'LICENSE.md';           Local = 'glfw/LICENSE.md' }) },

        @{ Name = 'cjson'; Repo = 'DaveGamble/cJSON'; Ref = 'v1.7.18'
           Notes   = 'C. Small API, function-pointer hooks struct, CJSON_PUBLIC macros'
           Entry   = @('cjson/cJSON.h'); Defines = @()
           Files   = @(@{ Remote = 'cJSON.h'; Local = 'cjson/cJSON.h' },
                       @{ Remote = 'LICENSE'; Local = 'cjson/LICENSE' }) },

        @{ Name = 'lua'; Repo = 'lua/lua'; Ref = 'v5.4.7'
           Notes   = 'C. Macro-heavy (LUA_API), callbacks, lua_State opaque, anonymous union in luaL_Buffer'
           Entry   = @('lua/lua.h', 'lua/lauxlib.h'); Defines = @()
           Files   = @(@{ Remote = 'lua.h';     Local = 'lua/lua.h' },
                       @{ Remote = 'luaconf.h'; Local = 'lua/luaconf.h' },
                       @{ Remote = 'lauxlib.h'; Local = 'lua/lauxlib.h' },
                       @{ Remote = 'lualib.h';  Local = 'lua/lualib.h' }) },

        @{ Name = 'vulkan'; Repo = 'KhronosGroup/Vulkan-Headers'; Ref = 'v1.3.290'
           Notes   = 'C. ~1000 structs, unions, bitfields, 64-bit flag constants, umbrella header, cross-directory includes (vk_video/)'
           Entry   = @('vulkan/include/vulkan/vulkan.h'); Defines = @()
           Files   = @(@{ Remote = 'include/vulkan/vulkan.h';      Local = 'vulkan/include/vulkan/vulkan.h' },
                       @{ Remote = 'include/vulkan/vulkan_core.h'; Local = 'vulkan/include/vulkan/vulkan_core.h' },
                       @{ Remote = 'include/vulkan/vk_platform.h'; Local = 'vulkan/include/vulkan/vk_platform.h' },
                       @{ Remote = 'include/vk_video/vulkan_video_codec_h264std.h';        Local = 'vulkan/include/vk_video/vulkan_video_codec_h264std.h' },
                       @{ Remote = 'include/vk_video/vulkan_video_codec_h264std_decode.h'; Local = 'vulkan/include/vk_video/vulkan_video_codec_h264std_decode.h' },
                       @{ Remote = 'include/vk_video/vulkan_video_codec_h264std_encode.h'; Local = 'vulkan/include/vk_video/vulkan_video_codec_h264std_encode.h' },
                       @{ Remote = 'include/vk_video/vulkan_video_codec_h265std.h';        Local = 'vulkan/include/vk_video/vulkan_video_codec_h265std.h' },
                       @{ Remote = 'include/vk_video/vulkan_video_codec_h265std_decode.h'; Local = 'vulkan/include/vk_video/vulkan_video_codec_h265std_decode.h' },
                       @{ Remote = 'include/vk_video/vulkan_video_codec_h265std_encode.h'; Local = 'vulkan/include/vk_video/vulkan_video_codec_h265std_encode.h' },
                       @{ Remote = 'include/vk_video/vulkan_video_codec_av1std.h';         Local = 'vulkan/include/vk_video/vulkan_video_codec_av1std.h' },
                       @{ Remote = 'include/vk_video/vulkan_video_codec_av1std_decode.h';  Local = 'vulkan/include/vk_video/vulkan_video_codec_av1std_decode.h' },
                       @{ Remote = 'include/vk_video/vulkan_video_codecs_common.h';        Local = 'vulkan/include/vk_video/vulkan_video_codecs_common.h' },
                       @{ Remote = 'LICENSE.md'; Local = 'vulkan/LICENSE.md' }) },

        @{ Name = 'imgui'; Repo = 'ocornut/imgui'; Ref = 'v1.91.5'
           Notes   = 'C++. Namespaces, classes, templates, default args. Functions have C++ linkage, so only structs/enums/constants are expected'
           Entry   = @('imgui/imgui.h'); Defines = @()
           Files   = @(@{ Remote = 'imgui.h';      Local = 'imgui/imgui.h' },
                       @{ Remote = 'imconfig.h';   Local = 'imgui/imconfig.h' },
                       @{ Remote = 'LICENSE.txt';  Local = 'imgui/LICENSE.txt' }) },

        @{ Name = 'stb'; Repo = 'nothings/stb'; Ref = 'master'
           Notes   = 'C, header-only (declarations only without STB_IMAGE_IMPLEMENTATION). Branch ref: NOT pinned'
           Entry   = @('stb/stb_image.h'); Defines = @()
           Files   = @(@{ Remote = 'stb_image.h'; Local = 'stb/stb_image.h' },
                       @{ Remote = 'LICENSE';     Local = 'stb/LICENSE' }) }
    )
}
