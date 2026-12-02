# third_party - headers for stress-testing the extern importer

Real-world headers, vendored unmodified so the tests work offline. Re-download or add more with `..\fetch_headers.ps1`.
Versions and file lists are in `headers.psd1`.

| Folder | Source | Version | License |
|---|---|---|---|
| glfw | github.com/glfw/glfw | 3.4 | zlib/libpng |
| cjson | github.com/DaveGamble/cJSON | v1.7.18 | MIT |
| lua | github.com/lua/lua | v5.4.7 | MIT |
| vulkan | github.com/KhronosGroup/Vulkan-Headers | v1.3.290 | Apache-2.0 / MIT (see LICENSE.md) |
| imgui | github.com/ocornut/imgui | v1.91.5 | MIT |
| stb | github.com/nothings/stb (stb_image.h) | master at download time | MIT / public domain |

Each library's license file sits next to its headers.
