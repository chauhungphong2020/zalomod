// Lumen — © 2026 chauhungphong2020 — MIT License
//
// Lets screenshots / screen recordings of Zalo show real content (your own screen):
//  1. -[UIScreen isCaptured] reports NO, so UI that blanks itself while captured stays visible.
//  2. Non-interactive secure text-field "canvases" (iOS renders them black in captures)
//     keep secureTextEntry off. Real password inputs are left alone.
// It does not hide from anyone that a screenshot was taken.

#import "LMCore.h"
#import <objc/runtime.h>

static NSString * const kEnabled = @"lm_sg_enabled";

BOOL LMScreenGuardEnabled(void) { return LMGetBool(kEnabled, NO); }
void LMScreenGuardSetEnabled(BOOL on) { LMSetBool(kEnabled, on); }

static BOOL Swizzle(Class c, SEL sel, IMP imp, SEL alias) {
    Method m = class_getInstanceMethod(c, sel);
    if (!m) return NO;
    if (!class_addMethod(c, alias, method_getImplementation(m), method_getTypeEncoding(m))) return NO;
    method_setImplementation(class_getInstanceMethod(c, sel), imp);
    return YES;
}

static SEL AliasCaptured(void) { return sel_registerName("lm_orig_isCaptured"); }
static SEL AliasSecure(void)   { return sel_registerName("lm_orig_setSecureTextEntry:"); }

static BOOL HookIsCaptured(UIScreen *self, SEL _cmd) {
    BOOL (*orig)(id, SEL) = (BOOL (*)(id, SEL))[self methodForSelector:AliasCaptured()];
    if (LMScreenGuardEnabled()) return NO;
    return orig ? orig(self, AliasCaptured()) : NO;
}

static void HookSetSecure(UITextField *self, SEL _cmd, BOOL secure) {
    void (*orig)(id, SEL, BOOL) = (void (*)(id, SEL, BOOL))[self methodForSelector:AliasSecure()];
    if (secure && LMScreenGuardEnabled() && !self.isUserInteractionEnabled && self.text.length == 0) secure = NO;
    if (orig) orig(self, AliasSecure(), secure);
}

void LMScreenGuardInstall(void) {
    BOOL a = Swizzle(UIScreen.class, @selector(isCaptured), (IMP)HookIsCaptured, AliasCaptured());
    BOOL b = Swizzle(UITextField.class, @selector(setSecureTextEntry:), (IMP)HookSetSecure, AliasSecure());
    NSLog(@"[Lumen][Screen] installed (isCaptured=%d secure=%d enabled=%d)", a, b, LMScreenGuardEnabled());
}
