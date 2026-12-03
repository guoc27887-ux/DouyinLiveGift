#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

#ifdef __cplusplus
extern "C" {
#endif
/// Timestamped diagnostics log -> Documents/DouyinLiveGiftLog.txt (+ pasteboard on demand).
void DLLogAlways(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
NSString *DLLogText(void);
void DLLogClear(void);
/// Present the settings page from wherever we are (settings item tap).
void DLPresentSettings(void);
#ifdef __cplusplus
}
#endif

@interface DLDiag : NSObject
+ (void)recordSettingsProbe:(NSString *)text;
@end

/// Settings + local state (NSUserDefaults).
@interface DLSettings : NSObject
@property (class, nonatomic) BOOL enabled;                 // 总开关
@property (class, nonatomic) long long balance;            // 当前虚拟钻余额
@property (class, nonatomic) long long configuredBalance;  // 设定值（重置恢复用）
@property (class, nonatomic) NSInteger wealthLevel;        // 财富等级 1-75
@property (class, nonatomic) BOOL rankSync;                // 观众榜同步
@property (class, nonatomic) BOOL bannerEnabled;           // 进场横幅与大礼播报
@property (class, nonatomic) long long sessionContribution; // 本场累计贡献
@property (class, nonatomic, copy) NSArray<NSDictionary *> *capturedGifts; // 捕获库
+ (void)resetSession;
@end

NS_ASSUME_NONNULL_END
