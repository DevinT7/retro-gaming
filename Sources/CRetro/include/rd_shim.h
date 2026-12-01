#ifndef RD_SHIM_H
#define RD_SHIM_H

#include "libretro_min.h"

#ifdef __cplusplus
extern "C" {
#endif

// Logging: variadic printf from cores is formatted here and handed to Swift.
typedef void (*rd_log_sink_t)(int level, const char *message);
void rd_set_log_sink(rd_log_sink_t sink);
void rd_fill_log_callback(struct retro_log_callback *cb);
void rd_fill_perf_callback(struct retro_perf_callback *cb);

// Hardware rendering (OpenGL) for 3D cores such as N64.
bool rd_gl_create(int width, int height, bool core_profile, bool depth, bool stencil);
void rd_gl_make_current(void);
void rd_gl_destroy(void);
uintptr_t rd_gl_current_framebuffer(void);
retro_proc_address_t rd_gl_proc_address(const char *sym);
// Reads `width`x`height` BGRA pixels from the frontend framebuffer into dst (top row first).
void rd_gl_read(void *dst, int width, int height, bool bottom_left_origin);
void rd_fill_hw_callbacks(struct retro_hw_render_callback *cb);

#ifdef __cplusplus
}
#endif

#endif
