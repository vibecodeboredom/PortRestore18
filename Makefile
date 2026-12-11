ifeq ($(THEOS),)
$(error THEOS is not set. export THEOS=~/theos)
endif

# iOS 18.1 SDK (from theos/sdks); ported to iOS 18.1.
TARGET := iphone:clang:18.1:18.0
INSTALL_TARGET_PROCESSES = SpringBoard
ARCHS = arm64 arm64e
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = LockScreenRestore

LockScreenRestore_FILES = Tweak.xm LSRWallpaperPane.xm DebugTools.m Diag.m
# -Wno-deprecated-declarations: the tweak overrides traitCollectionDidChange:,
# deprecated in iOS 17.0 (use UITraitChangeObservable instead). The override
# still works at runtime; silencing keeps the iOS 18.1 SDK build green
# without rewriting the trait-change handling. Revisit if Apple removes it.
LockScreenRestore_CFLAGS = -fobjc-arc -Wno-deprecated-declarations -DLSR_DIAG
LockScreenRestore_FRAMEWORKS = UIKit Foundation CoreText AVFoundation CoreMedia ImageIO CoreMotion

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += lockscreenrestoreprefs
include $(THEOS_MAKE_PATH)/aggregate.mk
