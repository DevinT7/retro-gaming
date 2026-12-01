#include "rd_shim.h"

#include <stdio.h>
#include <stdarg.h>
#include <string.h>
#include <stdlib.h>
#include <dlfcn.h>
#include <mach/mach_time.h>
#include <OpenGL/OpenGL.h>
#include <OpenGL/gl3.h>

// MARK: - Logging

static rd_log_sink_t g_sink = NULL;

void rd_set_log_sink(rd_log_sink_t sink) { g_sink = sink; }

static void rd_log_printf(int level, const char *fmt, ...) {
    char buf[4096];
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(buf, sizeof buf, fmt, ap);
    va_end(ap);
    if (g_sink) g_sink(level, buf);
    else fputs(buf, stderr);
}

void rd_fill_log_callback(struct retro_log_callback *cb) { cb->log = rd_log_printf; }

// MARK: - Perf interface (minimal)

static retro_time_t rd_time_usec(void) {
    static mach_timebase_info_data_t tb;
    if (tb.denom == 0) mach_timebase_info(&tb);
    uint64_t t = mach_absolute_time();
    return (retro_time_t)((t * tb.numer / tb.denom) / 1000);
}
static uint64_t rd_cpu_features(void) { return 0; }
static retro_perf_tick_t rd_perf_counter(void) { return mach_absolute_time(); }
static void rd_perf_register(struct retro_perf_counter *c) { c->registered = true; }
static void rd_perf_start(struct retro_perf_counter *c) { c->call_cnt++; c->start = mach_absolute_time(); }
static void rd_perf_stop(struct retro_perf_counter *c) { c->total += mach_absolute_time() - c->start; }
static void rd_perf_log(void) {}

void rd_fill_perf_callback(struct retro_perf_callback *cb) {
    cb->get_time_usec = rd_time_usec;
    cb->get_cpu_features = rd_cpu_features;
    cb->get_perf_counter = rd_perf_counter;
    cb->perf_register = rd_perf_register;
    cb->perf_start = rd_perf_start;
    cb->perf_stop = rd_perf_stop;
    cb->perf_log = rd_perf_log;
}

// MARK: - OpenGL hardware rendering

static CGLContextObj g_ctx = NULL;
static GLuint g_fbo = 0, g_tex = 0, g_rbo = 0;
static int g_w = 0, g_h = 0;

bool rd_gl_create(int width, int height, bool core_profile, bool depth, bool stencil) {
    CGLPixelFormatAttribute attrs[] = {
        kCGLPFAOpenGLProfile, (CGLPixelFormatAttribute)(core_profile ? kCGLOGLPVersion_GL4_Core : kCGLOGLPVersion_Legacy),
        kCGLPFAColorSize, (CGLPixelFormatAttribute)24,
        kCGLPFAAlphaSize, (CGLPixelFormatAttribute)8,
        kCGLPFADepthSize, (CGLPixelFormatAttribute)24,
        kCGLPFAStencilSize, (CGLPixelFormatAttribute)8,
        kCGLPFAAccelerated,
        kCGLPFAAllowOfflineRenderers,
        (CGLPixelFormatAttribute)0
    };
    CGLPixelFormatObj pf = NULL;
    GLint npix = 0;
    if (CGLChoosePixelFormat(attrs, &pf, &npix) != kCGLNoError || !pf) return false;
    CGLError err = CGLCreateContext(pf, NULL, &g_ctx);
    CGLDestroyPixelFormat(pf);
    if (err != kCGLNoError || !g_ctx) return false;
    CGLSetCurrentContext(g_ctx);

    g_w = width; g_h = height;
    glGenFramebuffers(1, &g_fbo);
    glBindFramebuffer(GL_FRAMEBUFFER, g_fbo);
    glGenTextures(1, &g_tex);
    glBindTexture(GL_TEXTURE_2D, g_tex);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, width, height, 0, GL_RGBA, GL_UNSIGNED_BYTE, NULL);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, g_tex, 0);
    if (depth || stencil) {
        glGenRenderbuffers(1, &g_rbo);
        glBindRenderbuffer(GL_RENDERBUFFER, g_rbo);
        glRenderbufferStorage(GL_RENDERBUFFER, GL_DEPTH24_STENCIL8, width, height);
        glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_DEPTH_STENCIL_ATTACHMENT, GL_RENDERBUFFER, g_rbo);
    }
    GLenum status = glCheckFramebufferStatus(GL_FRAMEBUFFER);
    glClearColor(0, 0, 0, 1);
    glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT | GL_STENCIL_BUFFER_BIT);
    return status == GL_FRAMEBUFFER_COMPLETE;
}

void rd_gl_make_current(void) { if (g_ctx) CGLSetCurrentContext(g_ctx); }

void rd_gl_destroy(void) {
    if (!g_ctx) return;
    CGLSetCurrentContext(g_ctx);
    if (g_rbo) glDeleteRenderbuffers(1, &g_rbo);
    if (g_tex) glDeleteTextures(1, &g_tex);
    if (g_fbo) glDeleteFramebuffers(1, &g_fbo);
    g_rbo = g_tex = g_fbo = 0;
    CGLSetCurrentContext(NULL);
    CGLDestroyContext(g_ctx);
    g_ctx = NULL;
}

uintptr_t rd_gl_current_framebuffer(void) { return (uintptr_t)g_fbo; }

retro_proc_address_t rd_gl_proc_address(const char *sym) {
    return (retro_proc_address_t)dlsym(RTLD_DEFAULT, sym);
}

void rd_gl_read(void *dst, int width, int height, bool bottom_left_origin) {
    if (!g_ctx || width <= 0 || height <= 0) return;
    if (width > g_w) width = g_w;
    if (height > g_h) height = g_h;
    glBindFramebuffer(GL_READ_FRAMEBUFFER, g_fbo);
    glPixelStorei(GL_PACK_ALIGNMENT, 4);
    glReadPixels(0, 0, width, height, GL_BGRA, GL_UNSIGNED_INT_8_8_8_8_REV, dst);
    glBindFramebuffer(GL_FRAMEBUFFER, g_fbo);
    if (bottom_left_origin) {
        size_t row = (size_t)width * 4;
        unsigned char *tmp = malloc(row);
        unsigned char *p = dst;
        for (int y = 0; y < height / 2; y++) {
            unsigned char *a = p + (size_t)y * row;
            unsigned char *b = p + (size_t)(height - 1 - y) * row;
            memcpy(tmp, a, row); memcpy(a, b, row); memcpy(b, tmp, row);
        }
        free(tmp);
    }
    // Force opaque alpha.
    uint32_t *px = dst;
    size_t n = (size_t)width * height;
    for (size_t i = 0; i < n; i++) px[i] |= 0xFF000000u;
}

void rd_fill_hw_callbacks(struct retro_hw_render_callback *cb) {
    cb->get_current_framebuffer = rd_gl_current_framebuffer;
    cb->get_proc_address = rd_gl_proc_address;
}
