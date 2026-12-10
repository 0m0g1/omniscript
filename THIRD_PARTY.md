# Third-party software

OmniScript itself is released under MIT-0 (see `LICENSE`). The repository and
its releases also bundle or link the third-party components below, which keep
their own licenses. Those licenses are not changed by OmniScript's license.

The bundled folders are `dependencies/` (listed in `deps.json`). The license
column is the upstream project's usual license; **the license file inside each
`dependencies/<name>/` folder is the authority.** Entries marked TODO need
checking before release.

| Component | Used for | Upstream license | Notes |
|---|---|---|---|
| ffmpeg | `CFfmpeg` (audio/video) | LGPL-2.1-or-later, or GPL if built with GPL components | Depends on how your copy was built. TODO: record the configure flags. |
| glad | `COpenGL` loader | MIT (generator); generated output is not restricted | Khronos API specs/headers it embeds are Apache-2.0. TODO: confirm. |
| glfw | `CGlfw` (windows, input) | zlib/libpng | |
| libcurl | `CCurl` (HTTP client) | curl license (MIT-style) | |
| llvm (incl. libclang) | JIT, AOT, header import | Apache-2.0 with LLVM Exceptions | |
| lunasvg | SVG rendering | MIT | |
| miniaudio | audio | Public domain (Unlicense) or MIT-0 | |
| omivideo | TODO | TODO | Is this your own code or third-party? |
| openal-soft | `COpenAL` (audio) | LGPL-2.0-or-later | See "LGPL components". |
| openssl | `CSsl` (TLS) | Apache-2.0 (3.x); OpenSSL/SSLeay license (1.1.1 and older) | TODO: record the version. |
| quest | TODO | TODO | |
| sqlite | `CSqlite` (database) | Public domain | |
| stb | image/font helpers | Public domain or MIT (dual) | |
| toolchain | TODO | TODO | Lists its own components? Check each. |
| vk (Vulkan headers) | `CVulkan` | Apache-2.0 (some files MIT) | Vulkan loader, if bundled, is Apache-2.0. |
| webp (libwebp) | image decoding | BSD-3-Clause | |

## LGPL components (ffmpeg, openal-soft)

If you distribute OmniScript binaries that include these libraries:
- Keep their license texts with the binaries.
- Link them dynamically (the shipped `.dll` / `.so` files), so users can replace them with their own build.
- Provide, or point to, the corresponding source for the exact version you ship.

If ffmpeg was built with GPL-only components (for example x264), the GPL
applies to that build; say so here and in the release notes.

## Before release

1. Make sure each `dependencies/<name>/` folder contains its upstream license file; copy it in if missing.
2. Fill in the TODO rows (versions, `omivideo`, `quest`, `toolchain`).
3. Put these notices into the release archive too, not just the repo.

This file is informational, not legal advice.
