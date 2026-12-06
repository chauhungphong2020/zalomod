// Dép Lào — © 2026 Châu Phong — MIT License
//
// Anti-recall: keep messages that other people "recall" (thu hồi) on your device.
//
// Zalo handles an incoming recall along a chain (operation item -> chat entity
// -> database -> UI). This module hooks many points of that chain with ONE
// generic handler, so whichever path the running Zalo version really uses gets
// caught. When the event was sent by someone else it is dropped (any completion
// block is still called so nothing hangs); your own recalls, made on this phone
// or another one, still go through.
// Every call that reaches a hook is written to the in-app log (Nhật ký), with the
// sender it detected, so the behaviour can be tuned.

#import "LMCore.h"
#import <objc/runtime.h>

#pragma clang diagnostic ignored "-Warc-performSelector-leaks"

static NSString * const kEnabled = @"lm_ar_enabled";

BOOL LMAntiRecallEnabled(void) { return LMGetBool(kEnabled, NO); }
void LMAntiRecallSetEnabled(BOOL on) { LMSetBool(kEnabled, on); }

#pragma mark - Who sent it?

NSString *LMMyUid(void);
static NSString *MyUid(void) { return LMMyUid(); }
NSString *LMMyUid(void) {
    Class c = objc_getClass("ZDBDeleteConfigBuilder");
    SEL s = sel_registerName("currentUid");
    if (c && [c respondsToSelector:s]) {
        id v = [c performSelector:s];
        // currentUid is exposed as a block property: call it to get the string.
        if (v && [NSStringFromClass([v class]) containsString:@"Block"]) {
            id r = ((id (^)(void))v)();
            return r ? [r description] : nil;
        }
        if (v) return [v description];
    }
    return nil;
}

static NSString *KeyValue(id o, NSString *key) {
    @try {
        if (![o respondsToSelector:NSSelectorFromString(key)]) return nil;
        id v = [o valueForKey:key];
        if ([v isKindOfClass:[NSString class]] && [(NSString *)v length] && ![(NSString *)v isEqualToString:@"0"]) return v;
        if ([v isKindOfClass:[NSNumber class]] && [v longLongValue] != 0) return [v description];
    } @catch (__unused NSException *e) {}
    return nil;
}

// Best-effort sender of an object: chat entity (fuid), operation item (fromUID),
// array of those, notification / dictionary carrying them.
static NSString *SenderOf(id o, int depth) {
    if (!o || depth > 3) return nil;
    if ([o isKindOfClass:[NSString class]] || [o isKindOfClass:[NSNumber class]]) return nil;
    if ([o isKindOfClass:[NSArray class]]) {
        for (id e in (NSArray *)o) { NSString *s = SenderOf(e, depth + 1); if (s) return s; }
        return nil;
    }
    if ([o isKindOfClass:[NSDictionary class]]) {
        for (id v in [(NSDictionary *)o allValues]) { NSString *s = SenderOf(v, depth + 1); if (s) return s; }
        return nil;
    }
    if ([o isKindOfClass:[NSNotification class]]) {
        NSString *s = SenderOf([(NSNotification *)o object], depth + 1);
        return s ?: SenderOf([(NSNotification *)o userInfo], depth + 1);
    }
    for (NSString *k in @[@"fuid", @"fromUID", @"fromUid", @"senderId", @"fromUserId"]) {
        NSString *s = KeyValue(o, k);
        if (s) return s;
    }
    for (NSString *k in @[@"chatEntity", @"chat", @"entity", @"operationItem", @"item"]) {
        if ([o respondsToSelector:NSSelectorFromString(k)]) {
            id sub = nil;
            @try { sub = [o valueForKey:k]; } @catch (__unused NSException *e) {}
            NSString *s = SenderOf(sub, depth + 1);
            if (s) return s;
        }
    }
    return nil;
}

#pragma mark - Generic hook

typedef uintptr_t W;
typedef uintptr_t (*F_G)(id, SEL, W, W, W, W, W, W);

static SEL AliasFor(SEL s) {
    return sel_registerName([[@"lm_orig_" stringByAppendingString:NSStringFromSelector(s)] UTF8String]);
}

