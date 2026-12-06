// Lumen — © 2026 chauhungphong2020 — MIT License
//
// Call recorder: saves Zalo voice calls to a local stereo .m4a
//   left channel  = your microphone, right channel = the other person.
// Works at the AudioUnit layer (fishhook), independent of Zalo's private classes.
// Targets the VoiceProcessingIO unit used by VoIP stacks; an experimental
// switch also accepts RemoteIO. Recordings never leave the device unless you
// share them. Recording a call may require the other party's consent.

#import "LMCore.h"
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <stdatomic.h>
#import <os/lock.h>
#import "fishhook.h"

static NSString * const kEnabled = @"lm_cr_enabled";
static NSString * const kAny     = @"lm_cr_any";

BOOL LMCallRecEnabled(void) { return LMGetBool(kEnabled, NO); }
void LMCallRecSetEnabled(BOOL on) { LMSetBool(kEnabled, on); }
BOOL LMCallRecAnyUnit(void) { return LMGetBool(kAny, NO); }
void LMCallRecSetAnyUnit(BOOL on) { LMSetBool(kAny, on); }

NSURL *LMCallRecDirectory(void) {
    NSURL *base = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    NSURL *dir = [[base URLByAppendingPathComponent:@"Lumen" isDirectory:YES] URLByAppendingPathComponent:@"CallRecords" isDirectory:YES];
    [NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}

#pragma mark - Lock-free mono float ring buffers

#define RING_FRAMES (1u << 20)

typedef struct { float *buf; _Atomic uint64_t w; _Atomic uint64_t r; } Ring;
static Ring gMic, gSpk;
static _Atomic bool gActive = false;
static _Atomic uint32_t gRate = 0;

static void RingReset(Ring *rg) {
    if (!rg->buf) rg->buf = (float *)calloc(RING_FRAMES, sizeof(float)); // never freed: audio threads may still read it
    atomic_store(&rg->w, 0);
    atomic_store(&rg->r, 0);
}

static void RingPush(Ring *rg, const float *src, uint32_t n) {
    if (!rg->buf) return;
    uint64_t w = atomic_load_explicit(&rg->w, memory_order_relaxed);
    uint64_t r = atomic_load_explicit(&rg->r, memory_order_acquire);
    uint64_t freeN = RING_FRAMES - (w - r);
    if (n > freeN) n = (uint32_t)freeN;
    for (uint32_t i = 0; i < n; i++) rg->buf[(w + i) & (RING_FRAMES - 1)] = src[i];
    atomic_store_explicit(&rg->w, w + n, memory_order_release);
}

static uint32_t RingAvail(Ring *rg) {
    return (uint32_t)(atomic_load_explicit(&rg->w, memory_order_acquire) - atomic_load_explicit(&rg->r, memory_order_relaxed));
}

static void RingPop(Ring *rg, float *dst, uint32_t n) {
    uint32_t avail = RingAvail(rg);
    uint32_t take = avail < n ? avail : n;
    uint64_t r = atomic_load_explicit(&rg->r, memory_order_relaxed);
    for (uint32_t i = 0; i < take; i++) dst[i] = rg->buf[(r + i) & (RING_FRAMES - 1)];
    for (uint32_t i = take; i < n; i++) dst[i] = 0.0f;
    atomic_store_explicit(&rg->r, r + take, memory_order_release);
}

#pragma mark - PCM conversion

static void PushAudio(Ring *ring, const AudioBufferList *abl, const AudioStreamBasicDescription *fmt, UInt32 frames, BOOL silent) {
    if (!abl || !fmt || !frames || fmt->mFormatID != kAudioFormatLinearPCM) return;
    uint32_t ch = fmt->mChannelsPerFrame ? fmt->mChannelsPerFrame : 1;
    BOOL nonInter = (fmt->mFormatFlags & kAudioFormatFlagIsNonInterleaved) != 0;
    BOOL isFloat = (fmt->mFormatFlags & kAudioFormatFlagIsFloat) != 0;
    uint32_t bits = fmt->mBitsPerChannel;
    if (!(isFloat && bits == 32) && !(!isFloat && bits == 16)) return;

    float tmp[2048];
    UInt32 done = 0;
    while (done < frames) {
        UInt32 chunk = MIN(frames - done, 2048u);
        for (UInt32 i = 0; i < chunk; i++) {
            float acc = 0;
            if (!silent) {
                for (uint32_t c = 0; c < ch; c++) {
                    const void *base; UInt32 idx;
                    if (nonInter) { if (c >= abl->mNumberBuffers) continue; base = abl->mBuffers[c].mData; idx = done + i; }
                    else { if (abl->mNumberBuffers < 1) continue; base = abl->mBuffers[0].mData; idx = (done + i) * ch + c; }
                    if (!base) continue;
                    acc += isFloat ? ((const float *)base)[idx] : ((const int16_t *)base)[idx] / 32768.0f;
                }
                acc /= (float)ch;
            }
            tmp[i] = acc;
        }
        RingPush(ring, tmp, chunk);
        done += chunk;
    }
}

#pragma mark - Tracked audio units

#define MAX_UNITS 16
typedef struct {
    AudioUnit unit; bool relevant; bool running; bool haveMic, haveSpk;
    AudioStreamBasicDescription micFmt, spkFmt;
} Unit;
static Unit gUnits[MAX_UNITS];
static os_unfair_lock gLock = OS_UNFAIR_LOCK_INIT;
typedef struct { AURenderCallback orig; void *ref; AudioUnit unit; } Wrap;

static Unit *FindUnit(AudioUnit u) {
    for (int i = 0; i < MAX_UNITS; i++) if (gUnits[i].unit == u) return &gUnits[i];
    return NULL;
}

static OSStatus (*o_Render)(AudioUnit, AudioUnitRenderActionFlags *, const AudioTimeStamp *, UInt32, UInt32, AudioBufferList *);
static OSStatus (*o_SetProp)(AudioUnit, AudioUnitPropertyID, AudioUnitScope, AudioUnitElement, const void *, UInt32);
static OSStatus (*o_New)(AudioComponent, AudioComponentInstance *);
static OSStatus (*o_Dispose)(AudioComponentInstance);
static OSStatus (*o_Start)(AudioUnit);
static OSStatus (*o_Stop)(AudioUnit);

#pragma mark - Recording session

static dispatch_queue_t gQ;
static dispatch_source_t gTimer;
static AVAudioFile *gFile;
static NSURL *gURL;
static uint64_t gWritten;
static int gRunning;

static void Toast(NSString *text) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *win = nil;
        for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
            if (![sc isKindOfClass:[UIWindowScene class]]) continue;
            for (UIWindow *w in ((UIWindowScene *)sc).windows) if (w.isKeyWindow) { win = w; break; }
            if (win) break;
        }
        if (!win) return;
        UILabel *l = [UILabel new];
        l.text = [NSString stringWithFormat:@"  %@  ", text];
        l.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        l.textColor = UIColor.whiteColor;
        l.backgroundColor = [UIColor colorWithWhite:0 alpha:0.75];
        l.layer.cornerRadius = 14; l.clipsToBounds = YES;
        [l sizeToFit];
        CGRect f = l.frame; f.size.height = 28;
        f.origin.x = (win.bounds.size.width - f.size.width) / 2.0;
        f.origin.y = win.safeAreaInsets.top + 8;
        l.frame = f;
        [win addSubview:l];
        [UIView animateWithDuration:0.4 delay:2.5 options:0 animations:^{ l.alpha = 0; } completion:^(BOOL d) { [l removeFromSuperview]; }];
    });
}

