TARGET := iphone:clang:latest:15.0
ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = Lumen
Lumen_FILES = Tweak.m LMCore.m LMFakeGPS.m LMCallRec.m LMScreenGuard.m LMAntiRecall.m LMEntry.m LMUI.m fishhook.c
Lumen_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
Lumen_FRAMEWORKS = Foundation UIKit AVFoundation AudioToolbox CoreLocation MapKit QuartzCore
Lumen_LDFLAGS = -install_name @rpath/Lumen.dylib
Lumen_USE_SUBSTRATE = 0

include $(THEOS_MAKE_PATH)/tweak.mk
