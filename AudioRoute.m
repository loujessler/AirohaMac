#import "AudioRoute.h"
#import "Gain.h"
#import <CoreAudio/CoreAudio.h>
#import <CoreAudio/AudioHardwareTapping.h>
#import <CoreAudio/CATapDescription.h>
#import <AudioToolbox/AudioToolbox.h>
#import <unistd.h>

static NSString *const BindingKey = @"HeadphoneOutputUID";
static const float InitialVolume = 0.125f;
static const AudioObjectPropertyScope Global = kAudioObjectPropertyScopeGlobal;
static const AudioObjectPropertyScope Output = kAudioObjectPropertyScopeOutput;
static const AudioObjectPropertyScope Input = kAudioObjectPropertyScopeInput;
static const AudioObjectID System = kAudioObjectSystemObject;
static const AudioObjectPropertySelector Volume = kAudioHardwareServiceDeviceProperty_VirtualMainVolume;
static const AudioObjectPropertySelector Mute = kAudioDevicePropertyMute;

static AudioObjectPropertyAddress address(AudioObjectPropertySelector key, AudioObjectPropertyScope scope) {
    return (AudioObjectPropertyAddress){key, scope, kAudioObjectPropertyElementMain};
}

static OSStatus get(AudioObjectID id, AudioObjectPropertySelector key, AudioObjectPropertyScope scope, void *value, UInt32 size) {
    AudioObjectPropertyAddress a = address(key, scope);
    return AudioObjectGetPropertyData(id, &a, 0, NULL, &size, value);
}

static OSStatus put(AudioObjectID id, AudioObjectPropertySelector key, AudioObjectPropertyScope scope, const void *value, UInt32 size) {
    AudioObjectPropertyAddress a = address(key, scope);
    return AudioObjectSetPropertyData(id, &a, 0, NULL, size, value);
}

static AudioDeviceID targetDevice(NSString *targetUID) {
    if (!targetUID.length) return 0;
    AudioObjectPropertyAddress a = address(kAudioHardwarePropertyTranslateUIDToDevice, Global);
    CFStringRef uid = (__bridge CFStringRef)targetUID;
    AudioDeviceID id = 0;
    UInt32 size = sizeof(id);
    if (AudioObjectGetPropertyData(System, &a, sizeof(uid), &uid, &size, &id) != noErr) return 0;
    UInt32 alive = 0;
    if (!id || get(id, kAudioDevicePropertyDeviceIsAlive, Global, &alive, sizeof(alive)) != noErr || !alive) return 0;
    return id;
}

static NSString *stringProperty(AudioDeviceID device, AudioObjectPropertySelector key) {
    CFStringRef value = NULL;
    if (get(device, key, Global, &value, sizeof(value)) != noErr) return nil;
    return CFBridgingRelease(value);
}

static int streamCount(AudioDeviceID id, AudioObjectPropertyScope scope) {
    AudioObjectPropertyAddress a = address(kAudioDevicePropertyStreams, scope);
    UInt32 size = 0;
    if (AudioObjectGetPropertyDataSize(id, &a, 0, NULL, &size) != noErr) return -1;
    return (int)(size / sizeof(AudioStreamID));
}

static NSString *headphoneUID(AudioDeviceID device) {
    UInt32 transport = 0, alive = 0;
    if (!device || get(device, kAudioDevicePropertyTransportType, Global, &transport, sizeof(transport)) ||
        (transport != kAudioDeviceTransportTypeBluetooth && transport != kAudioDeviceTransportTypeBluetoothLE) ||
        get(device, kAudioDevicePropertyDeviceIsAlive, Global, &alive, sizeof(alive)) || !alive ||
        streamCount(device, Output) != 1 || streamCount(device, Input) != 0) return nil;
    NSString *uid = stringProperty(device, kAudioDevicePropertyDeviceUID);
    NSString *pattern = @"^[0-9A-Fa-f]{2}([:-][0-9A-Fa-f]{2}){5}:output$";
    if (!uid || [uid rangeOfString:pattern options:NSRegularExpressionSearch].location == NSNotFound) return nil;
    return uid;
}

