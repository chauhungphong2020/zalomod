// Dép Lào — © 2026 Châu Phong — MIT License
//
// Auto reply: answers incoming private (1-1) text messages with a fixed text or
// with an AI-written answer (any OpenAI-compatible endpoint, your own key).
// Safety limits: never in groups, never to yourself, at most one reply per
// person per cool-down period, at most 30 auto replies per hour overall, and
// only for messages that arrived in the last 2 minutes.
// Every decision is written to the in-app log.

#import "LMCore.h"
#import <objc/runtime.h>
#import <objc/message.h>

#pragma clang diagnostic ignored "-Warc-performSelector-leaks"

static NSString *Key(NSString *k) { return [@"lm_arp_" stringByAppendingString:k]; }

BOOL LMAutoReplyEnabled(void) { return LMGetBool(Key(@"on"), NO); }
void LMAutoReplySetEnabled(BOOL on) { LMSetBool(Key(@"on"), on); }
BOOL LMAutoReplyAI(void) { return LMGetBool(Key(@"ai"), NO); }
void LMAutoReplySetAI(BOOL on) { LMSetBool(Key(@"ai"), on); }

static NSDictionary *Defaults(void) {
    return @{ @"text": @"Mình đang bận, lát mình trả lời bạn nhé.",
              @"cool": @"30",
              @"url": @"https://api.openai.com/v1/chat/completions",
              @"model": @"gpt-4o-mini",
              @"prompt": @"Bạn là trợ lý trả lời tin nhắn Zalo thay chủ tài khoản. Trả lời ngắn gọn (1-3 câu), lịch sự, cùng ngôn ngữ với người nhắn. Không hứa hẹn thay chủ tài khoản, nói rõ chủ tài khoản sẽ trả lời sau nếu cần quyết định.",
              @"key": @"" };
}
NSString *LMAutoReplyGet(NSString *k) {
    NSString *v = [[NSUserDefaults standardUserDefaults] stringForKey:Key(k)];
    return v ?: Defaults()[k];
}
void LMAutoReplySet(NSString *k, NSString *v) {
    [[NSUserDefaults standardUserDefaults] setObject:v ?: @"" forKey:Key(k)];
}

#pragma mark - Helpers

static id KV(id o, NSString *k) {
    @try { return [o respondsToSelector:NSSelectorFromString(k)] ? [o valueForKey:k] : nil; }
    @catch (__unused NSException *e) { return nil; }
}

static NSMutableDictionary<NSString *, NSNumber *> *gLastReply;
static NSMutableArray<NSNumber *> *gSentTimes;
static NSMutableSet<NSString *> *gSeen;

static BOOL RateOK(void) {
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    for (NSNumber *n in [gSentTimes copy]) if (now - n.doubleValue > 3600) [gSentTimes removeObject:n];
    return gSentTimes.count < 30;
}

#pragma mark - Sending

static void SendText(NSString *text, NSString *thread) {
    Class helper = objc_getClass("ChatSendHelper");
    Class mgr = objc_getClass("ChatDataManager");
    SEL mk = sel_registerName("createTextChatEntitiesWithText:andMentionInfo:threadId:isSendToGroup:");
    SEL snd = sel_registerName("addToDBAndSendChat:toTheadId:needUpload:referenceSrc:");
    Method m1 = helper ? class_getClassMethod(helper, mk) : NULL;
    Method m2 = mgr ? class_getClassMethod(mgr, snd) : NULL;
    if (!m1 || !m2) { LMLog(@"auto-reply: send API not found (%d,%d)", m1 != NULL, m2 != NULL); return; }
    char *rt = method_copyReturnType(m1);
    BOOL retObj = rt[0] == '@'; free(rt);
    if (method_getNumberOfArguments(m1) != 6 || method_getNumberOfArguments(m2) != 6 || !retObj) {
        LMLog(@"auto-reply: unexpected send signature (%u/%u)", method_getNumberOfArguments(m1), method_getNumberOfArguments(m2));
        return;
    }
    @try {
        id res = ((id (*)(Class, SEL, id, id, id, BOOL))objc_msgSend)(helper, mk, text, nil, thread, NO);
        NSArray *items = [res isKindOfClass:[NSArray class]] ? res : (res ? @[res] : @[]);
        if (!items.count) { LMLog(@"auto-reply: no chat entity created"); return; }
        NSMethodSignature *sig = [mgr methodSignatureForSelector:snd];
        for (id item in items) {
            __unsafe_unretained id chat = item;
            __unsafe_unretained id thr = thread;
            NSInvocation *inv = [NSInvocation invocationWithMethodSignature:sig];
            inv.target = mgr; inv.selector = snd;
            [inv setArgument:&chat atIndex:2];
            [inv setArgument:&thr atIndex:3];
            BOOL no = NO; [inv setArgument:&no atIndex:4];
            NSUInteger sz = 0; NSGetSizeAndAlignment([sig getArgumentTypeAtIndex:5], &sz, NULL);
            void *zero = calloc(1, MAX(sz, 8)); [inv setArgument:zero atIndex:5]; free(zero);
            [inv invoke];
        }
        [gSentTimes addObject:@(NSDate.date.timeIntervalSince1970)];
        LMLog(@"auto-reply: sent to %@ (%lu chars)", thread, (unsigned long)text.length);
    } @catch (NSException *e) {
        LMLog(@"auto-reply: send failed: %@", e.reason);
    }
}

