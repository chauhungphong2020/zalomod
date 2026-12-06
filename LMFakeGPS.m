// Lumen — © 2026 chauhungphong2020 — MIT License
//
// Fake GPS: replaces the location Zalo receives from CoreLocation.
// Hooks -[CLLocationManager location] and the delegate callbacks
// (locationManager:didUpdateLocations: / didUpdateToLocation:fromLocation:).
// Only affects this process; server-side signals (IP, Wi-Fi) are untouched.

#import "LMCore.h"
#import <CoreLocation/CoreLocation.h>
#import <MapKit/MapKit.h>
#import <objc/runtime.h>

static NSString * const kEnabled = @"lm_gps_enabled";
static NSString * const kLat     = @"lm_gps_lat";
static NSString * const kLon     = @"lm_gps_lon";
static NSString * const kJitter  = @"lm_gps_jitter";

#pragma mark - Preferences

BOOL LMFakeGPSEnabled(void) { return LMGetBool(kEnabled, NO); }
void LMFakeGPSSetEnabled(BOOL on) { LMSetBool(kEnabled, on); }
BOOL LMFakeGPSJitter(void) { return LMGetBool(kJitter, NO); }
void LMFakeGPSSetJitter(BOOL on) { LMSetBool(kJitter, on); }

BOOL LMFakeGPSValid(double lat, double lon) {
    return lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180 && !(lat == 0 && lon == 0);
}

BOOL LMFakeGPSGetCoordinate(double *lat, double *lon) {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    if (![d objectForKey:kLat] || ![d objectForKey:kLon]) return NO;
    double la = [d doubleForKey:kLat], lo = [d doubleForKey:kLon];
    if (!LMFakeGPSValid(la, lo)) return NO;
    if (lat) *lat = la;
    if (lon) *lon = lo;
    return YES;
}

void LMFakeGPSSetCoordinate(double lat, double lon) {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d setDouble:lat forKey:kLat];
    [d setDouble:lon forKey:kLon];
}

#pragma mark - Location synthesis

static CLLocation *FakeLocation(CLLocation *real) {
    if (!LMFakeGPSEnabled()) return real;
    double lat, lon;
    if (!LMFakeGPSGetCoordinate(&lat, &lon)) return real;
    if (LMFakeGPSJitter()) {
        lat += ((double)arc4random_uniform(2001) - 1000.0) / 1000.0 * 0.000027;
        lon += ((double)arc4random_uniform(2001) - 1000.0) / 1000.0 * 0.000027;
    }
    return [[CLLocation alloc] initWithCoordinate:CLLocationCoordinate2DMake(lat, lon)
                                         altitude:real ? real.altitude : 5.0
                               horizontalAccuracy:5.0 + (double)arc4random_uniform(60) / 10.0
                                 verticalAccuracy:4.0 + (double)arc4random_uniform(40) / 10.0
                                           course:-1.0
                                            speed:-1.0
                                        timestamp:[NSDate date]];
}

static NSArray *FakeLocations(NSArray *locations) {
    if (!LMFakeGPSEnabled()) return locations;
    CLLocation *last = [locations isKindOfClass:[NSArray class]] ? locations.lastObject : nil;
    CLLocation *fake = FakeLocation(last);
    return (fake && fake != last) ? @[fake] : locations;
}

#pragma mark - Swizzling

static Class OwnerOfMethod(Class c, SEL sel) {
    for (Class cur = c; cur; cur = class_getSuperclass(cur)) {
        unsigned int n = 0;
        Method *list = class_copyMethodList(cur, &n);
        BOOL found = NO;
        for (unsigned int i = 0; i < n; i++) if (method_getName(list[i]) == sel) { found = YES; break; }
        free(list);
        if (found) return cur;
    }
    return Nil;
}

static BOOL Swizzle(Class c, SEL sel, IMP replacement, SEL alias) {
    Class owner = OwnerOfMethod(c, sel);
    if (!owner) return NO;
    Method m = class_getInstanceMethod(owner, sel);
    if (!m) return NO;
    if (!class_addMethod(owner, alias, method_getImplementation(m), method_getTypeEncoding(m))) return NO;
    method_setImplementation(m, replacement);
    return YES;
}

