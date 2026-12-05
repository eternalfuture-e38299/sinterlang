/* SPDX-License-Identifier: MIT OR Unlicense */
/*
 * Vendored miniaudio translation unit and the small `sinter_audio_*` C facade.
 *
 * Generated Sinter C never includes miniaudio.h.  It only calls these opaque
 * handles / sinter_bytes functions, which keeps the generated sources valid
 * ISO C without the vendor header on the include path.
 *
 * The file name is important: src/sinter/src/main.sinter (`vendorLinkText`)
 * looks for `miniaudio_impl.c` next to `miniaudio.h` whenever a generated
 * source basename starts with `sinter_std_audio`.
 */

#define MINIAUDIO_IMPLEMENTATION
#define MA_NO_RESOURCE_MANAGER
#define MA_NO_ENCODING
#include "miniaudio.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* ------------------------------------------------------------------------- */
/* Sinter ABI types (declared locally so this TU does not need the generated
   runtime header; layouts are the stable v1 ABI from docs/EXTENSIONS.md).    */
/* ------------------------------------------------------------------------- */

typedef struct sinter_bytes {
    uint8_t* data;
    size_t   len;
    size_t   cap;
} sinter_bytes;

typedef struct sinter_string {
    char*   data;
    int64_t len;
    int64_t cap;
    int32_t owned;
} sinter_string;

/* ------------------------------------------------------------------------- */
/* Error state                                                                */
/* ------------------------------------------------------------------------- */

static char g_audio_error[512];

static void sinter_audio_clear_error(void) {
    g_audio_error[0] = '\0';
}

static void sinter_audio_set_error(const char* message) {
    if (message == NULL) message = "audio operation failed";
    (void)snprintf(g_audio_error, sizeof(g_audio_error), "%s", message);
    g_audio_error[sizeof(g_audio_error) - 1] = '\0';
}

static void sinter_audio_set_error_result(const char* what, ma_result result) {
    const char* detail = ma_result_description(result);
    if (detail == NULL) detail = "unknown miniaudio error";
    (void)snprintf(g_audio_error, sizeof(g_audio_error), "%s: %s", what, detail);
    g_audio_error[sizeof(g_audio_error) - 1] = '\0';
}

static sinter_string sinter_audio_make_string(const char* text) {
    sinter_string out;
    size_t n;
    size_t cap;
    if (text == NULL) text = "";
    n = strlen(text);
    cap = n < 8 ? 8 : n;
    out.data = (char*)malloc(cap + 1);
    if (out.data == NULL) {
        out.data = (char*)"";
        out.len = 0;
        out.cap = 0;
        out.owned = 0;
        return out;
    }
    if (n > 0) memcpy(out.data, text, n);
    out.data[n] = '\0';
    out.len = (int64_t)n;
    out.cap = (int64_t)cap;
    out.owned = 1;
    return out;
}

sinter_string sinter_audio_last_error(void) {
    return sinter_audio_make_string(g_audio_error);
}

static char* sinter_audio_cstr(sinter_string value) {
    size_t n = (value.data != NULL && value.len > 0) ? (size_t)value.len : 0;
    char* out = (char*)malloc(n + 1);
    if (out == NULL) return NULL;
    if (n > 0) memcpy(out, value.data, n);
    out[n] = '\0';
    return out;
}

/* ------------------------------------------------------------------------- */
/* sinter_bytes helpers                                                       */
/* ------------------------------------------------------------------------- */

static sinter_bytes sinter_audio_bytes_empty(void) {
    sinter_bytes out;
    out.data = NULL;
    out.len = 0;
    out.cap = 0;
    return out;
}

static sinter_bytes sinter_audio_bytes_alloc(size_t n) {
    sinter_bytes out = sinter_audio_bytes_empty();
    if (n == 0) return out;
    out.data = (uint8_t*)malloc(n);
    if (out.data == NULL) return out;
    out.len = n;
    out.cap = n;
    return out;
}

static void sinter_audio_bytes_release(sinter_bytes* value) {
    if (value == NULL) return;
    free(value->data);
    value->data = NULL;
    value->len = 0;
    value->cap = 0;
}

/* ------------------------------------------------------------------------- */
/* Headless-safe logging                                                      */
/* ------------------------------------------------------------------------- */

static ma_log g_audio_log;
static int g_audio_log_ready = 0;

static void sinter_audio_log_callback(void* user_data, ma_uint32 level, const char* message) {
    (void)user_data;
    (void)level;
    (void)message;
}

static ma_log* sinter_audio_get_log(void) {
    if (!g_audio_log_ready) {
        if (ma_log_init(NULL, &g_audio_log) == MA_SUCCESS) {
            (void)ma_log_register_callback(&g_audio_log, ma_log_callback_init(sinter_audio_log_callback, NULL));
            g_audio_log_ready = 1;
        }
    }
    return g_audio_log_ready ? &g_audio_log : NULL;
}

/* ------------------------------------------------------------------------- */
/* Backend / device enumeration                                               */
/* ------------------------------------------------------------------------- */

static ma_context* sinter_audio_context_new(void) {
    ma_context_config config;
    ma_context* context;
    ma_result result;

    context = (ma_context*)malloc(sizeof(ma_context));
    if (context == NULL) {
        sinter_audio_set_error("out of memory allocating audio context");
        return NULL;
    }
    config = ma_context_config_init();
    config.pLog = sinter_audio_get_log();
    result = ma_context_init(NULL, 0, &config, context);
    if (result != MA_SUCCESS) {
        sinter_audio_set_error_result("audio context init failed", result);
        free(context);
        return NULL;
    }
    return context;
}

