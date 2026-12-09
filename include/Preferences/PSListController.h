// Minimal compile-time-only declarations for the private Preferences framework.
//
// The real PSListController lives in the iOS 18.1 dyld shared cache at runtime;
// these headers only declare the small API surface LockScreenRestorePrefs uses,
// because stock iOS SDKs do not ship private framework headers. Do not add
// methods here that the code does not call.
#import <UIKit/UIKit.h>

@interface PSListController : UIViewController {
    NSArray *_specifiers;
}

- (NSArray *)specifiers;
- (id)loadSpecifiersFromPlistName:(NSString *)plistName target:(id)target;
- (void)reloadSpecifiers;
- (void)setPreferenceValue:(id)value specifier:(id)specifier;

@end
