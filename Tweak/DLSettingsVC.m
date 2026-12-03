#import "DLSettingsVC.h"
#import "DLCommon.h"
#import <QuartzCore/QuartzCore.h>

typedef NS_ENUM(NSInteger, DLRow) {
    DLRowEnabled = 0,
    DLRowBalance,
    DLRowWealthLevel,
    DLRowRankSync,
    DLRowBanner,
    DLRowCaptured,
    DLRowReset,
    DLRowLog,
    DLRowExportLog,
    DLRowClearLog,
};

#pragma mark - header card (self-laying-out)

@interface DLHeaderCardView : UIView
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *levelBadgeLabel;
@property (nonatomic, strong) UILabel *rankBadge;
@property (nonatomic, strong) UILabel *captionLabel;
@property (nonatomic, strong) UILabel *balanceLabel;
@property (nonatomic, strong) NSArray<UIButton *> *buttons;
@property (nonatomic, weak) id target;
@end

@implementation DLHeaderCardView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.layer.cornerRadius = 20;
    self.layer.masksToBounds = YES;
    CAGradientLayer *grad = [CAGradientLayer layer];
    grad.colors = @[(id)[UIColor colorWithRed:0.04 green:0.22 blue:0.19 alpha:1].CGColor,
                    (id)[UIColor colorWithRed:0.09 green:0.46 blue:0.33 alpha:1].CGColor];
    grad.startPoint = CGPointMake(0, 0);
    grad.endPoint = CGPointMake(1, 1);
    grad.name = @"grad";
    [self.layer addSublayer:grad];

    self.statusLabel = [self labelWithFont:[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold]
                                     color:[UIColor colorWithRed:0.55 green:0.95 blue:0.75 alpha:1]];
    self.levelBadgeLabel = [self labelWithFont:[UIFont systemFontOfSize:13 weight:UIFontWeightBold]
                                         color:[UIColor colorWithRed:0.25 green:0.18 blue:0.02 alpha:1]];
    self.levelBadgeLabel.textAlignment = NSTextAlignmentCenter;
    self.levelBadgeLabel.backgroundColor = [UIColor colorWithRed:0.98 green:0.80 blue:0.35 alpha:1];
    self.levelBadgeLabel.layer.cornerRadius = 13;
    self.levelBadgeLabel.layer.masksToBounds = YES;
    self.rankBadge = [self labelWithFont:[UIFont systemFontOfSize:11 weight:UIFontWeightMedium] color:[UIColor whiteColor]];
    self.rankBadge.text = @"榜一同步";
    self.rankBadge.textAlignment = NSTextAlignmentCenter;
    self.rankBadge.backgroundColor = [[UIColor whiteColor] colorWithAlphaComponent:0.22];
    self.rankBadge.layer.cornerRadius = 13;
    self.rankBadge.layer.masksToBounds = YES;
    self.captionLabel = [self labelWithFont:[UIFont systemFontOfSize:12]
                                      color:[[UIColor whiteColor] colorWithAlphaComponent:0.75]];
    self.captionLabel.text = @"本地虚拟钻石余额（仅本机显示 · 零扣真钻）";
    self.balanceLabel = [self labelWithFont:[UIFont systemFontOfSize:40 weight:UIFontWeightBold] color:[UIColor whiteColor]];

    NSArray<NSString *> *titles = @[@"+100 万钻", @"设为 999 万", @"Lv.68", @"Lv.75"];
    NSMutableArray *btns = [NSMutableArray array];
    for (NSInteger i = 0; i < 4; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        [b setTitle:titles[i] forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
        b.layer.cornerRadius = 10;
        b.tag = 100 + i;
        if (i == 3) {
            b.backgroundColor = [UIColor colorWithRed:0.98 green:0.80 blue:0.35 alpha:1];
            [b setTitleColor:[UIColor colorWithRed:0.25 green:0.18 blue:0.02 alpha:1] forState:UIControlStateNormal];
        } else {
            b.backgroundColor = [[UIColor whiteColor] colorWithAlphaComponent:0.16];
            [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        }
        [self addSubview:b];
        [btns addObject:b];
    }
    self.buttons = btns;
    return self;
}

- (UILabel *)labelWithFont:(UIFont *)font color:(UIColor *)color {
    UILabel *l = [[UILabel alloc] init];
    l.font = font;
    l.textColor = color;
    [self addSubview:l];
    return l;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    for (CALayer *layer in self.layer.sublayers) {
        if ([layer.name isEqualToString:@"grad"]) layer.frame = self.bounds;
    }
    self.statusLabel.frame = CGRectMake(18, 14, 180, 24);
    self.rankBadge.frame = CGRectMake(w - 18 - 64, 12, 64, 26);
    self.levelBadgeLabel.frame = CGRectMake(w - 18 - 64 - 8 - 62, 12, 62, 26);
    self.captionLabel.frame = CGRectMake(18, 48, w - 36, 18);
    self.balanceLabel.frame = CGRectMake(18, 68, w - 36, 50);
    CGFloat bw = (w - 36 - 3 * 10) / 4.0;
    for (NSInteger i = 0; i < (NSInteger)self.buttons.count; i++) {
        self.buttons[i].frame = CGRectMake(18 + i * (bw + 10), 134, bw, 42);
    }
}

@end

#pragma mark - row icons

static UIImage *DLRowIcon(NSString *symbol, UIColor *bg) {
    static NSMutableDictionary<NSString *, UIImage *> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSMutableDictionary dictionary]; });
    NSString *key = [NSString stringWithFormat:@"%@/%@", symbol, bg.description];
    if (cache[key]) return cache[key];
    CGSize size = CGSizeMake(30, 30);
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size];
    UIImage *img = [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, 30, 30) cornerRadius:7];
        [bg setFill];
        [path fill];
        UIImage *glyph = [UIImage systemImageNamed:symbol] ?: [UIImage systemImageNamed:@"circle.fill"];
        if (glyph) {
            UIImage *white = [glyph imageWithTintColor:[UIColor whiteColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
            CGSize gs = CGSizeMake(17, 17);
            [white drawInRect:CGRectMake((30 - gs.width) / 2, (30 - gs.height) / 2, gs.width, gs.height)];
        }
    }];
    cache[key] = img;
    return img;
}