int64_t sinter_audio_backend_count(void) {
    ma_backend backends[MA_BACKEND_COUNT];
    size_t count = 0;
    ma_result result;

    sinter_audio_clear_error();
    result = ma_get_enabled_backends(backends, MA_BACKEND_COUNT, &count);
    if (result != MA_SUCCESS) {
        sinter_audio_set_error_result("backend enumeration failed", result);
        return 0;
    }
    return (int64_t)count;
}

sinter_string sinter_audio_backend_name(int64_t index) {
    ma_backend backends[MA_BACKEND_COUNT];
    sinter_audio_clear_error();
    size_t count = 0;
    ma_result result;

    if (index < 0) return sinter_audio_make_string("");
    result = ma_get_enabled_backends(backends, MA_BACKEND_COUNT, &count);
    if (result != MA_SUCCESS || (size_t)index >= count) return sinter_audio_make_string("");
    return sinter_audio_make_string(ma_get_backend_name(backends[(size_t)index]));
}

sinter_string sinter_audio_context_backend(void) {
    ma_context* context;
    sinter_audio_clear_error();
    sinter_string out;

    context = sinter_audio_context_new();
    if (context == NULL) return sinter_audio_make_string("");
    out = sinter_audio_make_string(ma_get_backend_name(context->backend));
    ma_context_uninit(context);
    free(context);
    return out;
}

int64_t sinter_audio_playback_device_count(void) {
    ma_context* context;
    sinter_audio_clear_error();
    ma_device_info* playback = NULL;
    ma_device_info* capture = NULL;
    ma_uint32 playback_count = 0;
    ma_uint32 capture_count = 0;
    ma_result result;
    int64_t count;

    context = sinter_audio_context_new();
    if (context == NULL) return 0;
    result = ma_context_get_devices(context, &playback, &playback_count, &capture, &capture_count);
    if (result != MA_SUCCESS) {
        sinter_audio_set_error_result("playback device enumeration failed", result);
        ma_context_uninit(context);
        free(context);
        return 0;
    }
    count = (int64_t)playback_count;
    ma_context_uninit(context);
    free(context);
    return count;
}

sinter_string sinter_audio_playback_device_name(int64_t index) {
    ma_context* context;
    sinter_audio_clear_error();
    ma_device_info* playback = NULL;
    ma_device_info* capture = NULL;
    ma_uint32 playback_count = 0;
    ma_uint32 capture_count = 0;
    ma_result result;
    sinter_string out;

    if (index < 0) return sinter_audio_make_string("");
    context = sinter_audio_context_new();
    if (context == NULL) return sinter_audio_make_string("");
    result = ma_context_get_devices(context, &playback, &playback_count, &capture, &capture_count);
    if (result != MA_SUCCESS || (ma_uint32)index >= playback_count) {
        if (result != MA_SUCCESS) sinter_audio_set_error_result("playback device enumeration failed", result);
        ma_context_uninit(context);
        free(context);
        return sinter_audio_make_string("");
    }
    out = sinter_audio_make_string(playback[(size_t)index].name);
    ma_context_uninit(context);
    free(context);
    return out;
}

int64_t sinter_audio_capture_device_count(void) {
    ma_context* context;
    sinter_audio_clear_error();
    ma_device_info* playback = NULL;
    ma_device_info* capture = NULL;
    ma_uint32 playback_count = 0;
    ma_uint32 capture_count = 0;
    ma_result result;
    int64_t count;

    context = sinter_audio_context_new();
    if (context == NULL) return 0;
    result = ma_context_get_devices(context, &playback, &playback_count, &capture, &capture_count);
    if (result != MA_SUCCESS) {
        sinter_audio_set_error_result("capture device enumeration failed", result);
        ma_context_uninit(context);
        free(context);
        return 0;
    }
    count = (int64_t)capture_count;
    ma_context_uninit(context);
    free(context);
    return count;
}

sinter_string sinter_audio_capture_device_name(int64_t index) {
    ma_context* context;
    sinter_audio_clear_error();
    ma_device_info* playback = NULL;
    ma_device_info* capture = NULL;
    ma_uint32 playback_count = 0;
    ma_uint32 capture_count = 0;
    ma_result result;
    sinter_string out;

    if (index < 0) return sinter_audio_make_string("");
    context = sinter_audio_context_new();
    if (context == NULL) return sinter_audio_make_string("");
    result = ma_context_get_devices(context, &playback, &playback_count, &capture, &capture_count);
    if (result != MA_SUCCESS || (ma_uint32)index >= capture_count) {
        if (result != MA_SUCCESS) sinter_audio_set_error_result("capture device enumeration failed", result);
        ma_context_uninit(context);
        free(context);
        return sinter_audio_make_string("");
    }
    out = sinter_audio_make_string(capture[(size_t)index].name);
    ma_context_uninit(context);
    free(context);
    return out;
}

/* ------------------------------------------------------------------------- */
/* Decoding                                                                   */
/* ------------------------------------------------------------------------- */

/*
 * Decode a fully-initialized decoder to 16-bit interleaved PCM.  The decoder
 * is configured with ma_format_s16 and source channel count / sample rate, so
 * the returned bytes are deterministic little-endian signed 16-bit samples.
 */
