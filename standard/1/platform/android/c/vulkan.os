// standard/1/platform/android/c/vulkan.os  (Android overlay: libvulkan, chosen by the vk* prefix)
// Same declarations as standard/1/c/vulkan.os without the desktop library names, plus vkCreateAndroidSurfaceKHR.
// instance / device
extern "C" fn vkCreateInstance(ci: void*, alloc: void*, inst: void**) => int;
extern "C" fn vkDestroyInstance(inst: void*, alloc: void*) => void;
extern "C" fn vkEnumerateInstanceLayerProperties(n: u32*, props: void*) => int;
extern "C" fn vkEnumeratePhysicalDevices(inst: void*, n: u32*, devs: void**) => int;
extern "C" fn vkGetPhysicalDeviceProperties(pd: void*, props: void*) => void;
extern "C" fn vkGetPhysicalDeviceMemoryProperties(pd: void*, props: void*) => void;
extern "C" fn vkGetPhysicalDeviceQueueFamilyProperties(pd: void*, n: u32*, props: void*) => void;
extern "C" fn vkGetPhysicalDeviceSurfaceSupportKHR(pd: void*, qf: u32, surf: u64, out: u32*) => int;
extern "C" fn vkGetPhysicalDeviceSurfaceCapabilitiesKHR(pd: void*, surf: u64, caps: void*) => int;
extern "C" fn vkGetPhysicalDeviceSurfaceFormatsKHR(pd: void*, surf: u64, n: u32*, f: void*) => int;
extern "C" fn vkGetPhysicalDeviceSurfacePresentModesKHR(pd: void*, surf: u64, n: u32*, m: u32*) => int;
extern "C" fn vkCreateDevice(pd: void*, ci: void*, alloc: void*, dev: void**) => int;
extern "C" fn vkDestroyDevice(dev: void*, alloc: void*) => void;
extern "C" fn vkGetDeviceQueue(dev: void*, qf: u32, qi: u32, q: void**) => void;
extern "C" fn vkDestroySurfaceKHR(inst: void*, s: u64, alloc: void*) => void;

// swapchain
extern "C" fn vkCreateSwapchainKHR(dev: void*, ci: void*, alloc: void*, sc: u64*) => int;
extern "C" fn vkDestroySwapchainKHR(dev: void*, sc: u64, alloc: void*) => void;
extern "C" fn vkGetSwapchainImagesKHR(dev: void*, sc: u64, n: u32*, imgs: u64*) => int;
extern "C" fn vkAcquireNextImageKHR(dev: void*, sc: u64, timeout: u64, sem: u64, fence: u64, idx: u32*) => int;
extern "C" fn vkQueuePresentKHR(q: void*, info: void*) => int;

// queue / sync
extern "C" fn vkQueueSubmit(q: void*, n: u32, subs: void*, fence: u64) => int;
extern "C" fn vkQueueWaitIdle(q: void*) => int;
extern "C" fn vkDeviceWaitIdle(dev: void*) => int;
extern "C" fn vkCreateSemaphore(dev: void*, ci: void*, alloc: void*, s: u64*) => int;
extern "C" fn vkDestroySemaphore(dev: void*, s: u64, alloc: void*) => void;
extern "C" fn vkCreateFence(dev: void*, ci: void*, alloc: void*, f: u64*) => int;
extern "C" fn vkDestroyFence(dev: void*, f: u64, alloc: void*) => void;
extern "C" fn vkWaitForFences(dev: void*, n: u32, f: u64*, all: u32, timeout: u64) => int;
extern "C" fn vkResetFences(dev: void*, n: u32, f: u64*) => int;

// image views / render pass / framebuffers
extern "C" fn vkCreateImageView(dev: void*, ci: void*, alloc: void*, v: u64*) => int;
extern "C" fn vkDestroyImageView(dev: void*, v: u64, alloc: void*) => void;
extern "C" fn vkCreateRenderPass(dev: void*, ci: void*, alloc: void*, rp: u64*) => int;
extern "C" fn vkDestroyRenderPass(dev: void*, rp: u64, alloc: void*) => void;
extern "C" fn vkCreateFramebuffer(dev: void*, ci: void*, alloc: void*, fb: u64*) => int;
extern "C" fn vkDestroyFramebuffer(dev: void*, fb: u64, alloc: void*) => void;

// command pool / buffers
extern "C" fn vkCreateCommandPool(dev: void*, ci: void*, alloc: void*, p: u64*) => int;
extern "C" fn vkDestroyCommandPool(dev: void*, p: u64, alloc: void*) => void;
extern "C" fn vkAllocateCommandBuffers(dev: void*, ai: void*, out: void**) => int;
extern "C" fn vkFreeCommandBuffers(dev: void*, pool: u64, n: u32, cbs: void**) => void;
extern "C" fn vkResetCommandBuffer(cb: void*, flags: u32) => int;
extern "C" fn vkBeginCommandBuffer(cb: void*, bi: void*) => int;
extern "C" fn vkEndCommandBuffer(cb: void*) => int;