static void Drain(BOOL final) {
    uint32_t rate = atomic_load(&gRate);
    if (!rate) return;
    uint32_t nm = RingAvail(&gMic), ns = RingAvail(&gSpk);
    uint32_t n = MIN(nm, ns), hi = MAX(nm, ns);
    if (final || hi - n > rate / 2) n = hi;     // one side silent/late: pad with zeros
    while (n > 0) {
        uint32_t chunk = MIN(n, 8192u);
        if (!gFile) {
            NSDateFormatter *f = [NSDateFormatter new];
            f.dateFormat = @"yyyyMMdd_HHmmss";
            f.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
            gURL = [LMCallRecDirectory() URLByAppendingPathComponent:[NSString stringWithFormat:@"Call_%@.m4a", [f stringFromDate:NSDate.date]]];
            NSDictionary *settings = @{ AVFormatIDKey: @(kAudioFormatMPEG4AAC), AVSampleRateKey: @(rate),
                                        AVNumberOfChannelsKey: @2, AVEncoderBitRateKey: @96000 };
            NSError *err = nil;
            gFile = [[AVAudioFile alloc] initForWriting:gURL settings:settings commonFormat:AVAudioPCMFormatFloat32 interleaved:NO error:&err];
            if (!gFile) { NSLog(@"[Lumen][Rec] cannot create file: %@", err); gURL = nil; return; }
            gWritten = 0;
        }
        AVAudioPCMBuffer *pcm = [[AVAudioPCMBuffer alloc] initWithPCMFormat:gFile.processingFormat frameCapacity:chunk];
        pcm.frameLength = chunk;
        RingPop(&gMic, pcm.floatChannelData[0], chunk);
        RingPop(&gSpk, pcm.floatChannelData[1], chunk);
        NSError *we = nil;
        if (![gFile writeFromBuffer:pcm error:&we]) { NSLog(@"[Lumen][Rec] write failed: %@", we); break; }
        gWritten += chunk;
        n -= chunk;
    }
}

