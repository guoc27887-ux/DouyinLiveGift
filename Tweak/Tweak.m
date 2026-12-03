// DouyinLiveGift v0.1.0 (first functional build)
// Route mirrors the reference tweak (siwenjiajia 抖音优化):
//   - intercept IESLiveSendGiftAPIImpl -sendGiftWithGiftId:config:count:...
//     when the master switch is on (no network send, zero real diamonds)
//   - play the official full-screen effect locally through Douyin's own
//     fake-gift channel: IESLiveCreateFakeGiftViewParamModel ->
//     IESLiveCreateFakeGiftViewMethodImpl -callWithParamModel:completionHandler:
//   - virtual balance / session contribution bookkeeping is local only.
// Settings UI is injected into Douyin's settings page (DLEntry).
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <substrate.h>
#import "DLCommon.h"
#import "DLEntry.h"

#pragma mark - helpers

static BOOL DLHasProperty(id obj, NSString *name) {
    if (!obj || !name.length) return NO;
    const char *c = name.UTF8String;
    for (Class cls = [obj class]; cls; cls = class_getSuperclass(cls)) {
        if (class_getProperty(cls, c)) return YES;
    }
    return NO;
}

static id DLGet(id obj, NSString *key) {
    if (!DLHasProperty(obj, key)) return nil;
    @try { return [obj valueForKey:key]; } @catch (id e) { return nil; }
}

static BOOL DLSet(id obj, NSString *key, id value) {
    if (!DLHasProperty(obj, key)) return NO;
    @try { [obj setValue:value forKey:key]; return YES; } @catch (id e) { return NO; }
}

static NSString *DLShort(id obj) {
    if (!obj) return @"(nil)";
    if ([obj isKindOfClass:[NSString class]]) {
        NSString *s = obj;
        return s.length > 80 ? [[s substringToIndex:80] stringByAppendingString:@"..."] : s;
    }
    if ([obj isKindOfClass:[NSNumber class]]) return [obj stringValue];
    if ([obj isKindOfClass:[NSArray class]]) return [NSString stringWithFormat:@"<NSArray %lu>", (unsigned long)[obj count]];
    if ([obj isKindOfClass:[NSDictionary class]]) return [NSString stringWithFormat:@"<NSDictionary %@>", [[obj allKeys] componentsJoinedByString:@","]];
    return [NSString stringWithFormat:@"<%@>", NSStringFromClass([obj class])];
}

static NSArray<NSString *> *DLAllProps(Class cls) {
    NSMutableArray *names = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    for (Class c = cls; c && c != [NSObject class]; c = class_getSuperclass(c)) {
        unsigned int count = 0;
        objc_property_t *props = class_copyPropertyList(c, &count);
        for (unsigned int i = 0; i < count; i++) {
            NSString *n = @(property_getName(props[i]));
            if (![seen containsObject:n]) { [seen addObject:n]; [names addObject:n]; }
        }
        free(props);
    }
    return names;
}

/// Dump an object's properties once per class (diagnostics).
static void DLDumpOnce(id obj, NSString *tag) {
    if (!obj) return;
    static NSMutableSet<NSString *> *dumped;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ dumped = [NSMutableSet set]; });
    NSString *clsName = NSStringFromClass([obj class]);
    @synchronized (dumped) {
        if ([dumped containsObject:clsName]) return;
        [dumped addObject:clsName];
    }
    NSMutableString *s = [NSMutableString stringWithFormat:@"[%@ dump %@]", tag, clsName];
    for (NSString *name in DLAllProps([obj class])) {
        id v = DLGet(obj, name);
        if (v) [s appendFormat:@"\n    %@ = %@", name, DLShort(v)];
    }
    DLLogAlways(@"%@", s);
}

/// Pick the first non-nil value among candidate keys (case-insensitive fallback scan).
static id DLPick(id obj, NSArray<NSString *> *keys) {
    for (NSString *k in keys) {
        id v = DLGet(obj, k);
        if (v) return v;
    }
    // case-insensitive scan
    for (NSString *name in DLAllProps([obj class])) {
        for (NSString *k in keys) {
            if ([name.lowercaseString isEqualToString:k.lowercaseString]) {
                id v = DLGet(obj, name);
                if (v) return v;
            }
        }
    }
    return nil;
}

static long long DLToLongLong(id v) {
    if ([v isKindOfClass:[NSNumber class]]) return [v longLongValue];
    if ([v isKindOfClass:[NSString class]]) return [v longLongValue];
    return 0;
}