#pragma mark - view controller

@interface DLSettingsViewController ()
@property (nonatomic, strong) UIView *headerContainer;
@property (nonatomic, strong) DLHeaderCardView *card;
@property (nonatomic) CGFloat lastHeaderWidth;
@end

@implementation DLSettingsViewController

- (instancetype)init {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) self.title = @"直播间本地刷礼物";
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];
    if (self.navigationController.viewControllers.count <= 1) {
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"关闭" style:UIBarButtonItemStylePlain target:self action:@selector(close)];
    }
    self.headerContainer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 218)];
    self.card = [[DLHeaderCardView alloc] initWithFrame:CGRectZero];
    [self.headerContainer addSubview:self.card];
    for (UIButton *b in self.card.buttons) {
        [b addTarget:self action:@selector(headerButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
    }
    self.tableView.tableHeaderView = self.headerContainer;
    [self refreshHeader];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = self.tableView.bounds.size.width;
    if (w > 0 && fabs(w - self.lastHeaderWidth) > 0.5) {
        self.lastHeaderWidth = w;
        self.headerContainer.frame = CGRectMake(0, 0, w, 218);
        self.card.frame = CGRectMake(16, 12, w - 32, 194);
        self.tableView.tableHeaderView = self.headerContainer;
    }
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshHeader];
    [self.tableView reloadData];
}

- (void)close {
    if (self.navigationController.viewControllers.count > 1) {
        [self.navigationController popViewControllerAnimated:YES];
    } else {
        [self dismissViewControllerAnimated:YES completion:nil];
    }
}

- (void)refreshHeader {
    NSNumberFormatter *nf = [[NSNumberFormatter alloc] init];
    nf.numberStyle = NSNumberFormatterDecimalStyle;
    self.card.balanceLabel.text = [NSString stringWithFormat:@"%@ 钻", [nf stringFromNumber:@(DLSettings.balance)]];
    self.card.statusLabel.text = DLSettings.enabled ? @"● 已开启 · 零扣钻" : @"○ 已关闭";
    self.card.levelBadgeLabel.text = [NSString stringWithFormat:@"Lv.%ld", (long)DLSettings.wealthLevel];
    self.card.rankBadge.hidden = !DLSettings.rankSync;
    [self.card setNeedsLayout];
}

- (void)headerButtonTapped:(UIButton *)sender {
    switch (sender.tag - 100) {
        case 0: DLSettings.balance += 1000000LL; break;
        case 1: DLSettings.balance = 9990000LL; DLSettings.configuredBalance = 9990000LL; break;
        case 2: DLSettings.wealthLevel = 68; break;
        case 3: DLSettings.wealthLevel = 75; break;
    }
    [self refreshHeader];
    [self.tableView reloadData];
}

