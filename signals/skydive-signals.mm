// Reports whether Skydive is running, and whether macOS says it is using the
// microphone. A second opinion for tests, to compare with Skydive's own menu.
// STATUS: source for review. Never built, never run.
//
// It only reads. It opens, presses and quits nothing, records no sound, and
// uses no network. It prints one line:
//
//   NOT RUNNING   no Skydive process was found
//   ACTIVE        Skydive is using a microphone
//   IDLE          macOS doesn't show it using one. NOT proof that voice is off:
//                 macOS can credit the use to one of its own services
//   UNKNOWN       macOS didn't answer
//
// The part between the COPIED marks is from Skywake, unchanged:
//   https://github.com/wjayesh/skywake, revision 7c73c63
//   Sources/Activation.hpp (the MicState line) and Sources/SkydiveState.h
//   Copyright (c) 2026 casperamy. MIT License, in LICENSE-skywake.txt.
// The app identifiers in it are Skywake's. We haven't confirmed them.

#import <AppKit/AppKit.h>
#import <CoreAudio/CoreAudio.h>

// COPIED: start
enum class MicState { idle, active, unknown };

// Query the input streams of this process alone. Other apps can use the
// same microphone and the Skydive process remains alive between sessions.
static inline MicState inputState(pid_t pid, NSMutableSet *inputs) {
    AudioObjectPropertyAddress lookup = {kAudioHardwarePropertyTranslatePIDToProcessObject,
        kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain};
    AudioObjectID object = kAudioObjectUnknown;
    UInt32 size = sizeof(object);
    if (AudioObjectGetPropertyData(kAudioObjectSystemObject, &lookup, sizeof(pid), &pid,
                                   &size, &object) != noErr) return MicState::unknown;
    if (object == kAudioObjectUnknown) return MicState::idle;
    [inputs addObject:@(object)];
    AudioObjectPropertyAddress input = {kAudioProcessPropertyIsRunningInput,
        kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain};
    UInt32 active = 0;
    size = sizeof(active);
    if (AudioObjectGetPropertyData(object, &input, 0, nullptr, &size, &active) != noErr)
        return MicState::unknown;
    return active ? MicState::active : MicState::idle;
}

static inline MicState skydiveMic(NSMutableSet *inputs = nil) {
    MicState state = MicState::idle;
    for (NSString *identifier in @[@"com.openai.sky.dive", @"com.openai.sky.dive.agent"]) {
        for (NSRunningApplication *client in [NSRunningApplication runningApplicationsWithBundleIdentifier:identifier]) {
            if (client.terminated) continue;
            auto current = inputState(client.processIdentifier, inputs);
            if (current == MicState::active) state = current;
            if (current == MicState::unknown && state != MicState::active) state = current;
        }
    }
    return state;
}
// COPIED: end

static bool skydiveIsRunning() {
    for (NSString *identifier in @[@"com.openai.sky.dive", @"com.openai.sky.dive.agent"])
        if ([NSRunningApplication runningApplicationsWithBundleIdentifier:identifier].count) return true;
    return false;
}

int main() {
    @autoreleasepool {
        if (!skydiveIsRunning()) {
            puts("NOT RUNNING");
            return 0;
        }
        switch (skydiveMic()) {
            case MicState::active: puts("ACTIVE"); break;
            case MicState::idle: puts("IDLE"); break;
            case MicState::unknown: puts("UNKNOWN"); break;
        }
    }
    return 0;
}