// commands
extern "C" fn vkCmdBeginRenderPass(cb: void*, info: void*, contents: u32) => void;
extern "C" fn vkCmdEndRenderPass(cb: void*) => void;
extern "C" fn vkCmdBindPipeline(cb: void*, bp: u32, pipe: u64) => void;
extern "C" fn vkCmdSetViewport(cb: void*, first: u32, n: u32, vp: void*) => void;
extern "C" fn vkCmdSetScissor(cb: void*, first: u32, n: u32, sc: void*) => void;
extern "C" fn vkCmdBindVertexBuffers(cb: void*, first: u32, n: u32, bufs: u64*, offsets: u64*) => void;
extern "C" fn vkCmdBindIndexBuffer(cb: void*, buf: u64, offset: u64, kind: u32) => void;
extern "C" fn vkCmdBindDescriptorSets(cb: void*, bp: u32, layout: u64, first: u32, n: u32, sets: u64*, dynCount: u32, dynOffsets: u32*) => void;
extern "C" fn vkCmdPushConstants(cb: void*, layout: u64, stages: u32, offset: u32, size: u32, data: void*) => void;
extern "C" fn vkCmdDraw(cb: void*, vc: u32, ic: u32, fv: u32, fi: u32) => void;
extern "C" fn vkCmdDrawIndexed(cb: void*, ic: u32, inst: u32, fi: u32, vo: int, finst: u32) => void;
extern "C" fn vkCmdCopyBuffer(cb: void*, src: u64, dst: u64, n: u32, regions: void*) => void;
extern "C" fn vkCmdCopyBufferToImage(cb: void*, buf: u64, img: u64, layout: u32, n: u32, regions: void*) => void;
extern "C" fn vkCmdPipelineBarrier(cb: void*, srcStage: u32, dstStage: u32, depFlags: u32, memCount: u32, memBarriers: void*, bufCount: u32, bufBarriers: void*, imgCount: u32, imgBarriers: void*) => void;

// shaders / pipelines
extern "C" fn vkCreateShaderModule(dev: void*, ci: void*, alloc: void*, m: u64*) => int;
extern "C" fn vkDestroyShaderModule(dev: void*, m: u64, alloc: void*) => void;
extern "C" fn vkCreatePipelineLayout(dev: void*, ci: void*, alloc: void*, l: u64*) => int;
extern "C" fn vkDestroyPipelineLayout(dev: void*, l: u64, alloc: void*) => void;
extern "C" fn vkCreateGraphicsPipelines(dev: void*, cache: u64, n: u32, ci: void*, alloc: void*, p: u64*) => int;
extern "C" fn vkDestroyPipeline(dev: void*, p: u64, alloc: void*) => void;

// memory / buffers / images
extern "C" fn vkAllocateMemory(dev: void*, ai: void*, alloc: void*, mem: u64*) => int;
extern "C" fn vkFreeMemory(dev: void*, mem: u64, alloc: void*) => void;
extern "C" fn vkMapMemory(dev: void*, mem: u64, offset: u64, size: u64, flags: u32, pp: void**) => int;
extern "C" fn vkUnmapMemory(dev: void*, mem: u64) => void;
extern "C" fn vkCreateBuffer(dev: void*, ci: void*, alloc: void*, b: u64*) => int;
extern "C" fn vkDestroyBuffer(dev: void*, b: u64, alloc: void*) => void;
extern "C" fn vkGetBufferMemoryRequirements(dev: void*, b: u64, out: void*) => void;
extern "C" fn vkBindBufferMemory(dev: void*, b: u64, mem: u64, offset: u64) => int;
extern "C" fn vkCreateImage(dev: void*, ci: void*, alloc: void*, img: u64*) => int;
extern "C" fn vkDestroyImage(dev: void*, img: u64, alloc: void*) => void;
extern "C" fn vkGetImageMemoryRequirements(dev: void*, img: u64, out: void*) => void;
extern "C" fn vkBindImageMemory(dev: void*, img: u64, mem: u64, offset: u64) => int;

// samplers / descriptors
extern "C" fn vkCreateSampler(dev: void*, ci: void*, alloc: void*, s: u64*) => int;
extern "C" fn vkDestroySampler(dev: void*, s: u64, alloc: void*) => void;
extern "C" fn vkCreateDescriptorSetLayout(dev: void*, ci: void*, alloc: void*, l: u64*) => int;
extern "C" fn vkDestroyDescriptorSetLayout(dev: void*, l: u64, alloc: void*) => void;
extern "C" fn vkCreateDescriptorPool(dev: void*, ci: void*, alloc: void*, p: u64*) => int;
extern "C" fn vkDestroyDescriptorPool(dev: void*, p: u64, alloc: void*) => void;
extern "C" fn vkAllocateDescriptorSets(dev: void*, ai: void*, sets: u64*) => int;
extern "C" fn vkUpdateDescriptorSets(dev: void*, writeCount: u32, writes: void*, copyCount: u32, copies: void*) => void;

// VK_KHR_android_surface
extern "C" fn vkCreateAndroidSurfaceKHR(inst: void*, ci: void*, alloc: void*, surf: u64*) => int;