static void BeginRecording(uint32_t rate) {
    if (atomic_load(&gActive) || !LMCallRecEnabled() || !rate) return;
    RingReset(&gMic); RingReset(&gSpk);
    atomic_store(&gRate, rate);
    atomic_store(&gActive, true);
    dispatch_async(gQ, ^{
        gTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, gQ);
        dispatch_source_set_timer(gTimer, dispatch_time(DISPATCH_TIME_NOW, 200 * NSEC_PER_MSEC), 200 * NSEC_PER_MSEC, 50 * NSEC_PER_MSEC);
        dispatch_source_set_event_handler(gTimer, ^{ Drain(NO); });
        dispatch_resume(gTimer);
    });
    Toast(LMT(@"● Đang ghi âm cuộc gọi", @"● Recording call"));
}

static void EndRecording(void) {
    if (!atomic_exchange(&gActive, false)) return;
    dispatch_async(gQ, ^{
        if (gTimer) { dispatch_source_cancel(gTimer); gTimer = nil; }
        Drain(YES);
        uint32_t rate = atomic_load(&gRate);
        double seconds = rate ? (double)gWritten / rate : 0;
        NSURL *url = gURL;
        gFile = nil; gURL = nil;                 // closes and finalizes the m4a
        if (url && seconds < 1.0) [NSFileManager.defaultManager removeItemAtURL:url error:nil];
        else if (url) Toast(LMT(@"Đã lưu bản ghi cuộc gọi", @"Call recording saved"));
    });
}

static void ScheduleEndCheck(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        os_unfair_lock_lock(&gLock); BOOL still = gRunning > 0; os_unfair_lock_unlock(&gLock);
        if (!still) EndRecording();
    });
}

#pragma mark - Hooks

static void QueryFormats(Unit *u) {
    UInt32 sz = sizeof(AudioStreamBasicDescription);
    AudioStreamBasicDescription f; memset(&f, 0, sizeof f);
    if (AudioUnitGetProperty(u->unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Output, 1, &f, &sz) == noErr && f.mSampleRate > 0) { u->micFmt = f; u->haveMic = true; }
    sz = sizeof f; memset(&f, 0, sizeof f);
    if (AudioUnitGetProperty(u->unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 0, &f, &sz) == noErr && f.mSampleRate > 0) { u->spkFmt = f; u->haveSpk = true; }
}

static OSStatus H_New(AudioComponent comp, AudioComponentInstance *out) {
    OSStatus st = o_New(comp, out);
    if (st == noErr && out && *out) {
        AudioComponentDescription d; memset(&d, 0, sizeof d);
        AudioComponentGetDescription(comp, &d);
        bool vpio = d.componentType == kAudioUnitType_Output && d.componentSubType == kAudioUnitSubType_VoiceProcessingIO;
        bool rio  = d.componentType == kAudioUnitType_Output && d.componentSubType == kAudioUnitSubType_RemoteIO;
        os_unfair_lock_lock(&gLock);
        for (int i = 0; i < MAX_UNITS; i++) {
            if (gUnits[i].unit == NULL) {
                memset(&gUnits[i], 0, sizeof(Unit));
                gUnits[i].relevant = vpio || (rio && LMCallRecAnyUnit());
                gUnits[i].unit = *out;
                break;
            }
        }
        os_unfair_lock_unlock(&gLock);
    }
    return st;
}

static OSStatus H_Dispose(AudioComponentInstance inst) {
    os_unfair_lock_lock(&gLock);
    Unit *u = FindUnit(inst);
    BOOL wasRunning = u && u->running && u->relevant;
    if (u) memset(u, 0, sizeof(Unit));
    if (wasRunning && gRunning > 0) gRunning--;
    os_unfair_lock_unlock(&gLock);
    if (wasRunning) ScheduleEndCheck();
    return o_Dispose(inst);
}