static NSString *DLToString(id v) {
    if ([v isKindOfClass:[NSString class]]) return v;
    if ([v isKindOfClass:[NSNumber class]]) return [v stringValue];
    if ([v isKindOfClass:[NSURL class]]) return [v absoluteString];
    return nil;
}

/// HTSLiveImage-style object -> a URL string (urlList[0] / uri / url ...).
static NSString *DLImageURLString(id imageObj) {
    if (!imageObj) return nil;
    NSString *s = DLToString(imageObj);
    if (s) return s;
    id urlList = DLPick(imageObj, @[@"urlList", @"urls", @"url_list", @"imageUrlList"]);
    if ([urlList isKindOfClass:[NSArray class]] && [urlList count]) {
        NSString *u = DLToString([urlList firstObject]);
        if (u) return u;
    }
    return DLToString(DLPick(imageObj, @[@"uri", @"url", @"imageURL", @"src", @"webpUrl"]));
}

#pragma mark - fake gift dispatch

static NSMutableDictionary<NSNumber *, NSMutableDictionary *> *gCombo; // giftID -> {total, last}

static void DLDispatchFakeGift(NSNumber *giftID, long long count, id config) {
    Class paramCls = NSClassFromString(@"IESLiveCreateFakeGiftViewParamModel");
    Class implCls = NSClassFromString(@"IESLiveCreateFakeGiftViewMethodImpl");
    if (!paramCls || !implCls) {
        DLLogAlways(@"[fake] FakeGiftView classes missing (param=%@ impl=%@)", paramCls, implCls);
        return;
    }
    // Metadata from the send config (best effort, keyword-picked).
    id giftObj = DLPick(config, @[@"gift", @"giftItem", @"giftModel", @"item"]);
    id metaSource = giftObj ?: config;
    NSString *title = DLToString(DLPick(metaSource, @[@"giftName", @"name", @"title", @"giftTitle"]));
    NSString *desc = DLToString(DLPick(metaSource, @[@"describe", @"desc", @"giftDescribe"]));
    // v0.1.4: gift.icon / gift.image are HTSLiveImage objects, not strings;
    // dig the URL out of the image object (and learn its fields once).
    id iconObj = DLPick(metaSource, @[@"icon"]);
    if (iconObj && !DLToString(iconObj)) DLDumpOnce(iconObj, @"gift-icon-image");
    NSString *icon = DLImageURLString(iconObj);
    if (!icon) icon = DLImageURLString(DLPick(metaSource, @[@"image"]));
    if (!icon) {
        id params = DLGet(config, @"params");
        if ([params isKindOfClass:[NSDictionary class]]) icon = DLToString([params objectForKey:@"gift_icon"]);
    }
    NSString *bg = DLImageURLString(DLPick(metaSource, @[@"webpImage"]));
    long long price = DLToLongLong(DLPick(metaSource, @[@"price", @"diamondCount", @"diamond", @"giftPrice", @"cost", @"unitDiamond", @"diamondPrice"]));
    long long duration = DLToLongLong(DLPick(metaSource, @[@"duration", @"effectDuration", @"playDuration"]));
    // v0.1.4: the config carries toUsers (plural); up to v0.1.3 only the
    // singular key was read and always missed, leaving the model's
    // userID/secUserID empty.
    id toUser = DLPick(config, @[@"toUser", @"targetUser", @"receiver"]);
    if (!toUser) {
        id toUsers = DLGet(config, @"toUsers");
        if ([toUsers isKindOfClass:[NSArray class]] && [toUsers count]) toUser = [toUsers firstObject];
    }
    NSString *toUserID = DLToString(DLPick(toUser ?: config, @[@"userID", @"userId", @"uid", @"id"]));
    NSString *toSecUserID = DLToString(DLPick(toUser ?: config, @[@"secUserID", @"secUserId", @"secUID", @"secUid"]));

    // Combo accumulation: same gift within 2.5s keeps adding.
    static dispatch_once_t once;
    dispatch_once(&once, ^{ gCombo = [NSMutableDictionary dictionary]; });
    long long comboTotal;
    @synchronized (gCombo) {
        NSMutableDictionary *entry = gCombo[giftID];
        NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
        if (entry && now - [entry[@"last"] doubleValue] < 2.5) {
            comboTotal = [entry[@"total"] longLongValue] + count;
        } else {
            comboTotal = count;
        }
        gCombo[giftID] = [@{@"total": @(comboTotal), @"last": @(now)} mutableCopy];
    }

    id model = nil;
    @try { model = [[paramCls alloc] init]; } @catch (id e) { model = nil; }
    if (!model) { DLLogAlways(@"[fake] param model alloc failed"); return; }
    DLSet(model, @"giftID", giftID);
    if (title) DLSet(model, @"title", title);
    if (desc) DLSet(model, @"describe", desc);
    if (icon) DLSet(model, @"iconImage", icon);
    if (bg) DLSet(model, @"backgroundImage", bg);
    DLSet(model, @"comboCount", @(comboTotal));
    if (price > 0) DLSet(model, @"giftPrice", @(price));
    if (duration > 0) DLSet(model, @"duration", @(duration));
    if (toUserID) DLSet(model, @"userID", toUserID);
    if (toSecUserID) DLSet(model, @"secUserID", toSecUserID);
    DLLogAlways(@"[fake] dispatch giftID=%@ count=%lld combo=%lld title=%@ icon=%@ price=%lld toUser=%@",
                giftID, count, comboTotal, title ?: @"-", icon ? @"<url>" : @"-", price, toUserID ?: @"-");

    @try {
        id impl = [[implCls alloc] init];
        SEL sel = NSSelectorFromString(@"callWithParamModel:completionHandler:");
        if ([impl respondsToSelector:sel]) {
            ((void (*)(id, SEL, id, id))objc_msgSend)(impl, sel, model, nil);
            DLLogAlways(@"[fake] callWithParamModel sent");
        } else {
            DLLogAlways(@"[fake] impl does not respond to callWithParamModel:completionHandler:");
        }
    } @catch (NSException *e) {
        DLLogAlways(@"[fake] dispatch exception: %@", e);
    }

    // Bookkeeping: virtual balance + session contribution.
    if (price > 0) {
        long long cost = price * count;
        DLSettings.balance = MAX(0LL, DLSettings.balance - cost);
        DLSettings.sessionContribution += cost;
        DLLogAlways(@"[fake] virtual cost=%lld balance=%lld contribution=%lld", cost, DLSettings.balance, DLSettings.sessionContribution);
    } else {
        DLLogAlways(@"[fake] price unknown, no balance deduction");
    }
}