static AudioDeviceID defaultOutput(void) {
    AudioDeviceID device = 0;
    get(System, kAudioHardwarePropertyDefaultOutputDevice, Global, &device, sizeof(device));
    return device;
}

static BOOL streamFormat(AudioDeviceID device, AudioObjectPropertyScope scope, AudioStreamBasicDescription *format) {
    AudioStreamID stream = 0;
    if (streamCount(device, scope) != 1 ||
        get(device, kAudioDevicePropertyStreams, scope, &stream, sizeof(stream)) != noErr) return NO;
    return get(stream, kAudioStreamPropertyVirtualFormat, Global, format, sizeof(*format)) == noErr;
}

static BOOL compatiblePCM(AudioStreamBasicDescription f) {
    return f.mFormatID == kAudioFormatLinearPCM && f.mBitsPerChannel == 32 &&
           (f.mFormatFlags & kAudioFormatFlagIsFloat) && !(f.mFormatFlags & kAudioFormatFlagIsBigEndian) &&
           (f.mChannelsPerFrame == 1 || f.mChannelsPerFrame == 2) &&
           f.mBytesPerFrame == sizeof(float) * ((f.mFormatFlags & kAudioFormatFlagIsNonInterleaved) ? 1 : f.mChannelsPerFrame);
}

static OSStatus render(AudioObjectID device, const AudioTimeStamp *now, const AudioBufferList *input,
                       const AudioTimeStamp *inputTime, AudioBufferList *output, const AudioTimeStamp *outputTime, void *context) {
    renderGain(context, input, output);
    return noErr;
}

@implementation AudioRoute {
    AudioDeviceID _device, _aggregate;
    AudioObjectID _tap;
    AudioDeviceIOProcID _proc;
    GainState _gain;
    AudioObjectPropertyListenerBlock _change;
    NSTimer *_timer;
    NSString *_status;
    BOOL _active, _failed, _stopped, _selectOnStart;
    float _volume;
    Float64 _rate;
    NSTimeInterval _deadline, _settleUntil, _retryAt;
    AudioDeviceID _lastOutput;
    NSTimeInterval _selectionDeadline;
}

@synthesize active = _active, failed = _failed, volume = _volume;

- (NSString *)status {
    if (_selectionDeadline > NSProcessInfo.processInfo.systemUptime) return NSLocalizedString(@"Choose an output in Sound Settings", nil);
    return _status;
}

- (void)setStatus:(NSString *)text {
    if (![_status isEqualToString:text]) {
        _status = [text copy];
        NSLog(@"%@", text);
    }
}

- (void)watch:(BOOL)add object:(AudioObjectID)obj selector:(AudioObjectPropertySelector)key scope:(AudioObjectPropertyScope)scope {
    AudioObjectPropertyAddress a = address(key, scope);
    if (add) AudioObjectAddPropertyListenerBlock(obj, &a, dispatch_get_main_queue(), _change);
    else AudioObjectRemovePropertyListenerBlock(obj, &a, dispatch_get_main_queue(), _change);
}

- (void)startMonitoring {
    _headphoneUID = [NSUserDefaults.standardUserDefaults stringForKey:BindingKey];
    _gain.measure = [NSProcessInfo.processInfo.arguments containsObject:@"--measure"];
    __weak AudioRoute *weakSelf = self;
    _change = ^(UInt32 count, const AudioObjectPropertyAddress *events) { [weakSelf refresh]; };
    [self watch:YES object:System selector:kAudioHardwarePropertyDevices scope:Global];
    [self watch:YES object:System selector:kAudioHardwarePropertyDefaultOutputDevice scope:Global];
    _timer = [NSTimer timerWithTimeInterval:0.25 repeats:YES block:^(NSTimer *timer) { [weakSelf refresh]; }];
    [[NSRunLoop mainRunLoop] addTimer:_timer forMode:NSRunLoopCommonModes];
    [self refresh];
}