static SEL AliasUpdate(void)   { return sel_registerName("lm_orig_locationManager:didUpdateLocations:"); }
static SEL AliasUpdateTo(void) { return sel_registerName("lm_orig_locationManager:didUpdateToLocation:fromLocation:"); }
static SEL AliasLocation(void) { return sel_registerName("lm_orig_location"); }
static SEL AliasSetDelegate(void) { return sel_registerName("lm_orig_setDelegate:"); }

static void HookDidUpdate(id self, SEL _cmd, CLLocationManager *mgr, NSArray *locs) {
    SEL a = AliasUpdate();
    void (*orig)(id, SEL, id, id) = (void (*)(id, SEL, id, id))[self methodForSelector:a];
    if (orig) orig(self, a, mgr, FakeLocations(locs));
}

static void HookDidUpdateTo(id self, SEL _cmd, CLLocationManager *mgr, CLLocation *nl, CLLocation *ol) {
    SEL a = AliasUpdateTo();
    void (*orig)(id, SEL, id, id, id) = (void (*)(id, SEL, id, id, id))[self methodForSelector:a];
    if (orig) orig(self, a, mgr, FakeLocation(nl), ol);
}

static void HookDelegateClass(Class cls) {
    if (!cls) return;
    Swizzle(cls, @selector(locationManager:didUpdateLocations:), (IMP)HookDidUpdate, AliasUpdate());
    Swizzle(cls, @selector(locationManager:didUpdateToLocation:fromLocation:), (IMP)HookDidUpdateTo, AliasUpdateTo());
}

static CLLocation *HookLocation(CLLocationManager *self, SEL _cmd) {
    SEL a = AliasLocation();
    CLLocation *(*orig)(id, SEL) = (CLLocation *(*)(id, SEL))[self methodForSelector:a];
    return FakeLocation(orig ? orig(self, a) : nil);
}

static void HookSetDelegate(CLLocationManager *self, SEL _cmd, id delegate) {
    SEL a = AliasSetDelegate();
    void (*orig)(id, SEL, id) = (void (*)(id, SEL, id))[self methodForSelector:a];
    if (delegate) HookDelegateClass(object_getClass(delegate));
    if (orig) orig(self, a, delegate);
}

void LMFakeGPSInstall(void) {
    Class mgr = [CLLocationManager class];
    Swizzle(mgr, @selector(location), (IMP)HookLocation, AliasLocation());
    Swizzle(mgr, @selector(setDelegate:), (IMP)HookSetDelegate, AliasSetDelegate());
    NSLog(@"[Lumen][GPS] installed (enabled=%d)", LMFakeGPSEnabled());
}

#pragma mark - Map picker

@interface LMMapPicker : UIViewController <MKMapViewDelegate, UISearchBarDelegate>
@end

