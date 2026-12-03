// DouyinLiveGift probe v0.0.2 (capture probe)
// Log-only hooks on the live gift-send chain. Real gifts still send and
// deduct normally; the probe only records:
//   1. IESLiveSendGiftAPIImpl -sendGiftWithGiftId:config:count:sendType:sendScene:extra:callback:
//      -> argument classes/values + a shallow dump of the config object
//   2. IESLiveGiveGiftStore -sendGift:config:count:sendType:sendScene:traceTool:extraParams:callback:
//   3. IESLiveGiveGiftStore -createGiftFakeGiftMessagesWithToUser:sendGiftResponseData:...
//      -> the REAL success response object (class + property dump), which is
//         what a local-send implementation must fabricate
//   4. HTSLiveGiftMessage +messagesGiftSendResponseData:sendUser:toUser:room:...
// Output: sandbox Documents/DouyinLiveGiftProbe.txt (+ pasteboard, one alert).
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <substrate.h>

static NSString * const kProbeFileName = @"DouyinLiveGiftProbe.txt";
static NSMutableString *gLog;
static BOOL gAlertShown = NO;
static BOOL gCaptured = NO;
static void DLMaybeAlertLater(void);

static void DLFlush(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSString *docs = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
        @synchronized (gLog) {
            [gLog writeToFile:[docs stringByAppendingPathComponent:kProbeFileName] atomically:YES encoding:NSUTF8StringEncoding error:nil];
            [UIPasteboard generalPasteboard].string = gLog;
        }
    });
}

static void DLLog(NSString *line) {
    @synchronized (gLog) {
        [gLog appendFormat:@"%@\n", line];
    }
    DLFlush();
}

static NSString *DLShortDesc(id obj) {
    if (!obj) return @"(nil)";
    if ([obj isKindOfClass:[NSString class]] || [obj isKindOfClass:[NSNumber class]]) {
        NSString *s = [obj description];
        if (s.length > 120) s = [[s substringToIndex:120] stringByAppendingString:@"..."];
        return [NSString stringWithFormat:@"%@(%@)", NSStringFromClass([obj class]), s];
    }
    if ([obj isKindOfClass:[NSArray class]]) return [NSString stringWithFormat:@"NSArray(count=%lu)", (unsigned long)[obj count]];
    if ([obj isKindOfClass:[NSDictionary class]]) return [NSString stringWithFormat:@"NSDictionary(keys=%@)", [[obj allKeys] componentsJoinedByString:@","]];
    return NSStringFromClass([obj class]);
}

// Shallow property dump: property name -> short desc of its value.
static NSString *DLDumpProps(id obj) {
    if (!obj) return @"(nil)";
    NSMutableString *out = [NSMutableString stringWithFormat:@"<%@>", NSStringFromClass([obj class])];
    unsigned int count = 0;
    objc_property_t *props = class_copyPropertyList([obj class], &count);
    for (unsigned int i = 0; i < count && i < 48; i++) {
        const char *name = property_getName(props[i]);
        NSString *key = [NSString stringWithUTF8String:name];
        id value = nil;
        @try { value = [obj valueForKey:key]; } @catch (id e) { value = nil; }
        if (value) [out appendFormat:@"\n    %@ = %@", key, DLShortDesc(value)];
    }
    if (props) free(props);
    return out;
}

#pragma mark - hook: API layer

static void (*orig_API_sendGift)(id, SEL, id, id, long long, long long, unsigned long long, id, id);
static void hook_API_sendGift(id self, SEL _cmd, id giftId, id config, long long count, long long sendType, unsigned long long sendScene, id extra, id callback) {
    gCaptured = YES;
    DLLog([NSString stringWithFormat:@"\n[SEND-API] giftId=%@ count=%lld sendType=%lld sendScene=%llu extra=%@ callback=%@",
           DLShortDesc(giftId), count, sendType, sendScene, DLShortDesc(extra), callback ? @"<block>" : @"(nil)"]);
    DLLog([NSString stringWithFormat:@"[SEND-API config] %@", DLDumpProps(config)]);
    orig_API_sendGift(self, _cmd, giftId, config, count, sendType, sendScene, extra, callback);
    DLMaybeAlertLater();
}

#pragma mark - hook: store layer

static void (*orig_Store_sendGift)(id, SEL, id, id, long long, long long, unsigned long long, id, id, id);
static void hook_Store_sendGift(id self, SEL _cmd, id gift, id config, long long count, long long sendType, unsigned long long sendScene, id traceTool, id extraParams, id callback) {
    DLLog([NSString stringWithFormat:@"\n[SEND-STORE] gift=%@ count=%lld sendType=%lld sendScene=%llu extraParams=%@",
           DLShortDesc(gift), count, sendType, sendScene, DLShortDesc(extraParams)]);
    DLLog([NSString stringWithFormat:@"[SEND-STORE gift dump] %@", DLDumpProps(gift)]);
    DLLog([NSString stringWithFormat:@"[SEND-STORE config dump] %@", DLDumpProps(config)]);
    orig_Store_sendGift(self, _cmd, gift, config, count, sendType, sendScene, traceTool, extraParams, callback);
}

