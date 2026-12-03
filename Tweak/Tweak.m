// DouyinLiveGift probe v0.0.1
// Read-only runtime search: enumerates loaded classes and their methods,
// looking for gift-send entry points (selectors containing "sendgift",
// e.g. sendGiftWithGiftId:config:count:...). Writes matches to the
// sandbox Documents folder, copies the report to the pasteboard, and
// shows a one-time alert when the first match is found. It does NOT
// hook or modify anything.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSString * const kProbeFileName = @"DouyinLiveGiftProbe.txt";
static BOOL gAlertShown = NO;
static NSMutableSet<NSString *> *gFound;       // "Class|-sel" dedup keys
static NSMutableArray<NSString *> *gLines;     // report lines
static NSInteger gLastClassCount = 0;
static NSInteger gScanIndex = 0;

static UIWindow *DLKeyWindow(void) {
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        if (scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *w in ((UIWindowScene *)scene).windows) if (w.isKeyWindow) return w;
        return ((UIWindowScene *)scene).windows.firstObject;
    }
    return nil;
}

static UIViewController *DLTopViewController(UIViewController *vc) {
    if (!vc) return nil;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    if ([vc isKindOfClass:[UINavigationController class]]) return DLTopViewController([(UINavigationController *)vc visibleViewController]);
    if ([vc isKindOfClass:[UITabBarController class]]) return DLTopViewController([(UITabBarController *)vc selectedViewController]);
    return vc;
}

static void DLWriteReport(void) {
    NSString *appVer = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"?";
    NSMutableString *r = [NSMutableString stringWithFormat:@"DouyinLiveGift probe v0.0.1\napp=%@ ios=%@ scans=%ld classes=%ld matches=%lu\n\n",
        appVer, [[UIDevice currentDevice] systemVersion], (long)gScanIndex, (long)gLastClassCount, (unsigned long)gLines.count];
    for (NSString *line in gLines) [r appendFormat:@"%@\n", line];
    NSString *docs = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    [r writeToFile:[docs stringByAppendingPathComponent:kProbeFileName] atomically:YES encoding:NSUTF8StringEncoding error:nil];
    [UIPasteboard generalPasteboard].string = r;
}

static void DLMaybeAlert(void) {
    if (gAlertShown || gLines.count == 0) return;
    gAlertShown = YES;
    UIWindow *window = DLKeyWindow();
    UIViewController *top = DLTopViewController(window.rootViewController);
    if (!top) { gAlertShown = NO; return; }
    NSString *msg = [NSString stringWithFormat:@"找到 %lu 条 sendGift 相关方法，报告已复制到剪贴板，粘贴发给 Muse；文件也在沙盒 Documents/%@。如果还没进直播间，进任意直播间再等半分钟，报告会自动更新。", (unsigned long)gLines.count, kProbeFileName];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"送礼方法探针完成" message:msg preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [top presentViewController:alert animated:YES completion:nil];
}

static void DLScanOneClass(Class cls, BOOL isMeta) {
    unsigned int count = 0;
    Method *methods = class_copyMethodList(cls, &count);
    if (!methods) return;
    NSString *clsName = NSStringFromClass(cls);
    for (unsigned int i = 0; i < count; i++) {
        @autoreleasepool {
            SEL sel = method_getName(methods[i]);
            NSString *selName = NSStringFromSelector(sel);
            NSString *low = selName.lowercaseString;
            BOOL hit = [low containsString:@"sendgift"] || ([low containsString:@"gift"] && [low containsString:@"send"]);
            if (hit) {
                NSString *key = [NSString stringWithFormat:@"%@|%@%@", clsName, isMeta ? @"+" : @"-", selName];
                @synchronized (gFound) {
                    if (![gFound containsObject:key]) {
                        [gFound addObject:key];
                        const char *types = method_getTypeEncoding(methods[i]);
                        NSString *line = [NSString stringWithFormat:@"%@ %@%@  types=%s", clsName, isMeta ? @"+" : @"-", selName, types ?: ""];
                        [gLines addObject:line];
                    }
                }
            }
        }
    }
    free(methods);
}

static void DLScan(void) {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        int total = objc_getClassList(NULL, 0);
        if (total <= 0) return;
        // Skip rescanning when almost no new classes were loaded.
        if (gLastClassCount > 0 && labs(total - gLastClassCount) < 50 && gScanIndex > 0) return;
        gLastClassCount = total;
        gScanIndex++;
        Class *classes = (__unsafe_unretained Class *)malloc(sizeof(Class) * total);
        if (!classes) return;
        objc_getClassList(classes, total);
        for (int i = 0; i < total; i++) {
            @autoreleasepool {
                DLScanOneClass(classes[i], NO);
                DLScanOneClass(object_getClass(classes[i]), YES);
            }
        }
        free(classes);
        dispatch_async(dispatch_get_main_queue(), ^{
            DLWriteReport();
            DLMaybeAlert();
        });
    });
}

__attribute__((constructor)) static void DLInit(void) {
    @autoreleasepool {
        gFound = [NSMutableSet set];
        gLines = [NSMutableArray array];
        // First scan soon after launch; then keep rescanning for ~5 minutes
        // so classes that load only when entering a live room get caught.
        for (NSInteger t = 6; t <= 300; t += 18) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(t * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ DLScan(); });
        }
    }
}
