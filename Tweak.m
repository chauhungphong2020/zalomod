// Lumen — © 2026 chauhungphong2020 — MIT License
#import "LMCore.h"

__attribute__((constructor))
static void LumenInit(void) {
    @autoreleasepool {
        NSLog(@"[Lumen] %@ starting", LM_VERSION);
        LMFakeGPSInstall();
        LMCallRecInstall();
        LMScreenGuardInstall();
        LMAntiRecallInstall();
        LMEntryInstall();
    }
}
