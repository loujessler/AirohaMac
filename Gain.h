#pragma once
#include <CoreAudio/CoreAudio.h>
#include <stdatomic.h>

typedef struct {
    _Atomic float target;
    _Atomic unsigned rendered;
    _Atomic bool invalidLayout;
    bool measure;
    _Atomic float inputPeak, outputPeak;
    float previous;
} GainState;

float volumeGain(float volume);
void renderGain(GainState *state, const AudioBufferList *input, AudioBufferList *output);