static int32_t sinter_audio_decode_decoder(ma_decoder* decoder,
                                           sinter_bytes* out,
                                           int32_t* out_frames,
                                           int32_t* out_channels,
                                           int32_t* out_rate) {
    const ma_uint32 channels = decoder->outputChannels;
    const ma_uint32 rate = decoder->outputSampleRate;
    const size_t bytes_per_frame = (size_t)channels * sizeof(ma_int16);
    size_t cap = 4096;
    size_t used = 0;
    ma_uint64 total_frames = 0;
    uint8_t* data;

    if (out == NULL || out_frames == NULL || out_channels == NULL || out_rate == NULL) {
        sinter_audio_set_error("invalid decode output parameters");
        return -1;
    }
    *out = sinter_audio_bytes_empty();
    *out_frames = 0;
    *out_channels = 0;
    *out_rate = 0;

    if (channels == 0 || channels > MA_MAX_CHANNELS) {
        sinter_audio_set_error("decoder reported an invalid channel count");
        return -1;
    }
    if (rate == 0) {
        sinter_audio_set_error("decoder reported an invalid sample rate");
        return -1;
    }
    if (bytes_per_frame == 0) {
        sinter_audio_set_error("invalid PCM frame size");
        return -1;
    }
    if (cap < bytes_per_frame) cap = bytes_per_frame;
    cap = ((cap + bytes_per_frame - 1) / bytes_per_frame) * bytes_per_frame;

    data = (uint8_t*)malloc(cap);
    if (data == NULL) {
        sinter_audio_set_error("out of memory while decoding audio");
        return -1;
    }

    for (;;) {
        ma_uint64 want;
        ma_uint64 got = 0;
        ma_result result;

        if (cap - used < bytes_per_frame) {
            size_t next;
            uint8_t* grown;
            if (cap > ((size_t)-1) / 2) {
                free(data);
                sinter_audio_set_error("decoded audio is too large");
                return -1;
            }
            next = cap * 2;
            next = ((next + bytes_per_frame - 1) / bytes_per_frame) * bytes_per_frame;
            grown = (uint8_t*)realloc(data, next);
            if (grown == NULL) {
                free(data);
                sinter_audio_set_error("out of memory while decoding audio");
                return -1;
            }
            data = grown;
            cap = next;
        }

        want = (ma_uint64)((cap - used) / bytes_per_frame);
        if (want > 4096) want = 4096;
        result = ma_decoder_read_pcm_frames(decoder, data + used, want, &got);
        if (got > 0) {
            used += (size_t)got * bytes_per_frame;
            total_frames += got;
            if (total_frames > (ma_uint64)0x7FFFFFFF) {
                free(data);
                sinter_audio_set_error("decoded audio exceeds the 32-bit frame limit");
                return -1;
            }
        }
        if (result != MA_SUCCESS && result != MA_AT_END) {
            free(data);
            sinter_audio_set_error_result("audio decode failed", result);
            return -1;
        }
        if (got < want) break;
        if (result == MA_AT_END) break;
    }

    if (used == 0) {
        free(data);
        *out = sinter_audio_bytes_empty();
    } else {
        out->data = data;
        out->len = used;
        out->cap = cap;
    }
    *out_frames = (int32_t)total_frames;
    *out_channels = (int32_t)channels;
    *out_rate = (int32_t)rate;
    return 0;
}

int32_t sinter_audio_decode_memory(sinter_bytes input,
                                   sinter_bytes* out,
                                   int32_t* out_frames,
                                   int32_t* out_channels,
                                   int32_t* out_rate) {
    ma_decoder_config config;
    ma_decoder decoder;
    ma_result result;
    int32_t rc;

    if (out == NULL) {
        sinter_audio_set_error("invalid decode output parameters");
        return -1;
    }
    *out = sinter_audio_bytes_empty();
    if (out_frames != NULL) *out_frames = 0;
    if (out_channels != NULL) *out_channels = 0;
    if (out_rate != NULL) *out_rate = 0;

    sinter_audio_clear_error();
    if (input.data == NULL || input.len == 0) {
        sinter_audio_set_error("empty audio input buffer");
        return -1;
    }

    config = ma_decoder_config_init(ma_format_s16, 0, 0);
    result = ma_decoder_init_memory(input.data, input.len, &config, &decoder);
    if (result != MA_SUCCESS) {
        sinter_audio_set_error_result("unsupported or corrupt audio data", result);
        return -1;
    }
    rc = sinter_audio_decode_decoder(&decoder, out, out_frames, out_channels, out_rate);
    ma_decoder_uninit(&decoder);
    return rc;
}

int32_t sinter_audio_decode_file(sinter_string path,
                                 sinter_bytes* out,
                                 int32_t* out_frames,
                                 int32_t* out_channels,
                                 int32_t* out_rate) {
    ma_decoder_config config;
    ma_decoder decoder;
    ma_result result;
    char* cpath;
    int32_t rc;

    if (out == NULL) {
        sinter_audio_set_error("invalid decode output parameters");
        return -1;
    }
    *out = sinter_audio_bytes_empty();
    if (out_frames != NULL) *out_frames = 0;
    if (out_channels != NULL) *out_channels = 0;
    if (out_rate != NULL) *out_rate = 0;

    sinter_audio_clear_error();
    cpath = sinter_audio_cstr(path);
    if (cpath == NULL) {
        sinter_audio_set_error("out of memory copying audio path");
        return -1;
    }
    if (cpath[0] == '\0') {
        free(cpath);
        sinter_audio_set_error("empty audio file path");
        return -1;
    }

    config = ma_decoder_config_init(ma_format_s16, 0, 0);
    result = ma_decoder_init_file(cpath, &config, &decoder);
    if (result != MA_SUCCESS) {
        sinter_audio_set_error_result("cannot open audio file", result);
        free(cpath);
        return -1;
    }
    free(cpath);
    rc = sinter_audio_decode_decoder(&decoder, out, out_frames, out_channels, out_rate);
    ma_decoder_uninit(&decoder);
    return rc;
}

