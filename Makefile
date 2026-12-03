THEOS ?= $(HOME)/theos
ARCHS = arm64 arm64e
TARGET = iphone:clang:16.5:15.0
THEOS_PACKAGE_SCHEME ?= rootless
FINALPACKAGE = 1
DEBUG = 0

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = DouyinLiveGift
DouyinLiveGift_FILES = Tweak/Tweak.m
DouyinLiveGift_CFLAGS = -fobjc-arc
DouyinLiveGift_FRAMEWORKS = Foundation UIKit CoreGraphics
DouyinLiveGift_WEAK_FRAMEWORKS = CydiaSubstrate

include $(THEOS_MAKE_PATH)/tweak.mk

after-install::
	install.exec "killall -9 Aweme 2>/dev/null; exit 0"