@implementation LMMapPicker {
    MKMapView *_map;
    UIView *_cross;
    UILabel *_label;
    UISearchBar *_search;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = LMT(@"Chọn vị trí", @"Pick Location");
    self.view.backgroundColor = UIColor.blackColor;

    double lat = 21.0285, lon = 105.8542;
    LMFakeGPSGetCoordinate(&lat, &lon);

    _map = [[MKMapView alloc] initWithFrame:self.view.bounds];
    _map.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _map.delegate = self;
    [_map setRegion:MKCoordinateRegionMakeWithDistance(CLLocationCoordinate2DMake(lat, lon), 1500, 1500) animated:NO];
    [self.view addSubview:_map];

    // Crosshair: its centre is exactly the selected coordinate.
    _cross = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 36, 36)];
    _cross.userInteractionEnabled = NO;
    _cross.layer.cornerRadius = 18;
    _cross.layer.borderWidth = 2.5;
    _cross.layer.borderColor = LMAccent().CGColor;
    _cross.backgroundColor = [LMAccent() colorWithAlphaComponent:0.15];
    UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(15, 15, 6, 6)];
    dot.layer.cornerRadius = 3;
    dot.backgroundColor = LMAccent();
    [_cross addSubview:dot];
    [self.view addSubview:_cross];

    _search = [UISearchBar new];
    _search.delegate = self;
    _search.searchBarStyle = UISearchBarStyleMinimal;
    _search.placeholder = LMT(@"Tìm địa điểm, địa chỉ hoặc lat, lon", @"Search place, address or lat, lon");
    self.navigationItem.titleView = _search;

    UIVisualEffectView *panel = [[UIVisualEffectView alloc] initWithEffect:
                                 [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemChromeMaterialDark]];
    panel.translatesAutoresizingMaskIntoConstraints = NO;
    panel.layer.cornerRadius = 22;
    panel.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    panel.clipsToBounds = YES;
    [self.view addSubview:panel];

    _label = [UILabel new];
    _label.translatesAutoresizingMaskIntoConstraints = NO;
    _label.font = [UIFont monospacedDigitSystemFontOfSize:16 weight:UIFontWeightSemibold];
    _label.textColor = UIColor.whiteColor;
    _label.textAlignment = NSTextAlignmentCenter;
    [panel.contentView addSubview:_label];

    UIButtonConfiguration *cfg = [UIButtonConfiguration filledButtonConfiguration];
    cfg.title = LMT(@"Dùng vị trí này", @"Use this location");
    cfg.baseBackgroundColor = LMAccent();
    cfg.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    UIButton *ok = [UIButton buttonWithConfiguration:cfg primaryAction:nil];
    ok.translatesAutoresizingMaskIntoConstraints = NO;
    [ok addTarget:self action:@selector(confirm) forControlEvents:UIControlEventTouchUpInside];
    [panel.contentView addSubview:ok];

    UILayoutGuide *g = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [panel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [panel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [panel.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_label.topAnchor constraintEqualToAnchor:panel.contentView.topAnchor constant:16],
        [_label.leadingAnchor constraintEqualToAnchor:panel.contentView.leadingAnchor constant:16],
        [_label.trailingAnchor constraintEqualToAnchor:panel.contentView.trailingAnchor constant:-16],
        [ok.topAnchor constraintEqualToAnchor:_label.bottomAnchor constant:12],
        [ok.leadingAnchor constraintEqualToAnchor:panel.contentView.leadingAnchor constant:20],
        [ok.trailingAnchor constraintEqualToAnchor:panel.contentView.trailingAnchor constant:-20],
        [ok.heightAnchor constraintEqualToConstant:50],
        [ok.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-12],
    ]];
    [self refreshLabel];
}

- (CGPoint)mid { return CGPointMake(CGRectGetMidX(_map.bounds), CGRectGetMidY(_map.bounds)); }
- (CLLocationCoordinate2D)selected { return [_map convertPoint:[self mid] toCoordinateFromView:_map]; }

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    _cross.center = [self.view convertPoint:[self mid] fromView:_map];
}

- (void)refreshLabel {
    CLLocationCoordinate2D c = [self selected];
    _label.text = [NSString stringWithFormat:@"%.6f, %.6f", c.latitude, c.longitude];
}

- (void)mapViewDidChangeVisibleRegion:(MKMapView *)m { [self refreshLabel]; }
- (void)mapView:(MKMapView *)m regionDidChangeAnimated:(BOOL)a { [self refreshLabel]; }

- (void)searchBarSearchButtonClicked:(UISearchBar *)bar {
    [bar resignFirstResponder];
    NSString *q = [bar.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!q.length) return;

    NSArray *parts = [q componentsSeparatedByString:@","];
    if (parts.count == 2) {
        double la = [parts[0] doubleValue], lo = [parts[1] doubleValue];
        if (LMFakeGPSValid(la, lo)) {
            [_map setRegion:MKCoordinateRegionMakeWithDistance(CLLocationCoordinate2DMake(la, lo), 800, 800) animated:YES];
            return;
        }
    }
    MKLocalSearchRequest *req = [MKLocalSearchRequest new];
    req.naturalLanguageQuery = q;
    req.region = _map.region;
    __weak typeof(self) ws = self;
    [[[MKLocalSearch alloc] initWithRequest:req] startWithCompletionHandler:^(MKLocalSearchResponse *r, NSError *e) {
        LMMapPicker *me = ws;
        MKMapItem *item = r.mapItems.firstObject;
        if (!me || !item) return;
        [me->_map setRegion:MKCoordinateRegionMakeWithDistance(item.placemark.coordinate, 1500, 1500) animated:YES];
    }];
}

- (void)confirm {
    CLLocationCoordinate2D c = [self selected];
    if (!LMFakeGPSValid(c.latitude, c.longitude)) return;
    LMFakeGPSSetCoordinate(c.latitude, c.longitude);
    [self.navigationController popViewControllerAnimated:YES];
}

@end

UIViewController *LMMakeMapPicker(void) { return [LMMapPicker new]; }