#pragma mark - table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) { case 0: return 5; case 1: return 2; default: return 3; }
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) { case 0: return @"神豪体验配置"; case 1: return @"本场状态"; default: return @"诊断日志"; }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 0) return @"开启后在抖音原生礼物面板点任意礼物即在本机播放官方全屏特效，绝不扣除真实钻石；需真实送礼时关闭总开关即可。";
    if (section == 1) return @"重置后将清空当前直播间累计本地贡献，并把虚拟余额恢复为设定值。";
    return nil;
}

- (DLRow)rowForIndexPath:(NSIndexPath *)ip {
    if (ip.section == 0) return (DLRow)ip.row;
    if (ip.section == 1) return ip.row == 0 ? DLRowCaptured : DLRowReset;
    if (ip.row == 0) return DLRowLog;
    return ip.row == 1 ? DLRowExportLog : DLRowClearLog;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *reuse = @"cell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:reuse];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:reuse];
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.accessoryView = nil;
    cell.detailTextLabel.text = nil;
    cell.imageView.image = nil;
    cell.textLabel.textColor = [UIColor labelColor];
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    DLRow row = [self rowForIndexPath:indexPath];
    switch (row) {
        case DLRowEnabled: {
            cell.textLabel.text = @"开启本地刷礼物";
            cell.imageView.image = DLRowIcon(@"gift.fill", [UIColor systemGreenColor]);
            UISwitch *sw = [[UISwitch alloc] init];
            sw.on = DLSettings.enabled;
            sw.tag = DLRowEnabled;
            [sw addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            break;
        }
        case DLRowBalance: {
            cell.textLabel.text = @"自定义本地钻石数";
            cell.imageView.image = DLRowIcon(@"diamond.fill", [UIColor systemBlueColor]);
            NSNumberFormatter *nf = [[NSNumberFormatter alloc] init];
            nf.numberStyle = NSNumberFormatterDecimalStyle;
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ 钻", [nf stringFromNumber:@(DLSettings.balance)]];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            break;
        }
        case DLRowWealthLevel: {
            cell.textLabel.text = @"公屏财富等级徽章";
            cell.imageView.image = DLRowIcon(@"crown.fill", [UIColor systemOrangeColor]);
            cell.detailTextLabel.text = [NSString stringWithFormat:@"Lv.%ld", (long)DLSettings.wealthLevel];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            break;
        }
        case DLRowRankSync: {
            cell.textLabel.text = @"同步上「在线观众榜」";
            cell.imageView.image = DLRowIcon(@"chart.bar.fill", [UIColor systemPurpleColor]);
            UISwitch *sw = [[UISwitch alloc] init];
            sw.on = DLSettings.rankSync;
            sw.tag = DLRowRankSync;
            [sw addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            break;
        }
        case DLRowBanner: {
            cell.textLabel.text = @"神豪进场横幅与大礼播报";
            cell.imageView.image = DLRowIcon(@"megaphone.fill", [UIColor systemPinkColor]);
            UISwitch *sw = [[UISwitch alloc] init];
            sw.on = DLSettings.bannerEnabled;
            sw.tag = DLRowBanner;
            [sw addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            break;
        }
        case DLRowCaptured: {
            cell.textLabel.text = @"神秘 / 稀有礼物捕获库";
            cell.imageView.image = DLRowIcon(@"sparkles", [UIColor systemTealColor]);
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%lu 个", (unsigned long)DLSettings.capturedGifts.count];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            break;
        }
        case DLRowReset: {
            cell.textLabel.text = @"重置本场贡献与余额";
            cell.imageView.image = DLRowIcon(@"arrow.counterclockwise", [UIColor systemRedColor]);
            cell.textLabel.textColor = [UIColor systemRedColor];
            break;
        }
        case DLRowLog: {
            cell.textLabel.text = @"查看诊断日志";
            cell.imageView.image = DLRowIcon(@"doc.text.fill", [UIColor systemIndigoColor]);
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            break;
        }
        case DLRowExportLog: {
            cell.textLabel.text = @"导出诊断日志";
            cell.imageView.image = DLRowIcon(@"square.and.arrow.up.fill", [UIColor systemBlueColor]);
            break;
        }
        case DLRowClearLog: {
            cell.textLabel.text = @"清空诊断日志";
            cell.imageView.image = DLRowIcon(@"trash.fill", [UIColor systemGrayColor]);
            break;
        }
    }
    return cell;
}

- (void)switchChanged:(UISwitch *)sender {
    switch (sender.tag) {
        case DLRowEnabled: DLSettings.enabled = sender.on; [self refreshHeader]; break;
        case DLRowRankSync: DLSettings.rankSync = sender.on; [self refreshHeader]; break;
        case DLRowBanner: DLSettings.bannerEnabled = sender.on; break;
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    DLRow row = [self rowForIndexPath:indexPath];
    switch (row) {
        case DLRowBalance: [self promptNumberWithTitle:@"自定义本地钻石数" message:@"输入任意虚拟钻石余额" current:DLSettings.balance apply:^(long long v) {
            DLSettings.balance = v; DLSettings.configuredBalance = v;
        }]; break;
        case DLRowWealthLevel: [self promptNumberWithTitle:@"公屏财富等级徽章" message:@"仅修改本机自己的等级（1 ~ 75）" current:DLSettings.wealthLevel apply:^(long long v) {
            DLSettings.wealthLevel = MAX(1, MIN(75, v));
        }]; break;
        case DLRowCaptured: [self showCaptured]; break;
        case DLRowReset: {
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"重置本场贡献与余额" message:@"将清空当前累计本地贡献，并把虚拟余额恢复为设定值。" preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
            [alert addAction:[UIAlertAction actionWithTitle:@"重置" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
                [DLSettings resetSession];
                [self refreshHeader];
                [self.tableView reloadData];
            }]];
            [self presentViewController:alert animated:YES completion:nil];
            break;
        }
        case DLRowLog: [self showLog]; break;
        case DLRowExportLog: [self exportLog]; break;
        case DLRowClearLog: DLLogClear(); break;
        default: break;
    }
}

- (void)promptNumberWithTitle:(NSString *)title message:(NSString *)message current:(long long)current apply:(void (^)(long long))apply {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.keyboardType = UIKeyboardTypeNumberPad;
        tf.text = [NSString stringWithFormat:@"%lld", current];
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"确定" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        long long v = alert.textFields.firstObject.text.longLongValue;
        if (v < 0) v = 0;
        apply(v);
        [self refreshHeader];
        [self.tableView reloadData];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)showCaptured {
    NSArray<NSDictionary *> *gifts = DLSettings.capturedGifts;
    NSString *msg = gifts.count == 0 ? @"还没有捕获到稀有礼物。在直播间里见过御龙 / 神秘 / 皮肤礼物后会自动收进来。" :
        [[gifts valueForKey:@"name"] componentsJoinedByString:@"\n"];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"稀有礼物捕获库" message:msg preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)showLog {
    UIViewController *vc = [[UIViewController alloc] init];
    vc.title = @"诊断日志";
    vc.view.backgroundColor = [UIColor systemBackgroundColor];
    UITextView *tv = [[UITextView alloc] initWithFrame:vc.view.bounds];
    tv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    tv.editable = NO;
    tv.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular];
    tv.text = DLLogText().length ? DLLogText() : @"（暂无日志）";
    [vc.view addSubview:tv];
    UIBarButtonItem *copyItem = [[UIBarButtonItem alloc] initWithTitle:@"复制" style:UIBarButtonItemStylePlain target:self action:@selector(copyLog)];
    UIBarButtonItem *exportItem = [[UIBarButtonItem alloc] initWithTitle:@"导出" style:UIBarButtonItemStylePlain target:self action:@selector(exportLog)];
    vc.navigationItem.rightBarButtonItems = @[exportItem, copyItem];
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)copyLog {
    [UIPasteboard generalPasteboard].string = DLLogText();
}

// v0.2.0: share the log file itself via the system share sheet, so the user
// can send the whole .txt out in one tap instead of copy-pasting in chunks.
- (void)exportLog {
    NSString *docs = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
    NSString *path = [docs stringByAppendingPathComponent:@"DouyinLiveGiftLog.txt"];
    if (![[NSFileManager defaultManager] fileExistsAtPath:path]) {
        [DLLogText() writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    }
    if (![[NSFileManager defaultManager] fileExistsAtPath:path]) return;
    NSURL *url = [NSURL fileURLWithPath:path];
    UIActivityViewController *avc = [[UIActivityViewController alloc] initWithActivityItems:@[url] applicationActivities:nil];
    UIViewController *top = self.navigationController.topViewController ?: self;
    avc.popoverPresentationController.sourceView = top.view;
    avc.popoverPresentationController.sourceRect = CGRectMake(top.view.bounds.size.width - 60, 60, 1, 1);
    [top presentViewController:avc animated:YES completion:nil];
}

@end