/* ------------------------------------------------------------------------- */
/* WAV encoding (16-bit interleaved PCM)                                      */
/* ------------------------------------------------------------------------- */

static void sinter_audio_put_u16le(uint8_t* p, uint16_t v) {
    p[0] = (uint8_t)(v & 0xffu);
    p[1] = (uint8_t)((v >> 8) & 0xffu);
}

static void sinter_audio_put_u32le(uint8_t* p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xffu);
    p[1] = (uint8_t)((v >> 8) & 0xffu);
    p[2] = (uint8_t)((v >> 16) & 0xffu);
    p[3] = (uint8_t)((v >> 24) & 0xffu);
}

int32_t sinter_audio_encode_wav(sinter_bytes pcm,
                                int32_t channels,
                                int32_t sample_rate,
                                int32_t bits,
                                sinter_bytes* out) {
    uint32_t data_bytes;
    uint32_t block_align;
    uint32_t byte_rate;
    size_t total;
    uint8_t* p;

    if (out == NULL) {
        sinter_audio_set_error("invalid encode output parameters");
        return -1;
    }
    *out = sinter_audio_bytes_empty();
    sinter_audio_clear_error();
    if (bits != 16) {
        sinter_audio_set_error("WAV encoding supports only 16-bit PCM");
        return -1;
    }
    if (channels <= 0 || sample_rate <= 0) {
        sinter_audio_set_error("invalid WAV channel count or sample rate");
        return -1;
    }
    if (pcm.len > 0 && pcm.data == NULL) {
        sinter_audio_set_error("PCM buffer has a length but no data");
        return -1;
    }
    block_align = (uint32_t)channels * 2u;
    if ((size_t)pcm.len % block_align != 0) {
        sinter_audio_set_error("PCM byte length is not a whole number of frames");
        return -1;
    }
    if ((uint64_t)pcm.len + 36u > 0xffffffffu) {
        sinter_audio_set_error("PCM data is too large for a WAV file");
        return -1;
    }
    data_bytes = (uint32_t)pcm.len;
    byte_rate = (uint32_t)sample_rate * block_align;
    total = (size_t)data_bytes + 44u;
    *out = sinter_audio_bytes_alloc(total);
    if (out->data == NULL) {
        sinter_audio_set_error("out of memory allocating WAV output");
        return -1;
    }
    p = out->data;
    memcpy(p, "RIFF", 4);
    sinter_audio_put_u32le(p + 4, 36u + data_bytes);
    memcpy(p + 8, "WAVEfmt ", 8);
    sinter_audio_put_u32le(p + 16, 16u);
    sinter_audio_put_u16le(p + 20, 1u);
    sinter_audio_put_u16le(p + 22, (uint16_t)channels);
    sinter_audio_put_u32le(p + 24, (uint32_t)sample_rate);
    sinter_audio_put_u32le(p + 28, byte_rate);
    sinter_audio_put_u16le(p + 32, (uint16_t)block_align);
    sinter_audio_put_u16le(p + 34, 16u);
    memcpy(p + 36, "data", 4);
    sinter_audio_put_u32le(p + 40, data_bytes);
    if (data_bytes > 0) memcpy(p + 44, pcm.data, data_bytes);
    return 0;
}

int32_t sinter_audio_read_file(sinter_string path, sinter_bytes* out) {
    FILE* file;
    char* cpath;
    long size;
    size_t got;
    sinter_bytes data;

    if (out == NULL) {
        sinter_audio_set_error("invalid file output parameters");
        return -1;
    }
    *out = sinter_audio_bytes_empty();
    sinter_audio_clear_error();

    cpath = sinter_audio_cstr(path);
    if (cpath == NULL) {
        sinter_audio_set_error("out of memory copying file path");
        return -1;
    }
    if (cpath[0] == '\0') {
        free(cpath);
        sinter_audio_set_error("empty audio file path");
        return -1;
    }

    file = fopen(cpath, "rb");
    if (file == NULL) {
        sinter_audio_set_error("cannot open audio file");
        free(cpath);
        return -1;
    }
    free(cpath);
    if (fseek(file, 0, SEEK_END) != 0) {
        fclose(file);
        sinter_audio_set_error("cannot seek audio file");
        return -1;
    }
    size = ftell(file);
    if (size < 0) {
        fclose(file);
        sinter_audio_set_error("cannot determine audio file size");
        return -1;
    }
    if (fseek(file, 0, SEEK_SET) != 0) {
        fclose(file);
        sinter_audio_set_error("cannot rewind audio file");
        return -1;
    }

    data = sinter_audio_bytes_alloc((size_t)size);
    if (size > 0 && data.data == NULL) {
        fclose(file);
        sinter_audio_set_error("out of memory reading audio file");
        return -1;
    }
    got = (size > 0) ? fread(data.data, 1, (size_t)size, file) : 0;
    fclose(file);
    if (got != (size_t)size) {
        sinter_audio_bytes_release(&data);
        sinter_audio_set_error("short read while reading audio file");
        return -1;
    }
    *out = data;
    return 0;
}

/* ------------------------------------------------------------------------- */
/* DSP                                                                        */
/* ------------------------------------------------------------------------- */

static ma_format sinter_audio_format_from_bits(int32_t bits) {
    switch (bits) {
        case 8:  return ma_format_u8;
        case 16: return ma_format_s16;
        case 24: return ma_format_s24;
        case 32: return ma_format_s32;
        default: return ma_format_unknown;
    }
}