#define LM_AR_MAX 8
typedef struct { Class cls; SEL sel; unsigned n; char kind[LM_AR_MAX]; BOOL observe; } HookInfo;
// Hook info is looked up by (class chain, selector) at call time.
static NSMutableDictionary<NSString *, NSData *> *gInfo;

static HookInfo *InfoFor(id self, SEL sel) {
    // instance -> its class; class object -> its metaclass; then walk superclasses
    for (Class k = object_getClass(self); k; k = class_getSuperclass(k)) {
        NSString *key = [NSString stringWithFormat:@"%p/%s", (void *)k, sel_getName(sel)];
        NSData *d = gInfo[key];
        if (d) return (HookInfo *)d.bytes;
    }
    return NULL;
}

static uintptr_t GenericHook(id self, SEL _cmd, W a1, W a2, W a3, W a4, W a5, W a6) {
    HookInfo *hi = InfoFor(self, _cmd);
    SEL alias = AliasFor(_cmd);
    F_G orig = (F_G)[self methodForSelector:alias];
    if (!hi || !orig) return orig ? orig(self, alias, a1, a2, a3, a4, a5, a6) : 0;

    W args[6] = {a1, a2, a3, a4, a5, a6};
    NSString *from = nil; NSString *mine = MyUid();
    NSMutableArray *blocks = [NSMutableArray array];
    NSMutableString *desc = [NSMutableString string];
    for (unsigned i = 0; i < hi->n && i < 6; i++) {
        if (hi->kind[i] == '@') {
            id o = (__bridge id)(void *)args[i];
            if (!o) continue;
            NSString *s = SenderOf(o, 0);
            [desc appendFormat:@" %@%@", NSStringFromClass([o class]), s ? [NSString stringWithFormat:@"(%@)", s] : @""];
            if (!from && s) from = s;
        } else if (hi->kind[i] == 'b') {
            if (args[i]) [blocks addObject:(__bridge id)(void *)args[i]];
        }
    }

    BOOL enabled = LMAntiRecallEnabled();
    BOOL block = enabled && !hi->observe && from && mine && ![from isEqualToString:mine];
    LMLog(@"anti-recall: %c[%@ %s]%@ from=%@ me=%@ -> %@",
          object_isClass(self) ? '+' : '-', NSStringFromClass(object_isClass(self) ? (Class)self : [self class]),
          sel_getName(_cmd), desc, from ?: @"?", mine ?: @"?",
          !enabled ? @"off" : (block ? @"BLOCKED" : (hi->observe ? @"seen" : @"allowed")));
    if (block) {
        for (id b in blocks) ((void (^)(id, id, id, id))b)(nil, nil, nil, nil);
        return 0;
    }
    return orig(self, alias, a1, a2, a3, a4, a5, a6);
}

