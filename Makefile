TARGET := iphone:clang:latest:15.0
ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = DepLao
DepLao_FILES = Tweak.m LMCore.m LMFakeGPS.m LMCallRec.m LMScreenGuard.m LMAntiRecall.m LMAutoReply.m LMEntry.m LMUI.m fishhook.c
DepLao_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
DepLao_FRAMEWORKS = Foundation UIKit AVFoundation AudioToolbox CoreLocation MapKit QuartzCore
DepLao_LDFLAGS = -install_name @rpath/DepLao.dylib
DepLao_USE_SUBSTRATE = 0

include $(THEOS_MAKE_PATH)/tweak.mk
