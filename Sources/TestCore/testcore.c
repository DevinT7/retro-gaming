// A tiny libretro core used to verify RetroShelf's emulator frontend end to end:
// it draws a scrolling pattern plus a square that moves with the d-pad, beeps
// while A is held, keeps a frame counter in "save RAM" and supports save states.
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
#include <string.h>
#include <math.h>

typedef bool (*env_t)(unsigned, void *);
typedef void (*video_t)(const void *, unsigned, unsigned, size_t);
typedef void (*sample_t)(int16_t, int16_t);
typedef size_t (*batch_t)(const int16_t *, size_t);
typedef void (*poll_t)(void);
typedef int16_t (*state_t)(unsigned, unsigned, unsigned, unsigned);

struct sys_info { const char *n, *v, *ext; bool full, block; };
struct geom { unsigned bw, bh, mw, mh; float ar; };
struct timing { double fps, rate; };
struct av { struct geom g; struct timing t; };
struct game_info { const char *path; const void *data; size_t size; const char *meta; };

static env_t env; static video_t video; static batch_t batch; static poll_t poll_cb; static state_t input;
#define W 256
#define H 224
static uint32_t fb[W * H];
static struct { int x, y; uint32_t frame; double phase; } st;
static uint8_t sram[64];

void retro_set_environment(env_t cb) { env = cb; bool t = true; cb(18, &t); }
void retro_set_video_refresh(video_t cb) { video = cb; }
void retro_set_audio_sample(sample_t cb) { (void)cb; }
void retro_set_audio_sample_batch(batch_t cb) { batch = cb; }
void retro_set_input_poll(poll_t cb) { poll_cb = cb; }
void retro_set_input_state(state_t cb) { input = cb; }
unsigned retro_api_version(void) { return 1; }
void retro_init(void) { memset(&st, 0, sizeof st); st.x = W / 2; st.y = H / 2; }
void retro_deinit(void) {}
void retro_get_system_info(struct sys_info *i) { i->n = "RetroShelf Test Core"; i->v = "1.0"; i->ext = "rstest|bin"; i->full = false; i->block = false; }
void retro_get_system_av_info(struct av *i) { i->g = (struct geom){W, H, W, H, 4.0f / 3.0f}; i->t = (struct timing){60.0, 44100.0}; }
void retro_set_controller_port_device(unsigned p, unsigned d) { (void)p; (void)d; }
void retro_reset(void) { retro_init(); }
size_t retro_serialize_size(void) { return sizeof st; }
bool retro_serialize(void *d, size_t s) { if (s < sizeof st) return false; memcpy(d, &st, sizeof st); return true; }
bool retro_unserialize(const void *d, size_t s) { if (s < sizeof st) return false; memcpy(&st, d, sizeof st); return true; }
void retro_cheat_reset(void) {}
void retro_cheat_set(unsigned i, bool e, const char *c) { (void)i; (void)e; (void)c; }
bool retro_load_game(const struct game_info *g) { (void)g; unsigned fmt = 1; return env(10, &fmt); }
bool retro_load_game_special(unsigned t, const void *g, size_t n) { (void)t; (void)g; (void)n; return false; }
void retro_unload_game(void) {}
unsigned retro_get_region(void) { return 0; }
void *retro_get_memory_data(unsigned id) { return id == 0 ? sram : NULL; }
size_t retro_get_memory_size(unsigned id) { return id == 0 ? sizeof sram : 0; }

void retro_run(void) {
    poll_cb();
    if (input(0, 1, 0, 4)) st.y -= 2;
    if (input(0, 1, 0, 5)) st.y += 2;
    if (input(0, 1, 0, 6)) st.x -= 2;
    if (input(0, 1, 0, 7)) st.x += 2;
    bool a = input(0, 1, 0, 8) || input(0, 1, 0, 0);
    st.frame++;
    sram[0] = (uint8_t)st.frame;
    for (int y = 0; y < H; y++)
        for (int x = 0; x < W; x++) {
            uint32_t r = (uint32_t)((x + st.frame) & 0xFF), g = (uint32_t)((y * 2) & 0xFF), b = (uint32_t)(((x ^ y) + st.frame / 2) & 0xFF);
            fb[y * W + x] = (r << 16) | (g << 8) | (b / 2);
        }
    for (int y = -8; y < 8; y++)
        for (int x = -8; x < 8; x++) {
            int px = st.x + x, py = st.y + y;
            if (px >= 0 && py >= 0 && px < W && py < H) fb[py * W + px] = a ? 0xFFFF40 : 0xFFFFFF;
        }
    video(fb, W, H, W * 4);
    int16_t buf[735 * 2];
    for (int i = 0; i < 735; i++) {
        int16_t v = 0;
        if (a) { st.phase += 440.0 / 44100.0; v = (int16_t)((fmod(st.phase, 1.0) < 0.5 ? 1 : -1) * 3000); }
        buf[i * 2] = buf[i * 2 + 1] = v;
    }
    batch(buf, 735);
}