int32_t sinter_audio_dsp_gain(sinter_bytes input, int32_t bits, double gain, sinter_bytes* out) {
    ma_format format;
    size_t bytes_per_sample;
    size_t sample_count;
    size_t i;
    float* samples;
    sinter_bytes result;

    if (out == NULL) {
        sinter_audio_set_error("invalid DSP output parameters");
        return -1;
    }
    *out = sinter_audio_bytes_empty();
    sinter_audio_clear_error();

    format = sinter_audio_format_from_bits(bits);
    if (format == ma_format_unknown) {
        sinter_audio_set_error("unsupported PCM bit depth");
        return -1;
    }
    bytes_per_sample = (size_t)ma_get_bytes_per_sample(format);
    if (bytes_per_sample == 0 || (input.len % bytes_per_sample) != 0) {
        sinter_audio_set_error("PCM byte length is not sample-aligned");
        return -1;
    }
    sample_count = input.len / bytes_per_sample;
    if (sample_count == 0) return 0;
    if (input.data == NULL) {
        sinter_audio_set_error("PCM data pointer is null");
        return -1;
    }

    samples = (float*)malloc(sample_count * sizeof(float));
    if (samples == NULL) {
        sinter_audio_set_error("out of memory applying audio gain");
        return -1;
    }
    ma_pcm_convert(samples, ma_format_f32, input.data, format, sample_count, ma_dither_mode_none);
    for (i = 0; i < sample_count; ++i) {
        double value = (double)samples[i] * gain;
        if (value > 1.0) value = 1.0;
        if (value < -1.0) value = -1.0;
        samples[i] = (float)value;
    }

    result = sinter_audio_bytes_alloc(input.len);
    if (result.data == NULL) {
        free(samples);
        sinter_audio_set_error("out of memory allocating gained PCM");
        return -1;
    }
    ma_pcm_convert(result.data, format, samples, ma_format_f32, sample_count, ma_dither_mode_none);
    free(samples);
    *out = result;
    return 0;
}

int32_t sinter_audio_dsp_clip(sinter_bytes input, int32_t bits, double low, double high, sinter_bytes* out) {
    ma_format format;
    size_t bytes_per_sample;
    size_t sample_count;
    size_t i;
    float* samples;
    sinter_bytes result;

    if (out == NULL) {
        sinter_audio_set_error("invalid DSP output parameters");
        return -1;
    }
    *out = sinter_audio_bytes_empty();
    sinter_audio_clear_error();

    if (!(low <= high) || low < -1.0 || high > 1.0) {
        sinter_audio_set_error("clip range must satisfy -1 <= low <= high <= 1");
        return -1;
    }
    format = sinter_audio_format_from_bits(bits);
    if (format == ma_format_unknown) {
        sinter_audio_set_error("unsupported PCM bit depth");
        return -1;
    }
    bytes_per_sample = (size_t)ma_get_bytes_per_sample(format);
    if (bytes_per_sample == 0 || (input.len % bytes_per_sample) != 0) {
        sinter_audio_set_error("PCM byte length is not sample-aligned");
        return -1;
    }
    sample_count = input.len / bytes_per_sample;
    if (sample_count == 0) return 0;
    if (input.data == NULL) {
        sinter_audio_set_error("PCM data pointer is null");
        return -1;
    }

    samples = (float*)malloc(sample_count * sizeof(float));
    if (samples == NULL) {
        sinter_audio_set_error("out of memory applying audio clip");
        return -1;
    }
    ma_pcm_convert(samples, ma_format_f32, input.data, format, sample_count, ma_dither_mode_none);
    for (i = 0; i < sample_count; ++i) {
        double value = (double)samples[i];
        if (value < low) value = low;
        if (value > high) value = high;
        samples[i] = (float)value;
    }

    result = sinter_audio_bytes_alloc(input.len);
    if (result.data == NULL) {
        free(samples);
        sinter_audio_set_error("out of memory allocating clipped PCM");
        return -1;
    }
    ma_pcm_convert(result.data, format, samples, ma_format_f32, sample_count, ma_dither_mode_none);
    free(samples);
    *out = result;
    return 0;
}

int32_t sinter_audio_dsp_convert(sinter_bytes input, int32_t bits_in, int32_t bits_out, sinter_bytes* out) {
    ma_format format_in;
    ma_format format_out;
    size_t bytes_in;
    size_t bytes_out;
    size_t sample_count;
    sinter_bytes result;

    if (out == NULL) {
        sinter_audio_set_error("invalid DSP output parameters");
        return -1;
    }
    *out = sinter_audio_bytes_empty();
    sinter_audio_clear_error();

    format_in = sinter_audio_format_from_bits(bits_in);
    format_out = sinter_audio_format_from_bits(bits_out);
    if (format_in == ma_format_unknown || format_out == ma_format_unknown) {
        sinter_audio_set_error("unsupported PCM bit depth");
        return -1;
    }
    bytes_in = (size_t)ma_get_bytes_per_sample(format_in);
    bytes_out = (size_t)ma_get_bytes_per_sample(format_out);
    if (bytes_in == 0 || (input.len % bytes_in) != 0) {
        sinter_audio_set_error("PCM byte length is not sample-aligned");
        return -1;
    }
    sample_count = input.len / bytes_in;
    if (sample_count == 0) return 0;
    if (input.data == NULL) {
        sinter_audio_set_error("PCM data pointer is null");
        return -1;
    }
    if (sample_count > ((size_t)-1) / bytes_out) {
        sinter_audio_set_error("converted PCM is too large");
        return -1;
    }

    result = sinter_audio_bytes_alloc(sample_count * bytes_out);
    if (result.data == NULL) {
        sinter_audio_set_error("out of memory converting PCM");
        return -1;
    }
    ma_pcm_convert(result.data, format_out, input.data, format_in, sample_count, ma_dither_mode_none);
    *out = result;
    return 0;
}

