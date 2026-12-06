// Dép Lào — © 2026 Châu Phong — MIT License
#import "LMCore.h"

__attribute__((constructor))
static void DepLaoInit(void) {
    @autoreleasepool {
        NSLog(@"[DepLao] %@ starting", LM_VERSION);
        LMFakeGPSInstall();
        LMCallRecInstall();
        LMScreenGuardInstall();
        LMAntiRecallInstall();
        LMAutoReplyInstall();
        LMEntryInstall();
    }
}
