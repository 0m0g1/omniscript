// standard/1/platform/android/c/surfacegen.os  (Android overlay of standard/1/c/surfacegen.os)
// Counter that increases every time the system destroys or recreates the native window. Vulkan.os compares it each
// frame and builds a new VkSurfaceKHR + swapchain when it changed.
module H = import "standard/1/Host.os";

function surfaceGen() => int { return H.generation(); }
