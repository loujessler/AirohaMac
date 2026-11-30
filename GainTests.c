#include "Gain.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>

typedef struct {
    UInt32 mNumberBuffers;
    AudioBuffer mBuffers[2];
} StereoBuffers;

int main(void) {
    float source[] = {0.5f, -0.25f, -0.125f, 0.375f};
    float left[2] = {0}, right[2] = {0};
    AudioBufferList input = {1, {{2, sizeof(source), source}}};
    StereoBuffers output = {2, {{1, sizeof(left), left}, {1, sizeof(right), right}}};
    GainState state = {0};

    for (unsigned i = 0; i <= 16; ++i) {
        float level = (float)i / 16;
        atomic_store(&state.target, volumeGain(level));
        renderGain(&state, &input, (AudioBufferList *)&output);
        renderGain(&state, &input, (AudioBufferList *)&output);
        for (unsigned f = 0; f < 2; ++f) {
            assert(fabsf(left[f] - source[2*f] * level * level) < 1e-6f);
            assert(fabsf(right[f] - source[2*f+1] * level * level) < 1e-6f);
        }
    }
    atomic_store(&state.target, 0);
    renderGain(&state, &input, (AudioBufferList *)&output);
    assert(left[0] == 0 && right[1] == 0);
    assert(!atomic_load(&state.invalidLayout));
    left[0] = 1;
    renderGain(&state, NULL, (AudioBufferList *)&output);
    assert(atomic_load(&state.invalidLayout) && left[0] == 0);
    assert(volumeGain(NAN) == 0 && volumeGain(-1) == 0 && volumeGain(2) == 1);
    puts("17 levels, stereo layout conversion, mute and invalid input passed");
}