#pragma mark - v0.1.2 probe (learn the real dispatch route)

static void DLProbeDispatchRoute(id config) {
    static BOOL done = NO;
    if (done) return;
    done = YES;
    // v0.1.3: step markers + @try so a crash in the probe leaves a trail
    // (v0.1.2 crashed the app on gift send; probe is the only new code in
    // that path, and its log was lost because logging was per-session).
    DLLogAlways(@"[probe] start");
    @try {
        // gift struct dump
        id gift = DLGet(config, @"gift");
        DLDumpOnce(gift, @"gift-struct");
        DLLogAlways(@"[probe] gift dump done");
        // toUsers[0] dump
        id toUsers = DLGet(config, @"toUsers");
        if ([toUsers isKindOfClass:[NSArray class]] && [toUsers count]) DLDumpOnce([toUsers firstObject], @"toUser");
        DLLogAlways(@"[probe] toUser dump done");
    } @catch (id e) {
        DLLogAlways(@"[probe] sync stage exception: %@", e);
    }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        DLLogAlways(@"[probe] scan begin");
        @try {
            // v0.1.4: NAME-FIRST scan. v0.1.2/v0.1.3 introspected the method
            // lists of all ~232k classes and the app died mid-scan (log stops
            // right after "scan begin", "scan done" never appears). Now only
            // class names are compared for every class (cheap, no
            // realization), and method lists are copied solely for the
            // handful of name-matched candidates.
            NSMutableString *owners = [NSMutableString stringWithString:@"[probe] dispatchFakeGiftViewWithModel: owners:"];
            NSMutableString *fakeClasses = [NSMutableString stringWithString:@"[probe] gift-route candidate classes:"];
            SEL targetSel = NSSelectorFromString(@"dispatchFakeGiftViewWithModel:");
            int total = objc_getClassList(NULL, 0);
            if (total > 0) {
                Class *classes = (Class *)malloc(sizeof(Class) * total);
                total = objc_getClassList(classes, total);
                for (int i = 0; i < total; i++) {
                    const char *name = class_getName(classes[i]);
                    if (!name) continue;
                    NSString *clsName = @(name);
                    if (![clsName containsString:@"FakeGift"] &&
                        ![clsName containsString:@"RebornGift"] &&
                        ![clsName containsString:@"GiftAnimation"]) continue;
                    unsigned int mc = 0;
                    Method *methods = class_copyMethodList(classes[i], &mc);
                    NSMutableArray *sels = [NSMutableArray array];
                    BOOL isInstanceOwner = NO;
                    for (unsigned int j = 0; j < mc; j++) {
                        SEL s = method_getName(methods[j]);
                        if (s == targetSel) isInstanceOwner = YES;
                        [sels addObject:NSStringFromSelector(s)];
                    }
                    if (methods) free(methods);
                    unsigned int imc = 0;
                    Method *imethods = class_copyMethodList(object_getClass(classes[i]), &imc);
                    BOOL isClassOwner = NO;
                    for (unsigned int j = 0; j < imc; j++) {
                        SEL s = method_getName(imethods[j]);
                        if (s == targetSel) isClassOwner = YES;
                        [sels addObject:[@"+" stringByAppendingString:NSStringFromSelector(s)]];
                    }
                    if (imethods) free(imethods);
                    if (isInstanceOwner || isClassOwner) [owners appendFormat:@" %@", clsName];
                    [fakeClasses appendFormat:@"\n    %@ : %@", clsName, [sels componentsJoinedByString:@", "]];
                }
                free(classes);
            }
            DLLogAlways(@"%@", owners);
            DLLogAlways(@"%@", fakeClasses);
        } @catch (id e) {
            DLLogAlways(@"[probe] scan exception: %@", e);
        }
        DLLogAlways(@"[probe] scan done");
    });
}