static id (*orig_Store_fakeMsgs)(id, SEL, id, id, id, id, id);
static id hook_Store_fakeMsgs(id self, SEL _cmd, id toUser, id responseData, id extraData, id giftID, id traceTool) {
    DLLog([NSString stringWithFormat:@"\n[FAKE-MSG-FACTORY] toUser=%@ giftID=%@", DLShortDesc(toUser), DLShortDesc(giftID)]);
    DLLog([NSString stringWithFormat:@"[RESPONSE dump] %@", DLDumpProps(responseData)]);
    DLLog([NSString stringWithFormat:@"[RESPONSE extraData] %@", DLDumpProps(extraData)]);
    id result = orig_Store_fakeMsgs(self, _cmd, toUser, responseData, extraData, giftID, traceTool);
    DLLog([NSString stringWithFormat:@"[FAKE-MSG-FACTORY result] %@", DLShortDesc(result)]);
    if ([result isKindOfClass:[NSArray class]] && [result count] > 0) {
        DLLog([NSString stringWithFormat:@"[GIFT-MESSAGE dump] %@", DLDumpProps([result firstObject])]);
    }
    return result;
}

static id (*orig_Msg_messages)(id, SEL, id, id, id, id, id, id, id);
static id hook_Msg_messages(id self, SEL _cmd, id responseData, id sendUser, id toUser, id room, id extraData, id giftID, id traceTool) {
    DLLog([NSString stringWithFormat:@"\n[MSG-BUILDER] giftID=%@", DLShortDesc(giftID)]);
    DLLog([NSString stringWithFormat:@"[MSG-BUILDER response dump] %@", DLDumpProps(responseData)]);
    DLLog([NSString stringWithFormat:@"[MSG-BUILDER sendUser dump] %@", DLDumpProps(sendUser)]);
    DLLog([NSString stringWithFormat:@"[MSG-BUILDER room dump] %@", DLDumpProps(room)]);
    return orig_Msg_messages(self, _cmd, responseData, sendUser, toUser, room, extraData, giftID, traceTool);
}

#pragma mark - alert

static UIWindow *DLKeyWindow(void) {
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        if (scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *w in ((UIWindowScene *)scene).windows) if (w.isKeyWindow) return w;
        return ((UIWindowScene *)scene).windows.firstObject;
    }
    return nil;
}

static UIViewController *DLTopVC(UIViewController *vc) {
    if (!vc) return nil;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    if ([vc isKindOfClass:[UINavigationController class]]) return DLTopVC([(UINavigationController *)vc visibleViewController]);
    if ([vc isKindOfClass:[UITabBarController class]]) return DLTopVC([(UITabBarController *)vc selectedViewController]);
    return vc;
}

static void DLMaybeAlertLater(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gAlertShown || !gCaptured) return;
        gAlertShown = YES;
        UIViewController *top = DLTopVC(DLKeyWindow().rootViewController);
        if (!top) { gAlertShown = NO; return; }
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"已捕获一次送礼"
            message:@"送礼参数和成功回包已记录并复制到剪贴板，粘贴发给 Muse；文件也在沙盒 Documents/DouyinLiveGiftProbe.txt。"
            preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
        [top presentViewController:alert animated:YES completion:nil];
    });
}

#pragma mark - FakeGiftView structure dump (route used by the reference tweak)

static BOOL gDumped = NO;

static void DLDumpClassShape(Class cls, NSString *label) {
    if (!cls) { DLLog([NSString stringWithFormat:@"[FAKEVIEW] %@ not loaded yet", label]); return; }
    NSMutableString *out = [NSMutableString stringWithFormat:@"[FAKEVIEW] %@ properties:", label];
    unsigned int pc = 0;
    objc_property_t *props = class_copyPropertyList(cls, &pc);
    for (unsigned int i = 0; i < pc; i++) {
        [out appendFormat:@"\n    %@ %s", [NSString stringWithUTF8String:property_getName(props[i])], property_getAttributes(props[i])];
    }
    if (props) free(props);
    unsigned int ic = 0;
    Ivar *ivars = class_copyIvarList(cls, &ic);
    if (ic > 0) {
        [out appendString:@"\n  ivars:"];
        for (unsigned int i = 0; i < ic; i++) {
            [out appendFormat:@"\n    %s %s", ivar_getName(ivars[i]), ivar_getTypeEncoding(ivars[i]) ?: ""];
        }
    }
    if (ivars) free(ivars);
    unsigned int mc = 0;
    Method *methods = class_copyMethodList(cls, &mc);
    if (mc > 0) {
        [out appendString:@"\n  methods:"];
        for (unsigned int i = 0; i < mc && i < 40; i++) {
            [out appendFormat:@"\n    %@", NSStringFromSelector(method_getName(methods[i]))];
        }
    }
    if (methods) free(methods);
    DLLog(out);
}

