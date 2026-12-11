// Diagnostic build only (compiled with -DLSR_DIAG): on injection into SpringBoard or
// Preferences, append a report to /var/mobile/Documents/LockScreenRestoreDiag.log saying
// which hook-target classes exist on this iOS, what related classes are actually called,
// what the prefs say, and whether the wallpaper download list can be fetched from Settings.

#ifdef LSR_DIAG

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#import <sys/utsname.h>

static NSString *const kLSRDiagLogPath = @"/var/mobile/Documents/LockScreenRestoreDiag.log";

static void LSRDiagAppend(NSString *text) {
    NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:kLSRDiagLogPath];
    if (!fh) {
        [text writeToFile:kLSRDiagLogPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
        return;
    }
    [fh seekToEndOfFile];
    [fh writeData:[text dataUsingEncoding:NSUTF8StringEncoding]];
    [fh closeFile];
}

static void LSRDiagCheckClasses(NSMutableString *out, NSString *title, NSArray<NSString *> *names) {
    [out appendFormat:@"\n-- %@ --\n", title];
    for (NSString *name in names) {
        Class cls = NSClassFromString(name);
        if (!cls) {
            [out appendFormat:@"MISSING  %@\n", name];
            continue;
        }
        unsigned int im = 0, cm = 0;
        Method *m = class_copyMethodList(cls, &im); free(m);
        m = class_copyMethodList(object_getClass(cls), &cm); free(m);
        [out appendFormat:@"exists   %@ (super: %@, %u instance + %u class methods)\n",
            name, NSStringFromClass(class_getSuperclass(cls)), im, cm];
    }
}

static void LSRDiagCensus(NSMutableString *out, NSArray<NSString *> *fragments) {
    [out appendString:@"\n-- class census (names containing fragment) --\n"];
    int num = objc_getClassList(NULL, 0);
    Class *classes = (Class *)malloc(sizeof(Class) * (unsigned long)num);
    num = objc_getClassList(classes, num);
    NSMutableArray<NSString *> *all = [NSMutableArray arrayWithCapacity:(NSUInteger)num];
    for (int i = 0; i < num; i++) [all addObject:NSStringFromClass(classes[i])];
    free(classes);
    for (NSString *fragment in fragments) {
        NSMutableArray<NSString *> *hits = [NSMutableArray new];
        for (NSString *name in all) {
            if ([name rangeOfString:fragment options:NSCaseInsensitiveSearch].location != NSNotFound) {
                [hits addObject:name];
            }
        }
        [hits sortUsingSelector:@selector(compare:)];
        [out appendFormat:@"[%@] %lu classes:\n", fragment, (unsigned long)hits.count];
        for (NSString *name in hits) [out appendFormat:@"  %@\n", name];
    }
}

static void LSRDiagListDir(NSMutableString *out, NSString *path) {
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL isDir = NO;
    BOOL exists = [fm fileExistsAtPath:path isDirectory:&isDir];
    [out appendFormat:@"%@: %@\n", path, exists ? (isDir ? @"directory" : @"file") : @"MISSING"];
    if (exists && isDir) {
        for (NSString *name in [[fm contentsOfDirectoryAtPath:path error:nil]
                                 sortedArrayUsingSelector:@selector(compare:)]) {
            NSString *full = [path stringByAppendingPathComponent:name];
            NSDictionary *attrs = [fm attributesOfItemAtPath:full error:nil];
            [out appendFormat:@"  %@ (%@, %@ bytes, modified %@)\n", name,
                attrs[NSFileType], attrs[NSFileSize], attrs[NSFileModificationDate]];
        }
    }
}

