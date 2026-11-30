#include "Gain.h"
#include <math.h>
#include <string.h>

float volumeGain(float volume) {
    if (!isfinite(volume) || volume <= 0) return 0;
    return fminf(volume, 1) * fminf(volume, 1);
}

static unsigned channels(const AudioBufferList *list) {
    unsigned total = 0;
    for (unsigned i = 0; list && i < list->mNumberBuffers; ++i)
        total += list->mBuffers[i].mNumberChannels;
    return total;
}

static float peak(const AudioBufferList *list) {
    float result = 0;
    for (unsigned i = 0; i < list->mNumberBuffers; ++i) {
        const AudioBuffer *buffer = &list->mBuffers[i];
        const float *samples = buffer->mData;
        if (!samples) continue;
        for (unsigned j = 0; j < buffer->mDataByteSize / sizeof(float); ++j)
            result = fmaxf(result, fabsf(samples[j]));
    }
    return result;
}

void renderGain(GainState *state, const AudioBufferList *input, AudioBufferList *output) {
    if (!output) return;
    for (unsigned i = 0; i < output->mNumberBuffers; ++i) {
        AudioBuffer *b = &output->mBuffers[i];
        if (b->mData) memset(b->mData, 0, b->mDataByteSize);
    }

    unsigned count = channels(output);
    if (!count || count > 2 || count != channels(input)) {
        atomic_store_explicit(&state->invalidLayout, true, memory_order_relaxed);
        return;
    }

    float gain = atomic_load_explicit(&state->target, memory_order_relaxed);
    unsigned ib = 0, ob = 0, ic = 0, oc = 0;
    for (unsigned c = 0; c < count; ++c) {
        while (!input->mBuffers[ib].mNumberChannels) ++ib;
        while (!output->mBuffers[ob].mNumberChannels) ++ob;
        const AudioBuffer *in = &input->mBuffers[ib];
        AudioBuffer *out = &output->mBuffers[ob];
        unsigned framesIn = in->mDataByteSize / (sizeof(float) * in->mNumberChannels);
        unsigned framesOut = out->mDataByteSize / (sizeof(float) * out->mNumberChannels);
        unsigned frames = framesIn < framesOut ? framesIn : framesOut;
        if (in->mData && out->mData && gain > 0 && frames) {
            const float *src = (const float *)in->mData + ic;
            float *dst = (float *)out->mData + oc;
            float step = (gain - state->previous) / frames;
            for (unsigned f = 0; f < frames; ++f)
                dst[f * out->mNumberChannels] = src[f * in->mNumberChannels] * (state->previous + (f + 1) * step);
        }
        if (++ic == in->mNumberChannels) { ++ib; ic = 0; }
        if (++oc == out->mNumberChannels) { ++ob; oc = 0; }
    }
    state->previous = gain;
    if (state->measure) {
        atomic_store_explicit(&state->inputPeak, peak(input), memory_order_relaxed);
        atomic_store_explicit(&state->outputPeak, peak(output), memory_order_relaxed);
    }
    atomic_fetch_add_explicit(&state->rendered, 1, memory_order_relaxed);
}