- (NSDictionary<NSString *, NSString *> *)connectedHeadphones {
    AudioObjectPropertyAddress a = address(kAudioHardwarePropertyDevices, Global);
    UInt32 bytes = 0;
    if (AudioObjectGetPropertyDataSize(System, &a, 0, NULL, &bytes) || !bytes) return @{};
    NSMutableData *storage = [NSMutableData dataWithLength:bytes];
    AudioDeviceID *devices = storage.mutableBytes;
    if (AudioObjectGetPropertyData(System, &a, 0, NULL, &bytes, devices)) return @{};
    NSMutableDictionary *result = [NSMutableDictionary dictionary];
    for (NSUInteger i = 0; i < bytes / sizeof(*devices); i++) {
        NSString *uid = headphoneUID(devices[i]);
        if (!uid) continue;
        NSString *mac = [[[uid substringToIndex:17] stringByReplacingOccurrencesOfString:@"-" withString:@":"] uppercaseString];
        NSString *name = stringProperty(devices[i], kAudioObjectPropertyName) ?: @"Bluetooth";
        result[uid] = [NSString stringWithFormat:@"%@  ·  %@", name, mac];
    }
    return result;
}

- (void)bindHeadphoneUID:(NSString *)uid {
    _selectionDeadline = 0;
    if ([_headphoneUID isEqualToString:uid]) return;
    if (uid && ![headphoneUID(targetDevice(uid)) isEqualToString:uid]) return;
    if (_device && _device == targetDevice(_headphoneUID) && ![self muteTarget]) {
        [self setStatus:NSLocalizedString(@"Couldn’t mute the previous earbuds", nil)];
        return;
    }
    _headphoneUID = [uid copy];
    if (uid) [NSUserDefaults.standardUserDefaults setObject:uid forKey:BindingKey];
    else [NSUserDefaults.standardUserDefaults removeObjectForKey:BindingKey];
    [self refresh];
}

- (void)waitForOutputSelection {
    _lastOutput = defaultOutput();
    _selectOnStart = NO;
    _selectionDeadline = NSProcessInfo.processInfo.systemUptime + 120;
}

- (BOOL)muteTarget {
    atomic_store(&_gain.target, 0);
    if (!_device || _device != targetDevice(_headphoneUID)) return NO;
    UInt32 muted = 1;
    if (put(_device, Mute, Output, &muted, sizeof(muted)) == noErr) return YES;
    float zero = 0;
    return put(_device, Volume, Output, &zero, sizeof(zero)) == noErr;
}

- (void)tearDown {
    _active = NO;
    atomic_store(&_gain.target, 0);
    if (_proc) {
        AudioDeviceStop(_aggregate, _proc);
        AudioDeviceDestroyIOProcID(_aggregate, _proc);
        _proc = NULL;
    }
    if (_aggregate) { AudioHardwareDestroyAggregateDevice(_aggregate); _aggregate = 0; }
    if (_tap) { AudioHardwareDestroyProcessTap(_tap); _tap = 0; }
    _gain.previous = 0;
    atomic_store(&_gain.rendered, 0);
    atomic_store(&_gain.invalidLayout, false);
}

- (void)fail:(NSString *)step code:(OSStatus)code {
    [self muteTarget];
    [self tearDown];
    _failed = YES;
    [self setStatus:[NSString stringWithFormat:@"%@ (%d)", step, (int)code]];
}

