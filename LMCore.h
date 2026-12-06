// Dép Lào — © 2026 Châu Phong — MIT License
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

#define LM_BRAND   @"Dép Lào"
#define LM_CONTACT @"Zalo: 0833434322"
#define LM_AUTHOR  @"Châu Phong"
#define LM_VERSION @"1.0.0"

#ifdef __cplusplus
extern "C" {
#endif

#pragma mark Core helpers
NSString *LMT(NSString *vi, NSString *en);            // localized text (vi / en)
BOOL LMIsVietnamese(void);
void LMSetVietnamese(BOOL vi);
BOOL LMGetBool(NSString *key, BOOL fallback);
void LMSetBool(NSString *key, BOOL value);
UIViewController *LMTopViewController(void);
UIColor *LMAccent(void);
UIColor *LMAccent2(void);
void LMLog(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);   // in-app debug log (also NSLog)
NSString *LMLogText(void);
void LMLogClear(void);

#pragma mark Fake GPS
void LMFakeGPSInstall(void);
BOOL LMFakeGPSEnabled(void);
void LMFakeGPSSetEnabled(BOOL on);
BOOL LMFakeGPSGetCoordinate(double *lat, double *lon);
void LMFakeGPSSetCoordinate(double lat, double lon);
BOOL LMFakeGPSValid(double lat, double lon);
BOOL LMFakeGPSJitter(void);
void LMFakeGPSSetJitter(BOOL on);
UIViewController *LMMakeMapPicker(void);

#pragma mark Call recording
void LMCallRecInstall(void);
BOOL LMCallRecEnabled(void);
void LMCallRecSetEnabled(BOOL on);
BOOL LMCallRecAnyUnit(void);
void LMCallRecSetAnyUnit(BOOL on);
NSURL *LMCallRecDirectory(void);

#pragma mark Anti-recall
void LMAntiRecallInstall(void);
BOOL LMAntiRecallEnabled(void);
void LMAntiRecallSetEnabled(BOOL on);

NSString *LMMyUid(void);

#pragma mark Auto reply
void LMAutoReplyInstall(void);
BOOL LMAutoReplyEnabled(void);
void LMAutoReplySetEnabled(BOOL on);
BOOL LMAutoReplyAI(void);
void LMAutoReplySetAI(BOOL on);
NSString *LMAutoReplyGet(NSString *key);   // text, cool, url, model, prompt, key
void LMAutoReplySet(NSString *key, NSString *value);

#pragma mark Screenshot guard
void LMScreenGuardInstall(void);
BOOL LMScreenGuardEnabled(void);
void LMScreenGuardSetEnabled(BOOL on);

#pragma mark Entry button
void LMEntryInstall(void);
BOOL LMEntryEnabled(void);
void LMEntrySetEnabled(BOOL on);
void LMEntryRefresh(void);

#pragma mark UI
void LMPresentDashboard(void);

#ifdef __cplusplus
}
#endif
