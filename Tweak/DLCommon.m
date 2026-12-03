#import "DLCommon.h"
#import "DLSettingsVC.h"

static NSMutableString *gLogText;
static dispatch_queue_t gLogQueue;
static NSFileHandle *gLogHandle;

static NSString *DLLogFilePath(void) {
    NSString *docs = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    return [docs stringByAppendingPathComponent:@"DouyinLiveGiftLog.txt"];
}

// v0.1.3: persistent append logging. The previous design kept the log only in
// memory and rewrote the whole file per line, so a crash + relaunch wiped the
// crashed session's log. Now the file survives across launches: at startup we
// load its tail back, rewrite it once (bounded), then append each line
// synchronously so the last line before a crash is on disk.
void DLLogAlways(NSString *format, ...) {
    va_list args;
    va_start(args, format);
    NSString *msg = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
    static NSDateFormatter *fmt;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        fmt = [[NSDateFormatter alloc] init];
        fmt.dateFormat = @"HH:mm:ss";
        gLogQueue = dispatch_queue_create("com.sahil.douyinlivegift.log", DISPATCH_QUEUE_SERIAL);
        NSString *path = DLLogFilePath();
        NSString *existing = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
        gLogText = [NSMutableString string];
        if (existing.length) {
            if (existing.length > 60000) existing = [existing substringFromIndex:existing.length - 60000];
            [gLogText appendString:existing];
            if (![existing hasSuffix:@"\n"]) [gLogText appendString:@"\n"];
        }
        [gLogText writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
        gLogHandle = [NSFileHandle fileHandleForWritingAtPath:path];
        [gLogHandle seekToEndOfFile];
    });
    NSString *line = [NSString stringWithFormat:@"[%@] %@\n", [fmt stringFromDate:[NSDate date]], msg];
    dispatch_sync(gLogQueue, ^{
        [gLogText appendString:line];
        if (gLogText.length > 60000) {
            [gLogText deleteCharactersInRange:NSMakeRange(0, gLogText.length - 60000)];
        }
        @try {
            [gLogHandle writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
            [gLogHandle synchronizeFile];
        } @catch (id e) {}
    });
}

NSString *DLLogText(void) {
    if (!gLogText) return @"";
    __block NSString *copy = nil;
    dispatch_sync(gLogQueue, ^{ copy = [gLogText copy]; });
    return copy ?: @"";
}

void DLLogClear(void) {
    dispatch_sync(gLogQueue, ^{
        [gLogText setString:@""];
        @try {
            [gLogHandle truncateFileAtOffset:0];
            [gLogHandle synchronizeFile];
        } @catch (id e) {}
    });
}

@implementation DLDiag
+ (void)recordSettingsProbe:(NSString *)text {
    // DLEntry already logs the schema via DLLogAlways; keep this silent to avoid duplicates.
}
@end

#pragma mark - DLSettings

static NSString * const kEnabled = @"DLG.enabled";
static NSString * const kBalance = @"DLG.balance";
static NSString * const kConfiguredBalance = @"DLG.configuredBalance";
static NSString * const kWealthLevel = @"DLG.wealthLevel";
static NSString * const kRankSync = @"DLG.rankSync";
static NSString * const kBanner = @"DLG.banner";
static NSString * const kSessionContribution = @"DLG.sessionContribution";
static NSString * const kCaptured = @"DLG.capturedGifts";

@implementation DLSettings
+ (NSUserDefaults *)defaults { return [NSUserDefaults standardUserDefaults]; }
+ (BOOL)enabled { return [[self defaults] boolForKey:kEnabled]; }
+ (void)setEnabled:(BOOL)v { [[self defaults] setBool:v forKey:kEnabled]; }
+ (long long)balance {
    NSUserDefaults *d = [self defaults];
    if ([d objectForKey:kBalance] == nil) return 9999999LL;
    return [d integerForKey:kBalance];
}
+ (void)setBalance:(long long)v { [[self defaults] setInteger:(NSInteger)v forKey:kBalance]; }
+ (long long)configuredBalance {
    NSUserDefaults *d = [self defaults];
    if ([d objectForKey:kConfiguredBalance] == nil) return 9999999LL;
    return [d integerForKey:kConfiguredBalance];
}
+ (void)setConfiguredBalance:(long long)v { [[self defaults] setInteger:(NSInteger)v forKey:kConfiguredBalance]; }
+ (NSInteger)wealthLevel {
    NSUserDefaults *d = [self defaults];
    if ([d objectForKey:kWealthLevel] == nil) return 75;
    return [d integerForKey:kWealthLevel];
}
+ (void)setWealthLevel:(NSInteger)v { [[self defaults] setInteger:v forKey:kWealthLevel]; }
+ (BOOL)rankSync {
    NSUserDefaults *d = [self defaults];
    if ([d objectForKey:kRankSync] == nil) return YES;
    return [d boolForKey:kRankSync];
}
+ (void)setRankSync:(BOOL)v { [[self defaults] setBool:v forKey:kRankSync]; }
+ (BOOL)bannerEnabled {
    NSUserDefaults *d = [self defaults];
    if ([d objectForKey:kBanner] == nil) return YES;
    return [d boolForKey:kBanner];
}
+ (void)setBannerEnabled:(BOOL)v { [[self defaults] setBool:v forKey:kBanner]; }
+ (long long)sessionContribution { return [[self defaults] integerForKey:kSessionContribution]; }
+ (void)setSessionContribution:(long long)v { [[self defaults] setInteger:(NSInteger)v forKey:kSessionContribution]; }
+ (NSArray<NSDictionary *> *)capturedGifts { return [[self defaults] arrayForKey:kCaptured] ?: @[]; }
+ (void)setCapturedGifts:(NSArray<NSDictionary *> *)v { [[self defaults] setObject:v ?: @[] forKey:kCaptured]; }
+ (void)resetSession {
    self.sessionContribution = 0;
    self.balance = self.configuredBalance;
}
@end

#pragma mark - Present settings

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

void DLPresentSettings(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *top = DLTopVC(DLKeyWindow().rootViewController);
        if (!top) { DLLogAlways(@"[ui] present settings: no top VC"); return; }
        DLSettingsViewController *settings = [[DLSettingsViewController alloc] init];
        if (top.navigationController) {
            [top.navigationController pushViewController:settings animated:YES];
        } else {
            UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:settings];
            [top presentViewController:nav animated:YES completion:nil];
        }
    });
}