- (void)prepare {
    _failed = NO;
    _retryAt = 0;
    if (![self muteTarget]) { [self fail:NSLocalizedString(@"Couldn’t mute the earbuds", nil) code:-1]; return; }
    if (streamCount(_device, Input) != 0 || streamCount(_device, Output) != 1) {
        [self fail:NSLocalizedString(@"Waiting for the audio profile", nil) code:-1];
        _retryAt = NSProcessInfo.processInfo.systemUptime + 3;
        return;
    }
    AudioObjectPropertyAddress a = address(kAudioHardwarePropertyTranslatePIDToProcessObject, Global);
    pid_t pid = getpid();
    UInt32 size = sizeof(AudioObjectID);
    AudioObjectID selfID = 0;
    OSStatus err = AudioObjectGetPropertyData(System, &a, sizeof(pid), &pid, &size, &selfID);
    if (err || !selfID) { [self fail:NSLocalizedString(@"Couldn’t identify the audio process", nil) code:err]; return; }

    CATapDescription *desc = [[CATapDescription alloc] initExcludingProcesses:@[@(selfID)]
                                                                 andDeviceUID:_headphoneUID withStream:0];
    desc.name = @"Airoha Mac";
    desc.privateTap = YES;
    desc.muteBehavior = CATapMuted;
    err = AudioHardwareCreateProcessTap(desc, &_tap);
    if (err) { [self fail:NSLocalizedString(@"Check system audio recording permission", nil) code:err]; return; }

    NSDictionary *config = @{
        @kAudioAggregateDeviceNameKey: @"Airoha Mac",
        @kAudioAggregateDeviceUIDKey: NSUUID.UUID.UUIDString,
        @kAudioAggregateDeviceIsPrivateKey: @YES,
        @kAudioAggregateDeviceMainSubDeviceKey: _headphoneUID,
        @kAudioAggregateDeviceSubDeviceListKey: @[@{ @kAudioSubDeviceUIDKey: _headphoneUID }],
        @kAudioAggregateDeviceTapListKey: @[@{ @kAudioSubTapUIDKey: desc.UUID.UUIDString,
                                               @kAudioSubTapDriftCompensationKey: @YES }],
        @kAudioAggregateDeviceTapAutoStartKey: @NO
    };
    err = AudioHardwareCreateAggregateDevice((__bridge CFDictionaryRef)config, &_aggregate);
    if (err) { [self fail:NSLocalizedString(@"Couldn’t create the audio device", nil) code:err]; return; }
    _deadline = NSProcessInfo.processInfo.systemUptime + 8;
    [self setStatus:NSLocalizedString(@"Preparing the audio output…", nil)];
}

- (void)startRenderer {
    AudioStreamBasicDescription in = {0}, out = {0};
    if (!streamFormat(_aggregate, Input, &in) || !streamFormat(_aggregate, Output, &out) ||
        !compatiblePCM(in) || !compatiblePCM(out) ||
        in.mChannelsPerFrame != out.mChannelsPerFrame || in.mSampleRate != out.mSampleRate) {
        if (NSProcessInfo.processInfo.systemUptime >= _deadline) {
            [self fail:NSLocalizedString(@"Couldn’t match the audio formats", nil) code:-1];
            _retryAt = NSProcessInfo.processInfo.systemUptime + 3;
        }
        return;
    }
    OSStatus err = AudioDeviceCreateIOProcID(_aggregate, render, &_gain, &_proc);
    if (!err) err = AudioDeviceStart(_aggregate, _proc);
    if (err) {
        [self fail:NSLocalizedString(@"Couldn’t start audio processing", nil) code:err];
        if (err == MACH_RCV_TIMED_OUT) _retryAt = NSProcessInfo.processInfo.systemUptime + 3;
        return;
    }
    _rate = out.mSampleRate;
    _deadline = NSProcessInfo.processInfo.systemUptime + 8;
}

- (void)activate {
    float level = InitialVolume;
    UInt32 unmuted = 0;
    OSStatus err = put(_device, Volume, Output, &level, sizeof(level));
    if (!err) err = put(_device, Mute, Output, &unmuted, sizeof(unmuted));
    if (err) { [self fail:NSLocalizedString(@"Couldn’t set the initial volume", nil) code:err]; return; }
    if (_selectOnStart) {
        _selectOnStart = NO;
        err = put(System, kAudioHardwarePropertyDefaultOutputDevice, Global, &_device, sizeof(_device));
        if (err) { [self fail:NSLocalizedString(@"Couldn’t select the audio output", nil) code:err]; return; }
    }
    _active = YES;
    _settleUntil = NSProcessInfo.processInfo.systemUptime + 1;
    [self setStatus:NSLocalizedString(@"Volume control is on", nil)];
}

