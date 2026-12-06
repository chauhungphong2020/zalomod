// Dép Lào — © 2026 Châu Phong — MIT License
//
// Entry button: a small icon placed next to the QR / "+" icons of Zalo's main
// header that opens the Dép Lào dashboard. It lives on the window (above Zalo's
// own views) and only shows on the main screens. If the header icons cannot be
// found, a draggable floating button is used instead.

#import "LMCore.h"
#import <objc/runtime.h>

static NSString * const kEnabled = @"lm_entry_enabled";
static NSInteger const kTag = 0x4C4D4E54;   // "LMNT"
static __weak UIViewController *gLastMainRoot;

BOOL LMEntryEnabled(void) { return LMGetBool(kEnabled, YES); }
void LMEntrySetEnabled(BOOL on) { LMSetBool(kEnabled, on); }

@interface LMEntryTarget : NSObject
+ (instancetype)shared;
- (void)open;
- (void)pan:(UIPanGestureRecognizer *)g;
@end

@implementation LMEntryTarget
+ (instancetype)shared {
    static LMEntryTarget *t; static dispatch_once_t o;
    dispatch_once(&o, ^{ t = [LMEntryTarget new]; });
    return t;
}
- (void)open { LMPresentDashboard(); }
- (void)pan:(UIPanGestureRecognizer *)g {
    UIView *btn = g.view, *host = btn.superview;
    if (!host) return;
    CGPoint t = [g translationInView:host];
    CGFloat hw = btn.bounds.size.width / 2.0, hh = btn.bounds.size.height / 2.0;
    UIEdgeInsets in = host.safeAreaInsets;
    CGFloat x = MIN(MAX(btn.center.x + t.x, hw + 4), host.bounds.size.width - hw - 4);
    CGFloat y = MIN(MAX(btn.center.y + t.y, in.top + hh), host.bounds.size.height - in.bottom - hh);
    btn.center = CGPointMake(x, y);
    [g setTranslation:CGPointZero inView:host];
    if (g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled) {
        CGFloat sx = (x < host.bounds.size.width / 2.0) ? hw + 6 : host.bounds.size.width - hw - 6;
        [UIView animateWithDuration:0.2 animations:^{ btn.center = CGPointMake(sx, y); }];
        NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
        [d setDouble:sx / host.bounds.size.width forKey:@"lm_entry_x"];
        [d setDouble:y / host.bounds.size.height forKey:@"lm_entry_y"];
    }
}
@end

#pragma mark - Screen classification

static BOOL IsOurs(UIViewController *vc) { return [NSStringFromClass(vc.class) hasPrefix:@"LM"]; }

// Root of a non-modal navigation stack = a main tab / home screen.
static BOOL IsMainRoot(UIViewController *vc) {
    if (!vc || IsOurs(vc) || !vc.isViewLoaded || !vc.view.window) return NO;
    UINavigationController *nav = vc.navigationController;
    if (!nav || nav.viewControllers.firstObject != vc || nav.presentingViewController) return NO;
    if ([vc isKindOfClass:[UINavigationController class]] || [vc isKindOfClass:[UITabBarController class]] ||
        [vc isKindOfClass:[UIAlertController class]]) return NO;
    return YES;
}

// A screen shown on its own (pushed/presented), not an embedded page of a tab.
static BOOL IsTopLevel(UIViewController *vc) {
    UIViewController *p = vc.parentViewController;
    return !p || [p isKindOfClass:[UINavigationController class]];
}

#pragma mark - Header icon search

static void CollectHeaderControls(UIView *v, UIWindow *win, NSMutableArray<UIView *> *out, int depth) {
    if (depth > 16 || v.hidden || v.alpha < 0.1 || v.tag == kTag) return;
    BOOL tappable = [v isKindOfClass:[UIControl class]];
    if (!tappable) {
        for (UIGestureRecognizer *g in v.gestureRecognizers)
            if ([g isKindOfClass:[UITapGestureRecognizer class]]) { tappable = YES; break; }
    }
    if (tappable) {
        CGRect r = [v convertRect:v.bounds toView:win];
        CGFloat top = win.safeAreaInsets.top;
        if (r.size.width >= 20 && r.size.width <= 64 && r.size.height >= 20 && r.size.height <= 64 &&
            CGRectGetMidY(r) >= top - 30 && CGRectGetMidY(r) <= top + 50 &&
            CGRectGetMidX(r) > win.bounds.size.width * 0.6 && CGRectGetMaxX(r) <= win.bounds.size.width + 1) {
            [out addObject:v];
        }
    }
    for (UIView *s in v.subviews) CollectHeaderControls(s, win, out, depth + 1);
}

