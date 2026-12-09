// Minimal compile-time-only declarations for the private Preferences framework.
//
// The real PSSpecifier lives in the iOS 18.1 dyld shared cache at runtime;
// this header only declares the API surface LockScreenRestorePrefs uses,
// because stock iOS SDKs do not ship private framework headers.
#import <Foundation/Foundation.h>

@interface PSSpecifier : NSObject

- (id)propertyForKey:(NSString *)key;
- (void)setProperty:(id)property forKey:(NSString *)key;

@end