static void LSRDiagRun(void) {
    NSString *process = [NSProcessInfo processInfo].processName;
    BOOL springBoard = [process isEqualToString:@"SpringBoard"];
    BOOL preferences = [process isEqualToString:@"Preferences"];
    if (!springBoard && !preferences) return;

    struct utsname uts;
    uname(&uts);
    NSOperatingSystemVersion v = [NSProcessInfo processInfo].operatingSystemVersion;
    CGSize screen = [UIScreen mainScreen].bounds.size;

    NSMutableString *out = [NSMutableString new];
    [out appendFormat:@"\n===== LockScreenRestore diag — %@ — process %@ =====\n", [NSDate date], process];
    [out appendFormat:@"device %s, iOS %ld.%ld.%ld, screen %.0fx%.0f @%.0fx\n",
        uts.machine, (long)v.majorVersion, (long)v.minorVersion, (long)v.patchVersion,
        screen.width, screen.height, [UIScreen mainScreen].scale];

    for (NSString *path in @[@"/var/jb/var/mobile/Library/Preferences/com.aronsz26.lockscreenrestore.plist",
                             @"/var/mobile/Library/Preferences/com.aronsz26.lockscreenrestore.plist"]) {
        NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:path];
        [out appendFormat:@"prefs %@: %@\n", path, prefs ?: @"(missing/unreadable)"];
    }

    if (springBoard) {
        LSRDiagCheckClasses(out, @"clock (known working)", @[
            @"SBFLockScreenDateView", @"CSProminentTimeView", @"_UIAnimatingLabel",
            @"CSProminentSubtitleDateView", @"CSProminentDisplayView",
            @"CSProminentDisplayViewController", @"CSCombinedListViewController",
            @"SBUIProudLockIconView", @"CSProudLockViewController",
            @"PBUIPosterFloatingLayerReplica", @"CSBatteryChargingView",
            @"_CSSingleBatteryChargingView", @"_CSDoubleBatteryChargingView"]);
        LSRDiagCheckClasses(out, @"focus", @[
            @"CSFocusActivityView", @"CSAdjunctItemView", @"CSFocusActivityManager",
            @"NCNotificationListCountIndicatorView"]);
        LSRDiagCheckClasses(out, @"notifications", @[
            @"CSCoverSheetView", @"NCNotificationListView", @"NCNotificationListSectionHeaderView",
            @"NCNotificationSeamlessContentView", @"NCNotificationShortLookView",
            @"NCNotificationMasterList", @"NCNotificationListSupplementaryHostingView"]);
        LSRDiagCheckClasses(out, @"wallpaper", @[
            @"_SBWallpaperSecureWindow", @"PBUIBokehWallpaperView", @"PBUIBokehWallpaperCircle",
            @"PBUIWallpaperView", @"MTMaterialView", @"CSCoverSheetViewController",
            @"SBWallpaperEffectView", @"SBDashBoardWallpaperEffectView"]);
        LSRDiagCheckClasses(out, @"unlock + icon labels", @[
            @"CSCoverSheetTransitionsSettings", @"SBUILegibilityShadowView"]);
        LSRDiagCensus(out, @[@"CSFocus", @"NCNotification", @"CSCoverSheet", @"PBUI",
                             @"Wallpaper", @"SBUILegibility", @"CSAdjunct", @"Poster"]);
    }

    if (preferences) {
        void *handle = dlopen("/System/Library/PrivateFrameworks/Settings/WallpaperSettings.framework/WallpaperSettings",
                              RTLD_NOW);
        [out appendFormat:@"dlopen WallpaperSettings.framework: %@\n", handle ? @"ok" : @(dlerror() ?: "?")];
        LSRDiagCheckClasses(out, @"wallpaper pane (Settings)", @[
            @"WSWallpaperSettingsCoordinator", @"WallpaperSettings.WallpaperAlbumListController",
            @"WallpaperAlbumListTableViewController", @"WallpaperAlbumListTableViewControllerPhoneSpec",
            @"WallpaperSettings.WallpaperCollectionsCell", @"SBSUIWallpaperPreviewView",
            @"SBSUIWallpaperPreviewViewController", @"PSURLManager"]);
        Class coordinator = NSClassFromString(@"WSWallpaperSettingsCoordinator");
        if (coordinator) {
            [out appendFormat:@"coordinator responds to start: %d, navigationController: %d\n",
                [coordinator instancesRespondToSelector:@selector(start)],
                [coordinator instancesRespondToSelector:@selector(navigationController)]];
        }
        LSRDiagCensus(out, @[@"Wallpaper", @"WSWallpaper"]);
    }

    [out appendString:@"\n-- wallpaper files --\n"];
    LSRDiagListDir(out, @"/var/mobile/Library/LockScreenRestore/Wallpapers");
    LSRDiagListDir(out, @"/var/mobile/Library/Caches/LockScreenRestore");

    LSRDiagAppend(out);

    if (preferences) {
        // Can Settings actually fetch the download list? (GitHub tree, same URL the pane uses.)
        NSURL *url = [NSURL URLWithString:
            @"https://api.github.com/repos/SniperGER/iOS-Wallpapers/git/trees/master?recursive=1"];
        [[[NSURLSession sharedSession] dataTaskWithURL:url
                                     completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
            long status = [(NSHTTPURLResponse *)response statusCode];
            id json = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            NSUInteger entries = [json isKindOfClass:[NSDictionary class]]
                ? [json[@"tree"] count] : 0;
            LSRDiagAppend([NSString stringWithFormat:
                @"\n-- download list fetch (Preferences) --\nstatus %ld, %lu bytes, %lu tree entries, error %@\n",
                status, (unsigned long)data.length, (unsigned long)entries, error]);
        }] resume];
    }
}

__attribute__((constructor)) static void LSRDiagInstall(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ LSRDiagRun(); });
    });
}

#endif