- (void)refresh {
    if (_stopped) return;
    if (_selectionDeadline > NSProcessInfo.processInfo.systemUptime) {
        AudioDeviceID output = defaultOutput();
        if (output != _lastOutput) {
            NSString *uid = headphoneUID(output);
            _lastOutput = output;
            if (uid) {
                BOOL same = [uid isEqualToString:_headphoneUID];
                [self bindHeadphoneUID:uid];
                if (!same) return;
            }
        }
    } else {
        _selectionDeadline = 0;
    }
    AudioDeviceID current = targetDevice(_headphoneUID);
    if (current != _device) {
        if (_device) {
            [self watch:NO object:_device selector:Volume scope:Output];
            [self watch:NO object:_device selector:Mute scope:Output];
        }
        [self tearDown];
        _device = current;
        _volume = 0;
        _failed = NO;
        if (current) {
            [self watch:YES object:current selector:Volume scope:Output];
            [self watch:YES object:current selector:Mute scope:Output];
            _selectOnStart = !_selectionDeadline;
            [self prepare];
        }
    }
    if (!_device) {
        [self setStatus:_headphoneUID ? NSLocalizedString(@"Waiting for selected earbuds", nil) : NSLocalizedString(@"Choose your earbuds in the More menu", nil)];
        return;
    }
    if (_failed) {
        UInt32 muted = 1;
        if (!get(_device, Mute, Output, &muted, sizeof(muted)) && !muted) [self muteTarget];
        if (_retryAt && NSProcessInfo.processInfo.systemUptime >= _retryAt) [self retry];
        return;
    }
    if (!_proc) { [self startRenderer]; return; }
    if (atomic_load(&_gain.invalidLayout)) {
        [self fail:NSLocalizedString(@"Audio channel layout changed", nil) code:-1];
        _retryAt = NSProcessInfo.processInfo.systemUptime + 1;
        return;
    }
    if (!_active) {
        if (atomic_load(&_gain.rendered) > 0) [self activate];
        else if (NSProcessInfo.processInfo.systemUptime >= _deadline) [self fail:NSLocalizedString(@"No audio received. Check system audio recording permission.", nil) code:-1];
        if (!_active) return;
    }
    Float64 hz = 0;
    if (get(_device, kAudioDevicePropertyNominalSampleRate, Global, &hz, sizeof(hz)) == noErr && hz > 0 && hz != _rate) {
        [self retry]; return;
    }
    float level = 0;
    UInt32 muted = 1;
    OSStatus err = get(_device, Volume, Output, &level, sizeof(level));
    if (!err) err = get(_device, Mute, Output, &muted, sizeof(muted));
    if (err) { [self fail:NSLocalizedString(@"Couldn’t read the volume", nil) code:err]; return; }
    if (NSProcessInfo.processInfo.systemUptime < _settleUntil && level > InitialVolume) {
        level = InitialVolume;
        put(_device, Volume, Output, &level, sizeof(level));
    }
    _volume = muted ? 0 : level;
    atomic_store_explicit(&_gain.target, volumeGain(_volume), memory_order_relaxed);
    if (_gain.measure) {
        NSLog(@"Meter level=%.4f in=%.7f out=%.7f", _volume,
              atomic_load(&_gain.inputPeak), atomic_load(&_gain.outputPeak));
    }
}

- (void)setListeningVolume:(float)volume {
    if (!_active || _device != targetDevice(_headphoneUID)) return;
    float level = fminf(1, fmaxf(0, volume));
    UInt32 muted = level <= 0;
    OSStatus err = put(_device, Volume, Output, &level, sizeof(level));
    if (!err) err = put(_device, Mute, Output, &muted, sizeof(muted));
    if (err) [self fail:NSLocalizedString(@"Couldn’t change the volume", nil) code:err];
    else [self refresh];
}

- (void)retry {
    if (!_device) return;
    [self muteTarget];
    [self tearDown];
    [self prepare];
}

- (void)stop {
    _stopped = YES;
    [_timer invalidate];
    [self watch:NO object:System selector:kAudioHardwarePropertyDevices scope:Global];
    [self watch:NO object:System selector:kAudioHardwarePropertyDefaultOutputDevice scope:Global];
    if (_device) {
        [self muteTarget];
        [self watch:NO object:_device selector:Volume scope:Output];
        [self watch:NO object:_device selector:Mute scope:Output];
    }
    [self tearDown];
}
@end