static OSStatus H_Start(AudioUnit unit) {
    OSStatus st = o_Start(unit);
    if (st != noErr) return st;
    os_unfair_lock_lock(&gLock);
    Unit *u = FindUnit(unit);
    BOOL begin = NO; uint32_t rate = 0;
    if (u && u->relevant && !u->running) {
        u->running = true; gRunning++;
        QueryFormats(u);
        rate = (uint32_t)(u->haveSpk ? u->spkFmt.mSampleRate : (u->haveMic ? u->micFmt.mSampleRate : 0));
        begin = YES;
    }
    os_unfair_lock_unlock(&gLock);
    if (begin) BeginRecording(rate);
    return st;
}

static OSStatus H_Stop(AudioUnit unit) {
    OSStatus st = o_Stop(unit);
    os_unfair_lock_lock(&gLock);
    Unit *u = FindUnit(unit);
    BOOL check = NO;
    if (u && u->relevant && u->running) { u->running = false; if (gRunning > 0) gRunning--; check = YES; }
    os_unfair_lock_unlock(&gLock);
    if (check) ScheduleEndCheck();     // routes can stop/start briefly: wait before closing
    return st;
}

static OSStatus H_Render(AudioUnit unit, AudioUnitRenderActionFlags *flags, const AudioTimeStamp *ts, UInt32 bus, UInt32 frames, AudioBufferList *io) {
    OSStatus st = o_Render(unit, flags, ts, bus, frames, io);
    if (st == noErr && bus == 1 && atomic_load_explicit(&gActive, memory_order_relaxed)) {
        Unit *u = FindUnit(unit);
        if (u && u->relevant && u->haveMic) PushAudio(&gMic, io, &u->micFmt, frames, flags && (*flags & kAudioUnitRenderAction_OutputIsSilence));
    }
    return st;
}

static OSStatus RenderWrapper(void *ref, AudioUnitRenderActionFlags *flags, const AudioTimeStamp *ts, UInt32 bus, UInt32 frames, AudioBufferList *io) {
    Wrap *w = (Wrap *)ref;
    OSStatus st = w->orig(w->ref, flags, ts, bus, frames, io);
    if (st == noErr && atomic_load_explicit(&gActive, memory_order_relaxed)) {
        Unit *u = FindUnit(w->unit);
        if (u && u->haveSpk) PushAudio(&gSpk, io, &u->spkFmt, frames, flags && (*flags & kAudioUnitRenderAction_OutputIsSilence));
    }
    return st;
}

static OSStatus H_SetProp(AudioUnit unit, AudioUnitPropertyID pid, AudioUnitScope scope, AudioUnitElement elem, const void *data, UInt32 size) {
    if (pid == kAudioUnitProperty_SetRenderCallback && scope == kAudioUnitScope_Input && elem == 0 && data && size == sizeof(AURenderCallbackStruct)) {
        os_unfair_lock_lock(&gLock);
        Unit *u = FindUnit(unit);
        BOOL relevant = u && u->relevant;
        os_unfair_lock_unlock(&gLock);
        const AURenderCallbackStruct *cb = (const AURenderCallbackStruct *)data;
        if (relevant && cb->inputProc && cb->inputProc != RenderWrapper) {
            Wrap *w = (Wrap *)calloc(1, sizeof(Wrap));      // intentionally never freed (render thread may hold it)
            w->orig = cb->inputProc; w->ref = cb->inputProcRefCon; w->unit = unit;
            AURenderCallbackStruct wrapped = { RenderWrapper, w };
            return o_SetProp(unit, pid, scope, elem, &wrapped, size);
        }
    }
    return o_SetProp(unit, pid, scope, elem, data, size);
}

void LMCallRecInstall(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gQ = dispatch_queue_create("lumen.callrec", DISPATCH_QUEUE_SERIAL);
        struct rebinding r[] = {
            { "AudioComponentInstanceNew",     (void *)H_New,     (void **)&o_New },
            { "AudioComponentInstanceDispose", (void *)H_Dispose, (void **)&o_Dispose },
            { "AudioOutputUnitStart",          (void *)H_Start,   (void **)&o_Start },
            { "AudioOutputUnitStop",           (void *)H_Stop,    (void **)&o_Stop },
            { "AudioUnitRender",               (void *)H_Render,  (void **)&o_Render },
            { "AudioUnitSetProperty",          (void *)H_SetProp, (void **)&o_SetProp },
        };
        int rc = rebind_symbols(r, sizeof(r) / sizeof(r[0]));
        NSLog(@"[Lumen][Rec] installed (rebind=%d enabled=%d)", rc, LMCallRecEnabled());
    });
}