#pragma mark - gift send hook

static void (*orig_API_sendGift)(id, SEL, id, id, long long, long long, unsigned long long, id, id);
static void hook_API_sendGift(id self, SEL _cmd, id giftId, id config, long long count, long long sendType, unsigned long long sendScene, id extra, id callback) {
    NSNumber *giftIDNum = nil;
    if ([giftId isKindOfClass:[NSNumber class]]) giftIDNum = giftId;
    else if ([giftId isKindOfClass:[NSString class]]) giftIDNum = @([giftId longLongValue]);
    DLDumpOnce(config, @"send-config");
    if (!DLSettings.enabled) {
        DLLogAlways(@"[send] switch off -> real send giftID=%@ count=%lld", DLShort(giftId), count);
        orig_API_sendGift(self, _cmd, giftId, config, count, sendType, sendScene, extra, callback);
        return;
    }
    DLLogAlways(@"[send] INTERCEPTED giftID=%@ count=%lld sendType=%lld sendScene=%llu (no network, no callback)", DLShort(giftId), count, sendType, sendScene);
    DLProbeDispatchRoute(config);
    if (giftIDNum) {
        dispatch_async(dispatch_get_main_queue(), ^{
            DLDispatchFakeGift(giftIDNum, count, config);
        });
    } else {
        DLLogAlways(@"[send] giftID not numeric (%@), cannot dispatch fake gift", DLShort(giftId));
    }
    // Deliberately: no orig call (zero real diamonds), no callback invocation.
}

#pragma mark - settings page hook

static void (*orig_SettingsVCDidAppear)(id, SEL, BOOL);
static void hook_SettingsVCDidAppear(id self, SEL _cmd, BOOL animated) {
    orig_SettingsVCDidAppear(self, _cmd, animated);
    if ([self isKindOfClass:[UIViewController class]]) {
        [DLEntry ensureNativeEntryForSettingsViewController:(UIViewController *)self];
    }
}

#pragma mark - install

static BOOL gHookAPI = NO, gHookSettings = NO;

static void DLInstall(void) {
    if ((void *)MSHookMessageEx == NULL) return;
    if (!gHookAPI) {
        Class cls = NSClassFromString(@"IESLiveSendGiftAPIImpl");
        SEL sel = NSSelectorFromString(@"sendGiftWithGiftId:config:count:sendType:sendScene:extra:callback:");
        if (cls && class_getInstanceMethod(cls, sel)) {
            MSHookMessageEx(cls, sel, (IMP)hook_API_sendGift, (IMP *)&orig_API_sendGift);
            gHookAPI = YES;
            DLLogAlways(@"[install] sendGift API hook installed");
        }
    }
    if (!gHookSettings) {
        for (NSString *name in @[@"AWESettingsTableViewController", @"AWESettingsViewController"]) {
            Class cls = NSClassFromString(name);
            SEL sel = @selector(viewDidAppear:);
            if (cls && class_getInstanceMethod(cls, sel)) {
                MSHookMessageEx(cls, sel, (IMP)hook_SettingsVCDidAppear, (IMP *)&orig_SettingsVCDidAppear);
                gHookSettings = YES;
                DLLogAlways(@"[install] settings VC hook installed on %@", name);
                break;
            }
        }
    }
}

__attribute__((constructor)) static void DLInit(void) {
    @autoreleasepool {
        DLLogAlways(@"[init] DouyinLiveGift v0.1.4 loaded, app=%@",
            [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"?");
        for (NSInteger t = 3; t <= 240; t += 12) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DLInstall(); });
        }
    }
}