static UIView *FindButton(UIView *v, int depth) {
    if (depth > 16) return nil;
    if (v.tag == kTag && [v isKindOfClass:[UIButton class]]) return v;
    for (UIView *s in v.subviews) { UIView *f = FindButton(s, depth + 1); if (f) return f; }
    return nil;
}

static void RemoveWindowButton(UIWindow *win) {
    for (UIView *v in [win.subviews copy]) if (v.tag == kTag) [v removeFromSuperview];
}

static UIButton *MakeButton(CGFloat size, BOOL floating) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.tag = kTag;
    b.bounds = CGRectMake(0, 0, size, size);
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:floating ? 16 : 21
                                                                                        weight:floating ? UIImageSymbolWeightSemibold : UIImageSymbolWeightRegular];
    [b setImage:[UIImage systemImageNamed:@"slider.horizontal.3" withConfiguration:cfg] forState:UIControlStateNormal];
    b.accessibilityLabel = LM_BRAND;
    [b addTarget:[LMEntryTarget shared] action:@selector(open) forControlEvents:UIControlEventTouchUpInside];
    if (floating) {
        b.layer.cornerRadius = size / 2.0;
        b.backgroundColor = [LMAccent() colorWithAlphaComponent:0.9];
        b.tintColor = UIColor.whiteColor;
        b.layer.shadowColor = UIColor.blackColor.CGColor;
        b.layer.shadowOpacity = 0.3; b.layer.shadowRadius = 4; b.layer.shadowOffset = CGSizeMake(0, 2);
        [b addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:[LMEntryTarget shared] action:@selector(pan:)]];
    }
    return b;
}

#pragma mark - Row inside Zalo settings

static NSInteger const kFootTag = 0x4C4D4654;   // "LMFT"

static UITableView *FindTable(UIView *v, int depth) {
    if ([v isKindOfClass:[UITableView class]]) return (UITableView *)v;
    if (depth > 4) return nil;
    for (UIView *s in v.subviews) { UITableView *t = FindTable(s, depth + 1); if (t) return t; }
    return nil;
}

static BOOL IsZaloSettings(UIViewController *vc) {
    NSString *cn = NSStringFromClass(vc.class);
    if ([cn hasPrefix:@"LM"]) return NO;
    if ([cn isEqualToString:@"AccountSettingUI40ViewController"]) return YES;
    NSString *t = vc.title ?: vc.navigationItem.title;
    if (!t.length) return NO;
    t = t.lowercaseString;
    return [t isEqualToString:@"cài đặt"] || [t isEqualToString:@"settings"];
}

// Adds a "Dép Lào" button at the end of Zalo's settings list, so the dashboard
// stays reachable even when the header icon is switched off.
static void AddSettingsRow(UIViewController *vc) {
    if (!vc.isViewLoaded || !vc.view.window) return;
    UITableView *tv = FindTable(vc.view, 0);
    if (!tv) return;
    UIView *cur = tv.tableFooterView;
    if (cur.tag == kFootTag) return;
    CGFloat w = tv.bounds.size.width > 0 ? tv.bounds.size.width : vc.view.bounds.size.width;
    CGFloat oldH = cur ? cur.frame.size.height : 0;
    UIView *box = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, oldH + 76)];
    box.tag = kFootTag;
    box.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    if (cur) { cur.frame = CGRectMake(0, 0, w, oldH); cur.autoresizingMask = UIViewAutoresizingFlexibleWidth; [box addSubview:cur]; }
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = CGRectMake(16, oldH + 16, w - 32, 48);
    b.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    b.layer.cornerRadius = 12;
    b.backgroundColor = LMAccent();
    b.tintColor = UIColor.whiteColor;
    [b setImage:[UIImage systemImageNamed:@"slider.horizontal.3"] forState:UIControlStateNormal];
    [b setTitle:[NSString stringWithFormat:@"  %@ — %@", LM_BRAND, LMT(@"Cài đặt", @"Settings")] forState:UIControlStateNormal];
    [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    [b addTarget:[LMEntryTarget shared] action:@selector(open) forControlEvents:UIControlEventTouchUpInside];
    [box addSubview:b];
    tv.tableFooterView = box;
}

#pragma mark - Placement

