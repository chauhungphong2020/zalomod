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
