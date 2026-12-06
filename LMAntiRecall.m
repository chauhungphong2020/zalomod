// Lumen — © 2026 chauhungphong2020 — MIT License
//
// Anti-recall: keep messages that other people "recall" (thu hồi) on your device.
//
// Zalo handles an incoming recall in a few places; this module intercepts the
// ones that apply it locally and drops the event when it was sent by someone
// else (your own recalls, made on this phone or another one, still go through):
//   +[ChatUIManager processUndoWithSocketChatEntity:]
//   +[UndoChatProcessor updateDBUndoWithChatEntity:undoGlobalId:undoClientId:fromSrc:completion:]
//   +[UndoChatProcessor updateDBUndoWithChatEntities:completion:]
//   -[ConversationModel updateDBWhenRecalledChats:completion:]
// Each hook is only installed if the method exists with the expected number of
// arguments, so an app update that changes them simply turns that hook off.
// What happens is written to the in-app log (Lumen → Nhật ký).

#import "LMCore.h"
#import <objc/runtime.h>

#pragma clang diagnostic ignored "-Warc-performSelector-leaks"

static NSString * const kEnabled = @"lm_ar_enabled";

BOOL LMAntiRecallEnabled(void) { return LMGetBool(kEnabled, NO); }
void LMAntiRecallSetEnabled(BOOL on) { LMSetBool(kEnabled, on); }

#pragma mark - Who sent it?

static NSString *MyUid(void) {
    Class c = objc_getClass("ZDBDeleteConfigBuilder");
    SEL s = sel_registerName("currentUid");
    if (c && [c respondsToSelector:s]) {
        id v = [c performSelector:s];
        if (v) return [v description];
    }
    return nil;
}

static NSString *SenderOf(id entity) {
    if (!entity) return nil;
    @try {
        id v = [entity valueForKey:@"fuid"];
        return v ? [v description] : nil;
    } @catch (__unused NSException *e) { return nil; }
}

// YES when this recall event came from someone else.
static BOOL IsFromOthers(id entity) {
    NSString *mine = MyUid();
    NSString *from = SenderOf(entity);
    if (!mine || !from) return YES;          // cannot tell: treat as incoming
    return ![mine isEqualToString:from];
}

static BOOL AnyFromMe(id entities) {
    if (![entities isKindOfClass:[NSArray class]]) return NO;
    for (id e in (NSArray *)entities) if (!IsFromOthers(e)) return YES;
    return NO;
}

#pragma mark - Hook plumbing

typedef long (*F_1)(id, SEL, id);
typedef long (*F_2)(id, SEL, id, id);
typedef long (*F_5)(id, SEL, id, long long, long long, long long, id);

static SEL AliasFor(SEL s) {
    return sel_registerName([[@"lm_orig_" stringByAppendingString:NSStringFromSelector(s)] UTF8String]);
}

static void CallBlock(id blk) {
    if (blk) ((void (^)(void))blk)();
}

// +[ChatUIManager processUndoWithSocketChatEntity:]
static long H_SocketUndo(id self, SEL _cmd, id entity) {
    F_1 orig = (F_1)[self methodForSelector:AliasFor(_cmd)];
    if (LMAntiRecallEnabled() && IsFromOthers(entity)) {
        LMLog(@"anti-recall: blocked socket undo (fuid=%@)", SenderOf(entity));
        return 0;
    }
    return orig ? orig(self, AliasFor(_cmd), entity) : 0;
}

// +[UndoChatProcessor updateDBUndoWithChatEntity:undoGlobalId:undoClientId:fromSrc:completion:]
static long H_DBUndo1(id self, SEL _cmd, id entity, long long gid, long long cid, long long src, id completion) {
    F_5 orig = (F_5)[self methodForSelector:AliasFor(_cmd)];
    if (LMAntiRecallEnabled() && IsFromOthers(entity)) {
        LMLog(@"anti-recall: blocked DB undo (fuid=%@ gid=%lld src=%lld)", SenderOf(entity), gid, src);
        CallBlock(completion);
        return 0;
    }
    return orig ? orig(self, AliasFor(_cmd), entity, gid, cid, src, completion) : 0;
}

// +[UndoChatProcessor updateDBUndoWithChatEntities:completion:]  and
// -[ConversationModel updateDBWhenRecalledChats:completion:]
static long H_DBUndoMany(id self, SEL _cmd, id entities, id completion) {
    F_2 orig = (F_2)[self methodForSelector:AliasFor(_cmd)];
    if (LMAntiRecallEnabled() && !AnyFromMe(entities)) {
        LMLog(@"anti-recall: blocked %@ (%lu items)", NSStringFromSelector(_cmd),
              (unsigned long)([entities isKindOfClass:[NSArray class]] ? [(NSArray *)entities count] : 0));
        CallBlock(completion);
        return 0;
    }
    return orig ? orig(self, AliasFor(_cmd), entities, completion) : 0;
}

static void Hook(const char *clsName, BOOL classMethod, const char *selName, IMP imp, unsigned expectedArgs) {
    Class cls = objc_getClass(clsName);
    if (!cls) { LMLog(@"anti-recall: class %s not found", clsName); return; }
    SEL sel = sel_registerName(selName);
    Class target = classMethod ? object_getClass(cls) : cls;
    Method m = classMethod ? class_getClassMethod(cls, sel) : class_getInstanceMethod(cls, sel);
    if (!m) { LMLog(@"anti-recall: %s %s not found", clsName, selName); return; }
    if (method_getNumberOfArguments(m) != expectedArgs) {
        LMLog(@"anti-recall: %s %s has %u args (expected %u), skipped", clsName, selName,
              method_getNumberOfArguments(m), expectedArgs);
        return;
    }
    SEL alias = AliasFor(sel);
    if (!class_addMethod(target, alias, method_getImplementation(m), method_getTypeEncoding(m))) return;
    method_setImplementation(m, imp);
    LMLog(@"anti-recall: hooked %c[%s %s] (%s)", classMethod ? '+' : '-', clsName, selName, method_getTypeEncoding(m));
}

void LMAntiRecallInstall(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Hook("ChatUIManager", YES, "processUndoWithSocketChatEntity:", (IMP)H_SocketUndo, 3);
        Hook("UndoChatProcessor", YES, "updateDBUndoWithChatEntity:undoGlobalId:undoClientId:fromSrc:completion:", (IMP)H_DBUndo1, 7);
        Hook("UndoChatProcessor", YES, "updateDBUndoWithChatEntities:completion:", (IMP)H_DBUndoMany, 4);
        Hook("ConversationModel", NO, "updateDBWhenRecalledChats:completion:", (IMP)H_DBUndoMany, 4);
    });
}