int64_t sinter_audio_pcm_sample(sinter_bytes data, int32_t bits, int32_t channels,
                                int32_t frame, int32_t channel) {
    size_t bytes_per_sample;
    size_t index;
    size_t offset;
    const uint8_t* p;

    if (frame < 0 || channel < 0 || channels <= 0) return 0;
    if (bits != 8 && bits != 16 && bits != 24 && bits != 32) return 0;
    bytes_per_sample = (size_t)bits / 8u;
    index = (size_t)frame * (size_t)channels + (size_t)channel;
    offset = index * bytes_per_sample;
    if (data.data == NULL || offset + bytes_per_sample > data.len) return 0;
    p = data.data + offset;

    if (bits == 8) {
        return (int64_t)p[0] - 128;
    } else if (bits == 16) {
        uint16_t u = (uint16_t)((uint16_t)p[0] | ((uint16_t)p[1] << 8));
        return (int64_t)(int16_t)u;
    } else if (bits == 24) {
        uint32_t u = (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16);
        if ((u & 0x00800000u) != 0) u |= 0xFF000000u;
        return (int64_t)(int32_t)u;
    } else {
        uint32_t u = (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
        return (int64_t)(int32_t)u;
    }
}

/* ------------------------------------------------------------------------- */
/* Device capture                                                             */
/* ------------------------------------------------------------------------- */

typedef struct sinter_audio_capture_state {
    ma_uint64 capacity_frames;
    ma_uint32 channels;
    uint8_t* data;
    ma_atomic_uint64 captured;
} sinter_audio_capture_state;

static void sinter_audio_capture_callback(ma_device* device, void* output, const void* input, ma_uint32 frame_count) {
    sinter_audio_capture_state* state = (sinter_audio_capture_state*)device->pUserData;
    ma_uint64 already;
    ma_uint64 want;
    size_t bytes;

    (void)output;
    if (state == NULL || state->data == NULL || input == NULL) return;
    already = ma_atomic_uint64_get(&state->captured);
    if (already >= state->capacity_frames) return;
    want = state->capacity_frames - already;
    if ((ma_uint64)frame_count < want) want = (ma_uint64)frame_count;
    bytes = (size_t)want * (size_t)state->channels * sizeof(ma_int16);
    if (bytes > 0) {
        memcpy(state->data + (size_t)already * (size_t)state->channels * sizeof(ma_int16), input, bytes);
    }
    ma_atomic_uint64_set(&state->captured, already + want);
}

int32_t sinter_audio_capture(int64_t frames, int32_t sample_rate, int32_t channels,
                             sinter_bytes* out, int32_t* out_frames) {
    sinter_audio_capture_state state;
    ma_context* context;
    ma_device_config config;
    ma_device device;
    ma_result result;
    uint64_t timeout_ms;
    uint64_t waited_ms;
    ma_uint64 captured;
    size_t total_bytes;
    sinter_bytes data;

    if (out == NULL) {
        sinter_audio_set_error("invalid capture output parameters");
        return -1;
    }
    *out = sinter_audio_bytes_empty();
    if (out_frames != NULL) *out_frames = 0;
    sinter_audio_clear_error();

    if (frames <= 0) {
        sinter_audio_set_error("capture frame count must be positive");
        return -1;
    }
    if (frames > (int64_t)0x7FFFFFFF) {
        sinter_audio_set_error("capture frame count exceeds the 32-bit limit");
        return -1;
    }
    if (channels <= 0 || channels > MA_MAX_CHANNELS) {
        sinter_audio_set_error("capture channel count is out of range");
        return -1;
    }
    if (sample_rate <= 0) {
        sinter_audio_set_error("capture sample rate must be positive");
        return -1;
    }
    if ((uint64_t)frames > ((size_t)-1) / ((size_t)channels * sizeof(ma_int16))) {
        sinter_audio_set_error("capture buffer is too large");
        return -1;
    }

    total_bytes = (size_t)frames * (size_t)channels * sizeof(ma_int16);
    data = sinter_audio_bytes_alloc(total_bytes);
    if (data.data == NULL) {
        sinter_audio_set_error("out of memory allocating capture buffer");
        return -1;
    }

    memset(&state, 0, sizeof(state));
    state.capacity_frames = (ma_uint64)frames;
    state.channels = (ma_uint32)channels;
    state.data = data.data;
    ma_atomic_uint64_set(&state.captured, 0);

    context = sinter_audio_context_new();
    if (context == NULL) {
        sinter_audio_bytes_release(&data);
        return -1;
    }

    config = ma_device_config_init(ma_device_type_capture);
    config.capture.format = ma_format_s16;
    config.capture.channels = (ma_uint32)channels;
    config.sampleRate = (ma_uint32)sample_rate;
    config.dataCallback = sinter_audio_capture_callback;
    config.pUserData = &state;

    result = ma_device_init(context, &config, &device);
    if (result != MA_SUCCESS) {
        sinter_audio_set_error_result("audio capture device init failed", result);
        ma_context_uninit(context);
        free(context);
        sinter_audio_bytes_release(&data);
        return -1;
    }
    result = ma_device_start(&device);
    if (result != MA_SUCCESS) {
        sinter_audio_set_error_result("audio capture start failed", result);
        ma_device_uninit(&device);
        ma_context_uninit(context);
        free(context);
        sinter_audio_bytes_release(&data);
        return -1;
    }

    timeout_ms = ((uint64_t)frames * 1000u) / (uint64_t)sample_rate + 2000u;
    if (timeout_ms > 30000u) timeout_ms = 30000u;
    waited_ms = 0;
    while (waited_ms < timeout_ms) {
        if (ma_atomic_uint64_get(&state.captured) >= state.capacity_frames) break;
        ma_sleep(10);
        waited_ms += 10;
    }

    (void)ma_device_stop(&device);
    ma_device_uninit(&device);
    ma_context_uninit(context);
    free(context);

    captured = ma_atomic_uint64_get(&state.captured);
    if (captured < state.capacity_frames) {
        sinter_audio_bytes_release(&data);
        sinter_audio_set_error("audio capture did not deliver the requested frames");
        return -1;
    }
    *out = data;
    if (out_frames != NULL) *out_frames = (int32_t)captured;
    return 0;
}

/* ------------------------------------------------------------------------- */
/* Engine / Sound (audio_full)                                                */
/* ------------------------------------------------------------------------- */

void* sinter_audio_engine_new(void) {
    ma_engine_config config;
    ma_engine* engine;
    ma_result result;

    sinter_audio_clear_error();
    engine = (ma_engine*)malloc(sizeof(ma_engine));
    if (engine == NULL) {
        sinter_audio_set_error("out of memory allocating audio engine");
        return NULL;
    }
    config = ma_engine_config_init();
    config.pLog = sinter_audio_get_log();
    result = ma_engine_init(&config, engine);
    if (result != MA_SUCCESS) {
        sinter_audio_set_error_result("audio engine init failed (no playback device?)", result);
        free(engine);
        return NULL;
    }
    return engine;
}

void sinter_audio_engine_free(void* handle) {
    if (handle == NULL) return;
    ma_engine_uninit((ma_engine*)handle);
    free(handle);
}

int64_t sinter_audio_engine_ready(void* handle) {
    return handle != NULL ? 1 : 0;
}

int32_t sinter_audio_engine_set_volume(void* handle, double volume) {
    ma_result result;
    sinter_audio_clear_error();
    if (handle == NULL) {
        sinter_audio_set_error("audio engine is not initialized");
        return -1;
    }
    result = ma_engine_set_volume((ma_engine*)handle, (float)volume);
    if (result != MA_SUCCESS) {
        sinter_audio_set_error_result("setting engine volume failed", result);
        return -1;
    }
    return 0;
}

double sinter_audio_engine_get_volume(void* handle) {
    if (handle == NULL) return 0.0;
    return (double)ma_engine_get_volume((ma_engine*)handle);
}

typedef struct sinter_audio_sound {
    ma_sound sound;
    ma_decoder decoder;
    ma_bool32 sound_ready;
    ma_bool32 decoder_ready;
    uint8_t* memory;
} sinter_audio_sound;

static void sinter_audio_sound_free_internal(sinter_audio_sound* sound) {
    if (sound == NULL) return;
    if (sound->sound_ready) {
        ma_sound_uninit(&sound->sound);
        sound->sound_ready = MA_FALSE;
    }
    if (sound->decoder_ready) {
        ma_decoder_uninit(&sound->decoder);
        sound->decoder_ready = MA_FALSE;
    }
    free(sound->memory);
    sound->memory = NULL;
    free(sound);
}

static sinter_audio_sound* sinter_audio_sound_alloc(void) {
    sinter_audio_sound* sound = (sinter_audio_sound*)calloc(1, sizeof(sinter_audio_sound));
    if (sound == NULL) sinter_audio_set_error("out of memory allocating sound");
    return sound;
}

static int32_t sinter_audio_sound_attach(sinter_audio_sound* sound, void* engine) {
    ma_result result = ma_sound_init_from_data_source((ma_engine*)engine, (ma_data_source*)&sound->decoder, 0, NULL, &sound->sound);
    if (result != MA_SUCCESS) {
        sinter_audio_set_error_result("sound init failed", result);
        return -1;
    }
    sound->sound_ready = MA_TRUE;
    return 0;
}

void* sinter_audio_sound_from_file(void* engine, sinter_string path) {
    ma_decoder_config config;
    ma_result result;
    sinter_audio_sound* sound;
    char* cpath;

    sinter_audio_clear_error();
    if (engine == NULL) {
        sinter_audio_set_error("audio engine is not initialized");
        return NULL;
    }
    cpath = sinter_audio_cstr(path);
    if (cpath == NULL) {
        sinter_audio_set_error("out of memory copying sound path");
        return NULL;
    }
    if (cpath[0] == '\0') {
        free(cpath);
        sinter_audio_set_error("empty sound file path");
        return NULL;
    }
    sound = sinter_audio_sound_alloc();
    if (sound == NULL) {
        free(cpath);
        return NULL;
    }
    config = ma_decoder_config_init(ma_format_s16, 0, 0);
    result = ma_decoder_init_file(cpath, &config, &sound->decoder);
    free(cpath);
    if (result != MA_SUCCESS) {
        sinter_audio_set_error_result("cannot open sound file", result);
        free(sound);
        return NULL;
    }
    sound->decoder_ready = MA_TRUE;
    if (sinter_audio_sound_attach(sound, engine) != 0) {
        sinter_audio_sound_free_internal(sound);
        return NULL;
    }
    return sound;
}

void* sinter_audio_sound_from_bytes(void* engine, sinter_bytes data) {
    ma_decoder_config config;
    ma_result result;
    sinter_audio_sound* sound;
    uint8_t* copy;

    sinter_audio_clear_error();
    if (engine == NULL) {
        sinter_audio_set_error("audio engine is not initialized");
        return NULL;
    }
    if (data.data == NULL || data.len == 0) {
        sinter_audio_set_error("empty sound data");
        return NULL;
    }
    copy = (uint8_t*)malloc(data.len);
    if (copy == NULL) {
        sinter_audio_set_error("out of memory copying sound data");
        return NULL;
    }
    memcpy(copy, data.data, data.len);
    sound = sinter_audio_sound_alloc();
    if (sound == NULL) {
        free(copy);
        return NULL;
    }
    config = ma_decoder_config_init(ma_format_s16, 0, 0);
    result = ma_decoder_init_memory(copy, data.len, &config, &sound->decoder);
    if (result != MA_SUCCESS) {
        free(copy);
        free(sound);
        sinter_audio_set_error_result("unsupported or corrupt sound data", result);
        return NULL;
    }
    sound->decoder_ready = MA_TRUE;
    sound->memory = copy;
    if (sinter_audio_sound_attach(sound, engine) != 0) {
        sinter_audio_sound_free_internal(sound);
        return NULL;
    }
    return sound;
}

void sinter_audio_sound_free(void* handle) {
    sinter_audio_sound_free_internal((sinter_audio_sound*)handle);
}

int32_t sinter_audio_sound_play(void* handle) {
    ma_result result;
    sinter_audio_clear_error();
    if (handle == NULL) {
        sinter_audio_set_error("sound is not initialized");
        return -1;
    }
    result = ma_sound_start(&((sinter_audio_sound*)handle)->sound);
    if (result != MA_SUCCESS) {
        sinter_audio_set_error_result("starting sound failed", result);
        return -1;
    }
    return 0;
}

int32_t sinter_audio_sound_stop(void* handle) {
    ma_result result;
    sinter_audio_clear_error();
    if (handle == NULL) {
        sinter_audio_set_error("sound is not initialized");
        return -1;
    }
    result = ma_sound_stop(&((sinter_audio_sound*)handle)->sound);
    if (result != MA_SUCCESS) {
        sinter_audio_set_error_result("stopping sound failed", result);
        return -1;
    }
    return 0;
}

int64_t sinter_audio_sound_is_playing(void* handle) {
    if (handle == NULL) return 0;
    return ma_sound_is_playing(&((sinter_audio_sound*)handle)->sound) ? 1 : 0;
}

int64_t sinter_audio_sound_at_end(void* handle) {
    if (handle == NULL) return 0;
    return ma_sound_at_end(&((sinter_audio_sound*)handle)->sound) ? 1 : 0;
}

void sinter_audio_sound_set_volume(void* handle, double volume) {
    if (handle == NULL) return;
    ma_sound_set_volume(&((sinter_audio_sound*)handle)->sound, (float)volume);
}

double sinter_audio_sound_get_volume(void* handle) {
    if (handle == NULL) return 0.0;
    return (double)ma_sound_get_volume(&((sinter_audio_sound*)handle)->sound);
}

void sinter_audio_sound_set_pan(void* handle, double pan) {
    if (handle == NULL) return;
    ma_sound_set_pan(&((sinter_audio_sound*)handle)->sound, (float)pan);
}

double sinter_audio_sound_get_pan(void* handle) {
    if (handle == NULL) return 0.0;
    return (double)ma_sound_get_pan(&((sinter_audio_sound*)handle)->sound);
}

void sinter_audio_sound_set_looping(void* handle, int64_t looping) {
    if (handle == NULL) return;
    ma_sound_set_looping(&((sinter_audio_sound*)handle)->sound, looping ? MA_TRUE : MA_FALSE);
}

int64_t sinter_audio_sound_is_looping(void* handle) {
    if (handle == NULL) return 0;
    return ma_sound_is_looping(&((sinter_audio_sound*)handle)->sound) ? 1 : 0;
}

int64_t sinter_audio_sound_length_frames(void* handle) {
    ma_uint64 length = 0;
    if (handle == NULL) return -1;
    if (ma_sound_get_length_in_pcm_frames(&((sinter_audio_sound*)handle)->sound, &length) != MA_SUCCESS) return -1;
    return (int64_t)length;
}

int32_t sinter_audio_sound_seek(void* handle, int64_t frame) {
    ma_result result;
    sinter_audio_clear_error();
    if (handle == NULL) {
        sinter_audio_set_error("sound is not initialized");
        return -1;
    }
    if (frame < 0) {
        sinter_audio_set_error("sound seek frame must be non-negative");
        return -1;
    }
    result = ma_sound_seek_to_pcm_frame(&((sinter_audio_sound*)handle)->sound, (ma_uint64)frame);
    if (result != MA_SUCCESS) {
        sinter_audio_set_error_result("seeking sound failed", result);
        return -1;
    }
    return 0;
}

int32_t sinter_audio_sound_format(void* handle, int32_t* out_channels, int32_t* out_rate) {
    ma_uint32 channels = 0;
    ma_uint32 rate = 0;
    if (out_channels != NULL) *out_channels = 0;
    if (out_rate != NULL) *out_rate = 0;
    if (handle == NULL) return -1;
    if (ma_data_source_get_data_format((ma_data_source*)&((sinter_audio_sound*)handle)->decoder,
                                       NULL, &channels, &rate, NULL, 0) != MA_SUCCESS) return -1;
    if (out_channels != NULL) *out_channels = (int32_t)channels;
    if (out_rate != NULL) *out_rate = (int32_t)rate;
    return 0;
}
