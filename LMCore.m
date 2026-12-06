// Lumen — © 2026 chauhungphong2020 — MIT License
#import "LMCore.h"

static NSString * const kLangKey = @"lm_lang_vi";

BOOL LMIsVietnamese(void) {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    if (![d objectForKey:kLangKey]) return YES;
    return [d boolForKey:kLangKey];
}

void LMSetVietnamese(BOOL vi) {
    [[NSUserDefaults standardUserDefaults] setBool:vi forKey:kLangKey];
}

NSString *LMT(NSString *vi, NSString *en) { return LMIsVietnamese() ? vi : en; }

BOOL LMGetBool(NSString *key, BOOL fallback) {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    return [d objectForKey:key] ? [d boolForKey:key] : fallback;
}

void LMSetBool(NSString *key, BOOL value) {
    [[NSUserDefaults standardUserDefaults] setBool:value forKey:key];
}

UIColor *LMAccent(void)  { return [UIColor colorWithRed:0.49 green:0.36 blue:1.00 alpha:1.0]; }  // violet
UIColor *LMAccent2(void) { return [UIColor colorWithRed:0.13 green:0.83 blue:0.93 alpha:1.0]; }  // cyan

UIViewController *LMTopViewController(void) {
    UIWindow *window = nil;
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes) {
        if (![sc isKindOfClass:[UIWindowScene class]]) continue;
        UIWindowScene *ws = (UIWindowScene *)sc;
        if (ws.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *w in ws.windows) if (w.isKeyWindow) { window = w; break; }
        if (window) break;
    }
    UIViewController *vc = window.rootViewController;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    if ([vc isKindOfClass:[UINavigationController class]]) {
        UIViewController *v = [(UINavigationController *)vc visibleViewController];
        if (v) vc = v;
    }
    return vc;
}

#pragma mark - In-app log

static NSMutableArray<NSString *> *gLog;
static dispatch_queue_t gLogQ;

void LMLog(NSString *fmt, ...) {
    va_list ap; va_start(ap, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    NSLog(@"[Lumen] %@", msg);
    static dispatch_once_t once;
    dispatch_once(&once, ^{ gLog = [NSMutableArray array]; gLogQ = dispatch_queue_create("lumen.log", DISPATCH_QUEUE_SERIAL); });
    NSDateFormatter *f = nil;
    static NSDateFormatter *shared;
    static dispatch_once_t o2;
    dispatch_once(&o2, ^{ shared = [NSDateFormatter new]; shared.dateFormat = @"HH:mm:ss"; });
    f = shared;
    NSString *line = [NSString stringWithFormat:@"%@  %@", [f stringFromDate:NSDate.date], msg];
    dispatch_async(gLogQ, ^{
        [gLog addObject:line];
        if (gLog.count > 400) [gLog removeObjectsInRange:NSMakeRange(0, gLog.count - 400)];
    });
}

NSString *LMLogText(void) {
    if (!gLogQ) return @"";
    __block NSString *t = @"";
    dispatch_sync(gLogQ, ^{ t = [gLog componentsJoinedByString:@"\n"]; });
    return t;
}

void LMLogClear(void) {
    if (!gLogQ) return;
    dispatch_sync(gLogQ, ^{ [gLog removeAllObjects]; });
}
