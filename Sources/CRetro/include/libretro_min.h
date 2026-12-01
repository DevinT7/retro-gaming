// A minimal subset of the libretro API (https://www.libretro.com) needed by
// RetroShelf's frontend. Constant values live in Swift (LibretroConstants.swift).
#ifndef LIBRETRO_MIN_H
#define LIBRETRO_MIN_H

#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef bool (*retro_environment_t)(unsigned cmd, void *data);
typedef void (*retro_video_refresh_t)(const void *data, unsigned width, unsigned height, size_t pitch);
typedef void (*retro_audio_sample_t)(int16_t left, int16_t right);
typedef size_t (*retro_audio_sample_batch_t)(const int16_t *data, size_t frames);
typedef void (*retro_input_poll_t)(void);
typedef int16_t (*retro_input_state_t)(unsigned port, unsigned device, unsigned index, unsigned id);

typedef void (*retro_proc_address_t)(void);
typedef void (*retro_hw_context_reset_t)(void);
typedef uintptr_t (*retro_hw_get_current_framebuffer_t)(void);
typedef retro_proc_address_t (*retro_hw_get_proc_address_t)(const char *sym);

struct retro_hw_render_callback {
    unsigned context_type;
    retro_hw_context_reset_t context_reset;
    retro_hw_get_current_framebuffer_t get_current_framebuffer;
    retro_hw_get_proc_address_t get_proc_address;
    bool depth;
    bool stencil;
    bool bottom_left_origin;
    unsigned version_major;
    unsigned version_minor;
    bool cache_context;
    retro_hw_context_reset_t context_destroy;
    bool debug_context;
};

struct retro_variable {
    const char *key;
    const char *value;
};

struct retro_game_info {
    const char *path;
    const void *data;
    size_t size;
    const char *meta;
};

struct retro_system_info {
    const char *library_name;
    const char *library_version;
    const char *valid_extensions;
    bool need_fullpath;
    bool block_extract;
};

struct retro_game_geometry {
    unsigned base_width;
    unsigned base_height;
    unsigned max_width;
    unsigned max_height;
    float aspect_ratio;
};

struct retro_system_timing {
    double fps;
    double sample_rate;
};

struct retro_system_av_info {
    struct retro_game_geometry geometry;
    struct retro_system_timing timing;
};

struct retro_message {
    const char *msg;
    unsigned frames;
};

typedef int64_t retro_usec_t;
typedef void (*retro_frame_time_callback_t)(retro_usec_t usec);
struct retro_frame_time_callback {
    retro_frame_time_callback_t callback;
    retro_usec_t reference;
};

typedef bool (*retro_set_rumble_state_t)(unsigned port, unsigned effect, uint16_t strength);
struct retro_rumble_interface {
    retro_set_rumble_state_t set_rumble_state;
};

typedef void (*retro_log_printf_t)(int level, const char *fmt, ...);
struct retro_log_callback {
    retro_log_printf_t log;
};

typedef int64_t retro_time_t;
typedef uint64_t retro_perf_tick_t;
struct retro_perf_counter {
    const char *ident;
    retro_perf_tick_t start;
    retro_perf_tick_t total;
    retro_perf_tick_t call_cnt;
    bool registered;
};
struct retro_perf_callback {
    retro_time_t (*get_time_usec)(void);
    uint64_t (*get_cpu_features)(void);
    retro_perf_tick_t (*get_perf_counter)(void);
    void (*perf_register)(struct retro_perf_counter *counter);
    void (*perf_start)(struct retro_perf_counter *counter);
    void (*perf_stop)(struct retro_perf_counter *counter);
    void (*perf_log)(void);
};

// Core entry point signatures (resolved with dlsym).
typedef void (*rd_fn_void)(void);
typedef unsigned (*rd_fn_unsigned)(void);
typedef void (*rd_fn_set_environment)(retro_environment_t);
typedef void (*rd_fn_set_video_refresh)(retro_video_refresh_t);
typedef void (*rd_fn_set_audio_sample)(retro_audio_sample_t);
typedef void (*rd_fn_set_audio_sample_batch)(retro_audio_sample_batch_t);
typedef void (*rd_fn_set_input_poll)(retro_input_poll_t);
typedef void (*rd_fn_set_input_state)(retro_input_state_t);
typedef void (*rd_fn_get_system_info)(struct retro_system_info *);
typedef void (*rd_fn_get_system_av_info)(struct retro_system_av_info *);
typedef void (*rd_fn_set_controller_port_device)(unsigned port, unsigned device);
typedef size_t (*rd_fn_serialize_size)(void);
typedef bool (*rd_fn_serialize)(void *data, size_t size);
typedef bool (*rd_fn_unserialize)(const void *data, size_t size);
typedef bool (*rd_fn_load_game)(const struct retro_game_info *);
typedef void *(*rd_fn_get_memory_data)(unsigned id);
typedef size_t (*rd_fn_get_memory_size)(unsigned id);

#ifdef __cplusplus
}
#endif

#endif