static void Update(UIViewController *vc) {
    // Containers (their appear callbacks fire around their children's) must not hide or move the button.
    if ([vc isKindOfClass:[UINavigationController class]] || [vc isKindOfClass:[UITabBarController class]] ||
        [vc isKindOfClass:[UISplitViewController class]] || [vc isKindOfClass:[UIPageViewController class]]) return;
    UIWindow *win = vc.view.window;
    if (!win) return;
    if (IsZaloSettings(vc)) AddSettingsRow(vc);   // always, even if the header icon is off

    if (!LMEntryEnabled()) {
        UIView *old = FindButton(win, 0);
        if (old) [old removeFromSuperview];
        return;
    }
    if (!IsMainRoot(vc)) {
        if (IsTopLevel(vc)) RemoveWindowButton(win);
        return;
    }
    gLastMainRoot = vc;

    NSMutableArray<UIView *> *controls = [NSMutableArray array];
    CollectHeaderControls(win, win, controls, 0);
    if (controls.count > 0) {
        [controls sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
            CGFloat ax = CGRectGetMidX([a convertRect:a.bounds toView:win]);
            CGFloat bx = CGRectGetMidX([b convertRect:b.bounds toView:win]);
            return ax < bx ? NSOrderedAscending : (ax > bx ? NSOrderedDescending : NSOrderedSame);
        }];
        UIView *anchor = controls.firstObject;
        CGRect ar = [anchor convertRect:anchor.bounds toView:win];
        CGFloat spacing = 46.0;
        if (controls.count > 1) {
            CGRect br = [controls[1] convertRect:controls[1].bounds toView:win];
            CGFloat d = CGRectGetMidX(br) - CGRectGetMidX(ar);
            if (d >= 30 && d <= 90) spacing = d;
        }
        UIButton *btn = nil;
        for (UIView *v in win.subviews) if (v.tag == kTag) { btn = (UIButton *)v; break; }
        UIView *stale = FindButton(win, 0);
        if (stale && stale != btn) [stale removeFromSuperview];
        if (!btn) { btn = MakeButton(MAX(34.0, MIN(ar.size.height, 44.0)), NO); [win addSubview:btn]; }
        btn.tintColor = anchor.tintColor ?: UIColor.labelColor;
        btn.center = CGPointMake(CGRectGetMidX(ar) - spacing, CGRectGetMidY(ar));
        [win bringSubviewToFront:btn];
        return;
    }

    RemoveWindowButton(win);
    UIView *host = vc.view;
    UIButton *btn = (UIButton *)[host viewWithTag:kTag];
    if (!btn) {
        btn = MakeButton(40.0, YES);
        NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
        CGFloat rx = [d objectForKey:@"lm_entry_x"] ? [d doubleForKey:@"lm_entry_x"] : 0.92;
        CGFloat cy = [d objectForKey:@"lm_entry_y"] ? host.bounds.size.height * [d doubleForKey:@"lm_entry_y"]
                                                    : host.bounds.size.height - host.safeAreaInsets.bottom - 170.0;
        btn.center = CGPointMake(host.bounds.size.width * rx, cy);
        [host addSubview:btn];
    }
    [host bringSubviewToFront:btn];
}

void LMEntryRefresh(void) {
    UIViewController *vc = gLastMainRoot;
    if (vc.isViewLoaded && vc.view.window) Update(vc);
}

#pragma mark - Hook

static void HookViewDidAppear(UIViewController *self, SEL _cmd, BOOL animated) {
    SEL alias = sel_registerName("lm_orig_viewDidAppear:");
    void (*orig)(id, SEL, BOOL) = (void (*)(id, SEL, BOOL))[self methodForSelector:alias];
    if (orig) orig(self, alias, animated);
    dispatch_async(dispatch_get_main_queue(), ^{ Update(self); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (self.viewIfLoaded.window) Update(self);
    });
}

void LMEntryInstall(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Class cls = UIViewController.class;
        SEL sel = @selector(viewDidAppear:);
        SEL alias = sel_registerName("lm_orig_viewDidAppear:");
        Method m = class_getInstanceMethod(cls, sel);
        if (!m || class_getInstanceMethod(cls, alias)) return;
        class_addMethod(cls, alias, method_getImplementation(m), method_getTypeEncoding(m));
        method_setImplementation(m, (IMP)HookViewDidAppear);
        NSLog(@"[DepLao][Entry] installed");
    });
}