#pragma mark - AI

static void AskAI(NSString *incoming, void (^done)(NSString *)) {
    NSString *url = LMAutoReplyGet(@"url"), *key = LMAutoReplyGet(@"key");
    if (!key.length) { LMLog(@"auto-reply: AI key is empty"); done(nil); return; }
    NSMutableURLRequest *rq = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url] cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:25];
    rq.HTTPMethod = @"POST";
    [rq setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [rq setValue:[@"Bearer " stringByAppendingString:key] forHTTPHeaderField:@"Authorization"];
    NSDictionary *body = @{ @"model": LMAutoReplyGet(@"model"), @"max_tokens": @300,
        @"messages": @[ @{@"role": @"system", @"content": LMAutoReplyGet(@"prompt")},
                        @{@"role": @"user", @"content": incoming} ] };
    rq.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
    [[NSURLSession.sharedSession dataTaskWithRequest:rq completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
        NSString *out = nil;
        if (d) {
            id j = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
            if ([j isKindOfClass:[NSDictionary class]]) {
                id ch = [(NSArray *)j[@"choices"] firstObject];
                out = ch[@"message"][@"content"];
                if (![out isKindOfClass:[NSString class]]) { out = nil; LMLog(@"auto-reply: AI error: %@", j[@"error"][@"message"] ?: @"bad response"); }
            }
        } else LMLog(@"auto-reply: AI request failed: %@", e.localizedDescription);
        done([out stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]);
    }] resume];
}

#pragma mark - Incoming

static void HandleIncoming(id chat) {
    if (!LMAutoReplyEnabled()) return;
    NSString *from = [KV(chat, @"fuid") description];
    NSString *msg = KV(chat, @"message");
    BOOL group = [KV(chat, @"isGroup") boolValue];
    double ts = [KV(chat, @"ts") doubleValue];
    NSString *mine = LMMyUid();
    if (!from.length || ![msg isKindOfClass:[NSString class]] || !msg.length) return;
    if (group) { LMLog(@"auto-reply: skip group"); return; }
    if (!mine || [from isEqualToString:mine]) return;
    if ([msg hasPrefix:@"{"]) return;                       // structured (non-text) payload
    if (ts > 1e11) ts /= 1000.0;
    if (ts > 0 && NSDate.date.timeIntervalSince1970 - ts > 120) { LMLog(@"auto-reply: skip old message"); return; }
    NSString *dk = [NSString stringWithFormat:@"%@/%.0f/%lu", from, ts, (unsigned long)msg.hash];
    if ([gSeen containsObject:dk]) return;
    [gSeen addObject:dk];
    NSTimeInterval now = NSDate.date.timeIntervalSince1970;
    double cool = MAX(1, LMAutoReplyGet(@"cool").doubleValue) * 60.0;
    NSNumber *last = gLastReply[from];
    if (last && now - last.doubleValue < cool) { LMLog(@"auto-reply: cool-down for %@", from); return; }
    if (!RateOK()) { LMLog(@"auto-reply: hourly limit reached"); return; }
    gLastReply[from] = @(now);
    LMLog(@"auto-reply: incoming from %@, replying (%@)", from, LMAutoReplyAI() ? @"AI" : @"text");

    void (^send)(NSString *) = ^(NSString *text) {
        if (!text.length) return;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((2.0 + arc4random_uniform(3)) * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ SendText(text, from); });
    };
    if (LMAutoReplyAI()) AskAI(msg, ^(NSString *t) { send(t); });
    else send(LMAutoReplyGet(@"text"));
}

static void HookIncoming(id self, SEL _cmd, id chat, BOOL ignore) {
    SEL alias = sel_registerName("lm_orig_processIncomingAlertWithChatEntity:ignoreCheckNotification:");
    void (*orig)(id, SEL, id, BOOL) = (void (*)(id, SEL, id, BOOL))[self methodForSelector:alias];
    if (orig) orig(self, alias, chat, ignore);
    @try { HandleIncoming(chat); } @catch (__unused NSException *e) {}
}

void LMAutoReplyInstall(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gLastReply = [NSMutableDictionary dictionary];
        gSentTimes = [NSMutableArray array];
        gSeen = [NSMutableSet set];
        Class c = objc_getClass("ChatDataManager");
        SEL s = sel_registerName("processIncomingAlertWithChatEntity:ignoreCheckNotification:");
        Method m = c ? class_getInstanceMethod(c, s) : NULL;
        if (!m || method_getNumberOfArguments(m) != 4) { LMLog(@"auto-reply: incoming hook not available"); return; }
        SEL alias = sel_registerName("lm_orig_processIncomingAlertWithChatEntity:ignoreCheckNotification:");
        if (!class_addMethod(c, alias, method_getImplementation(m), method_getTypeEncoding(m))) return;
        method_setImplementation(m, (IMP)HookIncoming);
        LMLog(@"auto-reply: hooked incoming messages");
    });
}
