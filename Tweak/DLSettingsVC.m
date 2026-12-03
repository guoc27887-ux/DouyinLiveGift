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
    DLRowClearLog,
};

@interface DLSettingsViewController ()
@property (nonatomic, strong) UILabel *balanceLabel;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *levelBadgeLabel;
@end

@implementation DLSettingsViewController

- (instancetype)init {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        self.title = @"直播间本地刷礼物";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    if (!self.navigationItem.leftBarButtonItem && self.navigationController.viewControllers.count <= 1) {
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"关闭" style:UIBarButtonItemStylePlain target:self action:@selector(close)];
    }
    [self buildHeader];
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

#pragma mark - header card

- (void)buildHeader {
    CGFloat width = self.view.bounds.size.width;
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 218)];
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(16, 12, width - 32, 194)];
    card.layer.cornerRadius = 20;
    card.layer.masksToBounds = YES;
    CAGradientLayer *grad = [CAGradientLayer layer];
    grad.frame = card.bounds;
    grad.colors = @[(id)[UIColor colorWithRed:0.05 green:0.23 blue:0.20 alpha:1].CGColor,
                    (id)[UIColor colorWithRed:0.10 green:0.45 blue:0.33 alpha:1].CGColor];
    grad.startPoint = CGPointMake(0, 0);
    grad.endPoint = CGPointMake(1, 1);
    [card.layer addSublayer:grad];

    self.statusLabel = [[UILabel alloc] initWithFrame:CGRectMake(18, 14, 170, 24)];
    self.statusLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    self.statusLabel.textColor = [UIColor colorWithRed:0.55 green:0.95 blue:0.75 alpha:1];
    [card addSubview:self.statusLabel];

    self.levelBadgeLabel = [[UILabel alloc] initWithFrame:CGRectMake(width - 32 - 118, 12, 62, 26)];
    self.levelBadgeLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightBold];
    self.levelBadgeLabel.textAlignment = NSTextAlignmentCenter;
    self.levelBadgeLabel.textColor = [UIColor colorWithRed:0.25 green:0.18 blue:0.02 alpha:1];
    self.levelBadgeLabel.backgroundColor = [UIColor colorWithRed:0.98 green:0.80 blue:0.35 alpha:1];
    self.levelBadgeLabel.layer.cornerRadius = 13;
    self.levelBadgeLabel.layer.masksToBounds = YES;
    [card addSubview:self.levelBadgeLabel];

    UILabel *rankBadge = [[UILabel alloc] initWithFrame:CGRectMake(width - 32 - 50, 12, 44, 26)];
    rankBadge.text = @"榜一同步";
    rankBadge.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
    rankBadge.textAlignment = NSTextAlignmentCenter;
    rankBadge.textColor = [UIColor whiteColor];
    rankBadge.backgroundColor = [[UIColor whiteColor] colorWithAlphaComponent:0.22];
    rankBadge.layer.cornerRadius = 13;
    rankBadge.layer.masksToBounds = YES;
    rankBadge.tag = 9001;
    [card addSubview:rankBadge];

    UILabel *caption = [[UILabel alloc] initWithFrame:CGRectMake(18, 46, width - 68, 18)];
    caption.text = @"本地虚拟钻石余额（仅本机显示 · 零扣真钻）";
    caption.font = [UIFont systemFontOfSize:12];
    caption.textColor = [[UIColor whiteColor] colorWithAlphaComponent:0.75];
    [card addSubview:caption];

    self.balanceLabel = [[UILabel alloc] initWithFrame:CGRectMake(18, 66, width - 68, 52)];
    self.balanceLabel.font = [UIFont systemFontOfSize:42 weight:UIFontWeightBold];
    self.balanceLabel.textColor = [UIColor whiteColor];
    [card addSubview:self.balanceLabel];

    NSArray<NSString *> *titles = @[@"+100 万钻", @"设为 999 万", @"Lv.68", @"Lv.75"];
    CGFloat bw = (width - 32 - 36 - 3 * 10) / 4.0;
    for (NSInteger i = 0; i < 4; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.frame = CGRectMake(18 + i * (bw + 10), 132, bw, 42);
        [b setTitle:titles[i] forState:UIControlStateNormal];
        [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
        b.backgroundColor = (i == 3) ? [UIColor colorWithRed:0.98 green:0.80 blue:0.35 alpha:1] : [[UIColor whiteColor] colorWithAlphaComponent:0.16];
        if (i == 3) [b setTitleColor:[UIColor colorWithRed:0.25 green:0.18 blue:0.02 alpha:1] forState:UIControlStateNormal];
        b.layer.cornerRadius = 10;
        b.tag = 100 + i;
        [b addTarget:self action:@selector(headerButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
        [card addSubview:b];
    }

    [header addSubview:card];
    self.tableView.tableHeaderView = header;
}

- (void)refreshHeader {
    NSNumberFormatter *nf = [[NSNumberFormatter alloc] init];
    nf.numberStyle = NSNumberFormatterDecimalStyle;
    self.balanceLabel.text = [NSString stringWithFormat:@"%@ 钻", [nf stringFromNumber:@(DLSettings.balance)]];
    self.statusLabel.text = DLSettings.enabled ? @"● 已开启 · 零扣钻" : @"○ 已关闭";
    self.levelBadgeLabel.text = [NSString stringWithFormat:@"Lv.%ld", (long)DLSettings.wealthLevel];
    UIView *rankBadge = [self.tableView.tableHeaderView viewWithTag:9001];
    rankBadge.hidden = !DLSettings.rankSync;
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
    switch (section) {
        case 0: return 5;
        case 1: return 2;
        default: return 2;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"神豪体验配置";
        case 1: return @"本场状态";
        default: return @"诊断日志";
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 0) return @"开启后在抖音原生礼物面板点任意礼物即在本机播放官方全屏特效，绝不扣除真实钻石；需真实送礼时关闭总开关即可。";
    if (section == 1) return @"重置后将清空当前直播间累计本地贡献，并把虚拟余额恢复为设定值。";
    return nil;
}

- (DLRow)rowForIndexPath:(NSIndexPath *)ip {
    if (ip.section == 0) return (DLRow)ip.row;
    if (ip.section == 1) return ip.row == 0 ? DLRowCaptured : DLRowReset;
    return ip.row == 0 ? DLRowLog : DLRowClearLog;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *reuse = @"cell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:reuse];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:reuse];
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.accessoryView = nil;
    cell.detailTextLabel.text = nil;
    cell.textLabel.textColor = [UIColor labelColor];
    DLRow row = [self rowForIndexPath:indexPath];
    switch (row) {
        case DLRowEnabled: {
            cell.textLabel.text = @"开启本地刷礼物";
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
            NSNumberFormatter *nf = [[NSNumberFormatter alloc] init];
            nf.numberStyle = NSNumberFormatterDecimalStyle;
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ 钻", [nf stringFromNumber:@(DLSettings.balance)]];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            break;
        }
        case DLRowWealthLevel: {
            cell.textLabel.text = @"公屏财富等级徽章";
            cell.detailTextLabel.text = [NSString stringWithFormat:@"Lv.%ld", (long)DLSettings.wealthLevel];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            break;
        }
        case DLRowRankSync: {
            cell.textLabel.text = @"同步上「在线观众榜」";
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
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%lu 个", (unsigned long)DLSettings.capturedGifts.count];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            break;
        }
        case DLRowReset: {
            cell.textLabel.text = @"重置本场贡献与余额";
            cell.textLabel.textColor = [UIColor systemRedColor];
            break;
        }
        case DLRowLog: {
            cell.textLabel.text = @"查看诊断日志";
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            break;
        }
        case DLRowClearLog: {
            cell.textLabel.text = @"清空诊断日志";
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
    UITextView *tv = [[UITextView alloc] initWithFrame:vc.view.bounds];
    tv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    tv.editable = NO;
    tv.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular];
    tv.text = DLLogText().length ? DLLogText() : @"（暂无日志）";
    [vc.view addSubview:tv];
    vc.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"复制" style:UIBarButtonItemStylePlain target:self action:@selector(copyLog)];
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)copyLog {
    [UIPasteboard generalPasteboard].string = DLLogText();
}

@end