static void HookX(const char *clsName, BOOL classMethod, const char *selName, BOOL observe) {
    Class cls = objc_getClass(clsName);
    if (!cls) { LMLog(@"anti-recall: class %s not found", clsName); return; }
    SEL sel = sel_registerName(selName);
    Class target = classMethod ? object_getClass(cls) : cls;
    Method m = classMethod ? class_getClassMethod(cls, sel) : class_getInstanceMethod(cls, sel);
    if (!m) { LMLog(@"anti-recall: %c[%s %s] not found", classMethod ? '+' : '-', clsName, selName); return; }
    unsigned total = method_getNumberOfArguments(m);
    if (total < 3 || total > 2 + 6) { LMLog(@"anti-recall: %s %s has %u args, skipped", clsName, selName, total); return; }

    HookInfo hi = {0}; hi.cls = target; hi.sel = sel; hi.n = total - 2; hi.observe = observe;
    for (unsigned i = 0; i < hi.n; i++) {
        char *t = method_copyArgumentType(m, i + 2);
        char k = 'o';
        if (t[0] == '@') k = (t[1] == '?') ? 'b' : '@';
        else if (t[0] == 'f' || t[0] == 'd') k = 'x';   // float args are not passed in integer regs
        free(t);
        hi.kind[i] = k;
        if (k == 'x') { LMLog(@"anti-recall: %s %s has float arg, skipped", clsName, selName); return; }
    }
    char *rt = method_copyReturnType(m);
    BOOL badRet = (rt[0] == 'f' || rt[0] == 'd' || rt[0] == '{');
    free(rt);
    if (badRet) { LMLog(@"anti-recall: %s %s unsupported return type, skipped", clsName, selName); return; }

    // The Method may be inherited: attach the alias to the class that owns it.
    Class owner = target;
    for (Class k = class_getSuperclass(target); k; k = class_getSuperclass(k)) {
        if (class_getInstanceMethod(k, sel) != m) break;   // works for metaclasses too
        owner = k;
    }
    hi.cls = owner;
    SEL alias = AliasFor(sel);
    if (!class_addMethod(owner, alias, method_getImplementation(m), method_getTypeEncoding(m))) {
        LMLog(@"anti-recall: %s %s already hooked", clsName, selName); return;
    }
    // method_setImplementation on the Method we found (may live in a superclass).
    method_setImplementation(m, (IMP)GenericHook);
    // Register under the class that actually owns the Method plus the target class.
    NSString *k1 = [NSString stringWithFormat:@"%p/%s", (void *)owner, selName];
    gInfo[k1] = [NSData dataWithBytes:&hi length:sizeof hi];
    LMLog(@"anti-recall: hooked %c[%s %s]", classMethod ? '+' : '-', clsName, selName);
}

static void Hook(const char *c, BOOL cm, const char *s) { HookX(c, cm, s, NO); }
static void Watch(const char *c, BOOL cm, const char *s) { HookX(c, cm, s, YES); }

void LMAntiRecallInstall(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gInfo = [NSMutableDictionary dictionary];
        // Entry: operation items and notifications
        Hook("ChatOperationProcessor", NO, "_processUndoMessageWithOperationItem:");
        Hook("ChatOperationProcessor", NO, "_updateUndoInfoWithChatEntity:operationItem:");
        Hook("ChatOperationProcessor", NO, "_processUpdateUndoWithChatEntity:");
        Watch("ChatOperationProcessor", YES, "undoOperationItemWithChatEntity:");   // factory: observe only
        Watch("ChatOperationProcessor", NO, "_undoOperationItemsWithChatEntity:");
        Watch("ChatOperationProcessor", NO, "_processOperationWithItem:");
        Watch("ChatOperationProcessor", NO, "_handleOperationMessageWithChatEntity:itemDict:");
        Watch("ChatEntity", NO, "preprocessMessageUndo");
        // Chat layer
        Hook("ChatUIManager", YES, "processUndoWithSocketChatEntity:");
        Hook("ChatUIManager", YES, "processUndoMessageWithOperationItem:completion:");
        Hook("ChatUIManager", YES, "handleUpdateUndoWithChatEntity:fromSrc:shouldDeleteMsg:shouldRemovePage:completion:");
        Hook("ChatUIManager", YES, "handleUpdateAllMsgRelatedToUndoMessageWithOpertationItem:willDelete:");
        Hook("ChatUIManager", YES, "updateUIUndo:nextStatus:");
        Hook("ChatUIManager", YES, "updateUndoForReplyMessageWithChatEntity:");
        // Database
        Hook("UndoChatProcessor", YES, "updateDBUndoWithChatEntity:undoGlobalId:undoClientId:fromSrc:completion:");
        Hook("UndoChatProcessor", YES, "updateDBUndoWithChatEntities:completion:");
        Hook("UndoChatProcessor", YES, "updateUndoMessageContent:");
        Hook("ConversationModel", NO, "updateDBWhenRecalledChats:completion:");
        Hook("ConversationProvider", NO, "updateUndoWithItem:");
        // Chat screens / media store
        Hook("AbstractZaloChatTVC", NO, "updateUndoWithChatEntity:");
        Hook("AbstractZaloChatTVC", NO, "updateUndoWithNotification:");
        Hook("MSDataCoordinator", NO, "handleRecallMessageNotification:");
        Hook("MSLocalCache", NO, "handleRecallMessageNotification:");
        Hook("MSDataCoordinator", NO, "_handleRecallWithData:");
    });
}