static void DLFakeViewDump(void) {
    if (gDumped) return;
    Class paramCls = NSClassFromString(@"IESLiveCreateFakeGiftViewParamModel");
    Class implCls = NSClassFromString(@"IESLiveCreateFakeGiftViewMethodImpl");
    if (!paramCls && !implCls) return;
    gDumped = YES;
    DLDumpClassShape(paramCls, @"IESLiveCreateFakeGiftViewParamModel");
    DLDumpClassShape(implCls, @"IESLiveCreateFakeGiftViewMethodImpl");
    // Who implements dispatchGiftMessage: ? (targeted scan: live/gift classes only)
    SEL dispatchSel = NSSelectorFromString(@"dispatchGiftMessage:");
    NSMutableArray<NSString *> *owners = [NSMutableArray array];
    int total = objc_getClassList(NULL, 0);
    if (total > 0) {
        Class *classes = (__unsafe_unretained Class *)malloc(sizeof(Class) * total);
        if (classes) {
            objc_getClassList(classes, total);
            for (int i = 0; i < total && owners.count < 20; i++) {
                @autoreleasepool {
                    NSString *name = NSStringFromClass(classes[i]);
                    if ([name containsString:@"Gift"] || [name containsString:@"Live"]) {
                        if (class_getInstanceMethod(classes[i], dispatchSel)) {
                            [owners addObject:name];
                        }
                    }
                }
            }
            free(classes);
        }
    }
    DLLog([NSString stringWithFormat:@"[FAKEVIEW] dispatchGiftMessage: owners (gift/live classes): %@", [owners componentsJoinedByString:@", "]]);
}

#pragma mark - install

static BOOL DLHookOne(Class cls, SEL sel, IMP hook, IMP *orig, BOOL isClassMethod) {
    if (!cls) return NO;
    Method m = isClassMethod ? class_getClassMethod(cls, sel) : class_getInstanceMethod(cls, sel);
    if (!m) return NO;
    MSHookMessageEx(cls, sel, hook, orig);
    return YES;
}

static BOOL gHooked1 = NO, gHooked2 = NO, gHooked3 = NO, gHooked4 = NO;

static void DLInstall(void) {
    if ((void *)MSHookMessageEx == NULL) { DLLog(@"[install] substrate unavailable"); return; }
    if (!gHooked1) gHooked1 = DLHookOne(NSClassFromString(@"IESLiveSendGiftAPIImpl"),
        NSSelectorFromString(@"sendGiftWithGiftId:config:count:sendType:sendScene:extra:callback:"),
        (IMP)hook_API_sendGift, (IMP *)&orig_API_sendGift, NO);
    if (!gHooked2) gHooked2 = DLHookOne(NSClassFromString(@"IESLiveGiveGiftStore"),
        NSSelectorFromString(@"sendGift:config:count:sendType:sendScene:traceTool:extraParams:callback:"),
        (IMP)hook_Store_sendGift, (IMP *)&orig_Store_sendGift, NO);
    if (!gHooked3) gHooked3 = DLHookOne(NSClassFromString(@"IESLiveGiveGiftStore"),
        NSSelectorFromString(@"createGiftFakeGiftMessagesWithToUser:sendGiftResponseData:extraData:giftIDForSendRequest:traceTool:"),
        (IMP)hook_Store_fakeMsgs, (IMP *)&orig_Store_fakeMsgs, NO);
    if (!gHooked4) gHooked4 = DLHookOne(NSClassFromString(@"HTSLiveGiftMessage"),
        NSSelectorFromString(@"messagesGiftSendResponseData:sendUser:toUser:room:extraData:giftIDForSendRequest:traceTool:"),
        (IMP)hook_Msg_messages, (IMP *)&orig_Msg_messages, YES);
    static BOOL loggedOnce = NO;
    if (!loggedOnce && gHooked1 && gHooked2 && gHooked3 && gHooked4) {
        loggedOnce = YES;
        DLLog(@"[install] all 4 hooks installed");
    }
    DLFakeViewDump();
}

__attribute__((constructor)) static void DLInit(void) {
    @autoreleasepool {
        gLog = [NSMutableString stringWithFormat:@"DouyinLiveGift probe v0.0.3 (capture + fakeview dump)\napp=%@ ios=%@\n",
            [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"?",
            [[UIDevice currentDevice] systemVersion]];
        // Live classes load lazily; retry installation for ~5 minutes.
        for (NSInteger t = 3; t <= 300; t += 15) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DLInstall(); });
        }
    }
}
