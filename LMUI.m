// Dép Lào — © 2026 Châu Phong — MIT License
//
// Dashboard UI: dark glass cards over a gradient, plus detail pages.

#import "LMCore.h"
#import <AVFoundation/AVFoundation.h>
#import <MapKit/MapKit.h>

#pragma mark - Small building blocks

@interface LMGradientView : UIView
@property (nonatomic, readonly) CAGradientLayer *gradient;
@end
@implementation LMGradientView
+ (Class)layerClass { return [CAGradientLayer class]; }
- (CAGradientLayer *)gradient { return (CAGradientLayer *)self.layer; }
@end

static LMGradientView *MakeBackground(void) {
    LMGradientView *bg = [LMGradientView new];
    bg.gradient.colors = @[ (id)[UIColor colorWithRed:0.04 green:0.06 blue:0.12 alpha:1].CGColor,
                            (id)[UIColor colorWithRed:0.10 green:0.07 blue:0.25 alpha:1].CGColor,
                            (id)[UIColor colorWithRed:0.03 green:0.10 blue:0.16 alpha:1].CGColor ];
    bg.gradient.startPoint = CGPointMake(0.1, 0.0);
    bg.gradient.endPoint = CGPointMake(0.9, 1.0);
    return bg;
}

static void PinEdges(UIView *v, UIView *to) {
    v.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [v.topAnchor constraintEqualToAnchor:to.topAnchor], [v.bottomAnchor constraintEqualToAnchor:to.bottomAnchor],
        [v.leadingAnchor constraintEqualToAnchor:to.leadingAnchor], [v.trailingAnchor constraintEqualToAnchor:to.trailingAnchor]]];
}

#pragma mark - Card

@interface LMCard : UIControl
@property (nonatomic, strong) UISwitch *toggle;
@property (nonatomic, copy) void (^onToggle)(BOOL on);
- (instancetype)initWithSymbol:(NSString *)symbol c1:(UIColor *)c1 c2:(UIColor *)c2
                         title:(NSString *)title subtitle:(NSString *)subtitle
                        toggle:(BOOL)hasToggle chevron:(BOOL)hasChevron;
@end

@implementation LMCard

- (instancetype)initWithSymbol:(NSString *)symbol c1:(UIColor *)c1 c2:(UIColor *)c2
                         title:(NSString *)title subtitle:(NSString *)subtitle
                        toggle:(BOOL)hasToggle chevron:(BOOL)hasChevron {
    self = [super initWithFrame:CGRectZero];
    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.layer.cornerRadius = 22;
    self.clipsToBounds = YES;
    self.layer.borderWidth = 1;
    self.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.12].CGColor;

    UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:
                                [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark]];
    blur.userInteractionEnabled = NO;
    [self addSubview:blur];
    PinEdges(blur, self);

    LMGradientView *icon = [LMGradientView new];
    icon.userInteractionEnabled = NO;
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    icon.gradient.colors = @[ (id)c1.CGColor, (id)c2.CGColor ];
    icon.gradient.startPoint = CGPointMake(0, 0);
    icon.gradient.endPoint = CGPointMake(1, 1);
    icon.layer.cornerRadius = 15;
    icon.clipsToBounds = YES;
    [self addSubview:icon];

    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightSemibold];
    UIImageView *iv = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol withConfiguration:cfg]];
    iv.tintColor = UIColor.whiteColor;
    iv.contentMode = UIViewContentModeCenter;
    [icon addSubview:iv];
    PinEdges(iv, icon);

    UILabel *t = [UILabel new];
    t.text = title;
    t.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    t.textColor = UIColor.whiteColor;
    UILabel *s = [UILabel new];
    s.text = subtitle;
    s.font = [UIFont systemFontOfSize:13];
    s.textColor = [UIColor colorWithWhite:1 alpha:0.6];
    s.numberOfLines = 2;
    UIStackView *texts = [[UIStackView alloc] initWithArrangedSubviews:@[t, s]];
    texts.axis = UILayoutConstraintAxisVertical;
    texts.spacing = 3;
    texts.userInteractionEnabled = NO;
    texts.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:texts];

    UIStackView *trailing = [UIStackView new];
    trailing.axis = UILayoutConstraintAxisHorizontal;
    trailing.spacing = 10;
    trailing.alignment = UIStackViewAlignmentCenter;
    trailing.translatesAutoresizingMaskIntoConstraints = NO;
    if (hasToggle) {
        _toggle = [UISwitch new];
        _toggle.onTintColor = LMAccent();
        [_toggle addTarget:self action:@selector(toggled) forControlEvents:UIControlEventValueChanged];
        [trailing addArrangedSubview:_toggle];
    }
    if (hasChevron) {
        UIImageView *ch = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right"]];
        ch.tintColor = [UIColor colorWithWhite:1 alpha:0.4];
        [trailing addArrangedSubview:ch];
    }
    [self addSubview:trailing];

    [NSLayoutConstraint activateConstraints:@[
        [icon.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:16],
        [icon.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [icon.widthAnchor constraintEqualToConstant:48], [icon.heightAnchor constraintEqualToConstant:48],
        [texts.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:14],
        [texts.trailingAnchor constraintEqualToAnchor:trailing.leadingAnchor constant:-10],
        [texts.topAnchor constraintEqualToAnchor:self.topAnchor constant:16],
        [texts.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-16],
        [trailing.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-16],
        [trailing.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [self.heightAnchor constraintGreaterThanOrEqualToConstant:80],
    ]];
    [trailing setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    return self;
}

- (void)toggled { if (self.onToggle) self.onToggle(self.toggle.isOn); }
- (void)setHighlighted:(BOOL)h { [super setHighlighted:h]; self.alpha = h ? 0.7 : 1.0; }
@end

#pragma mark - Dark table styling (detail pages)

static void StyleCell(UITableViewCell *c) {
    c.backgroundColor = [UIColor colorWithWhite:1 alpha:0.08];
    c.textLabel.textColor = UIColor.whiteColor;
    c.detailTextLabel.textColor = [UIColor colorWithWhite:1 alpha:0.6];
    c.tintColor = LMAccent2();
}

#pragma mark - Recordings page

@interface LMRecordingsVC : UITableViewController
@end

@implementation LMRecordingsVC {
    NSArray<NSURL *> *_files;
    AVAudioPlayer *_player;
    NSURL *_playing;
}

- (instancetype)init { return [super initWithStyle:UITableViewStyleInsetGrouped]; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = LMT(@"Ghi âm cuộc gọi", @"Call Recording");
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    LMGradientView *bg = MakeBackground();
    self.tableView.backgroundView = bg;
    self.tableView.backgroundColor = UIColor.clearColor;
    self.tableView.separatorColor = [UIColor colorWithWhite:1 alpha:0.1];
    self.tableView.allowsMultipleSelectionDuringEditing = YES;
    [self reload];
    [self updateBars];
}

- (void)viewWillDisappear:(BOOL)animated { [super viewWillDisappear:animated]; [_player stop]; [self.navigationController setToolbarHidden:YES animated:NO]; }

- (BOOL)tableView:(UITableView *)tv canEditRowAtIndexPath:(NSIndexPath *)ip { return ip.section == 1 && _files.count > 0; }

- (NSUInteger)selectedCount { return self.tableView.indexPathsForSelectedRows.count; }

- (void)updateBars {
    BOOL ed = self.tableView.isEditing;
    if (ed) {
        BOOL all = _files.count > 0 && [self selectedCount] == _files.count;
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
            initWithTitle:all ? LMT(@"Bỏ chọn tất cả", @"Select none") : LMT(@"Chọn tất cả", @"Select all")
            style:UIBarButtonItemStylePlain target:self action:@selector(toggleAll)];
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
            initWithTitle:LMT(@"Xong", @"Done") style:UIBarButtonItemStyleDone target:self action:@selector(toggleEdit)];
        NSUInteger n = [self selectedCount];
        UIBarButtonItem *del = [[UIBarButtonItem alloc]
            initWithTitle:n ? [NSString stringWithFormat:LMT(@"Xóa (%lu)", @"Delete (%lu)"), (unsigned long)n] : LMT(@"Xóa", @"Delete")
            style:UIBarButtonItemStylePlain target:self action:@selector(deleteSelected)];
        del.tintColor = UIColor.systemRedColor;
        del.enabled = n > 0;
        UIBarButtonItem *flex = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
        UIBarButtonItem *share = [[UIBarButtonItem alloc]
            initWithTitle:LMT(@"Chia sẻ", @"Share") style:UIBarButtonItemStylePlain target:self action:@selector(shareSelected)];
        share.enabled = n > 0;
        self.toolbarItems = @[share, flex, del];
        [self.navigationController setToolbarHidden:NO animated:YES];
    } else {
        self.navigationItem.leftBarButtonItem = nil;
        self.navigationItem.rightBarButtonItem = _files.count
            ? [[UIBarButtonItem alloc] initWithTitle:LMT(@"Chọn", @"Select") style:UIBarButtonItemStylePlain target:self action:@selector(toggleEdit)]
            : nil;
        [self.navigationController setToolbarHidden:YES animated:YES];
    }
}

- (void)toggleEdit {
    [_player stop]; _player = nil; _playing = nil;
    [self.tableView setEditing:!self.tableView.isEditing animated:YES];
    [self.tableView reloadData];
    [self updateBars];
}

- (void)toggleAll {
    NSInteger n = (NSInteger)_files.count;
    if ([self selectedCount] == (NSUInteger)n) {
        for (NSInteger i = 0; i < n; i++) [self.tableView deselectRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:1] animated:NO];
    } else {
        for (NSInteger i = 0; i < n; i++) [self.tableView selectRowAtIndexPath:[NSIndexPath indexPathForRow:i inSection:1] animated:NO scrollPosition:UITableViewScrollPositionNone];
    }
    [self updateBars];
}

- (NSArray<NSURL *> *)selectedFiles {
    NSMutableArray *a = [NSMutableArray array];
    for (NSIndexPath *ip in self.tableView.indexPathsForSelectedRows) if (ip.section == 1 && (NSUInteger)ip.row < _files.count) [a addObject:_files[ip.row]];
    return a;
}

- (void)shareSelected {
    NSArray *f = [self selectedFiles];
    if (!f.count) return;
    UIActivityViewController *vc = [[UIActivityViewController alloc] initWithActivityItems:f applicationActivities:nil];
    vc.popoverPresentationController.barButtonItem = self.toolbarItems.firstObject;
    [self presentViewController:vc animated:YES completion:nil];
}

- (void)deleteSelected {
    NSArray<NSURL *> *f = [self selectedFiles];
    if (!f.count) return;
    NSString *msg = [NSString stringWithFormat:LMT(@"Xóa %lu bản ghi đã chọn? Không thể hoàn tác.", @"Delete %lu selected recordings? This cannot be undone."), (unsigned long)f.count];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:LMT(@"Xóa bản ghi", @"Delete recordings") message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:LMT(@"Hủy", @"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:LMT(@"Xóa", @"Delete") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
        for (NSURL *u in f) [NSFileManager.defaultManager removeItemAtURL:u error:nil];
        [self reload];
        [self.tableView setEditing:NO animated:YES];
        [self updateBars];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)tableView:(UITableView *)tv didDeselectRowAtIndexPath:(NSIndexPath *)ip { if (tv.isEditing) [self updateBars]; }

- (void)reload {
    NSArray *items = [NSFileManager.defaultManager contentsOfDirectoryAtURL:LMCallRecDirectory()
                          includingPropertiesForKeys:@[NSURLFileSizeKey] options:NSDirectoryEnumerationSkipsHiddenFiles error:nil];
    items = [items filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"pathExtension == 'm4a'"]];
    _files = [items sortedArrayUsingComparator:^NSComparisonResult(NSURL *a, NSURL *b) {
        return [b.lastPathComponent compare:a.lastPathComponent];
    }];
    [self.tableView reloadData];
    [self updateBars];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return 2; }
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return s == 0 ? 2 : (NSInteger)MAX(_files.count, 1); }

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    return s == 0 ? LMT(@"Cài đặt", @"Settings") : LMT(@"Bản ghi", @"Recordings");
}

- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)s {
    if (s != 0) return nil;
    return LMT(@"Kênh trái là micro của bạn, kênh phải là giọng đối phương. Bản ghi chỉ lưu trên máy. Ở một số nơi bạn cần được đối phương đồng ý trước khi ghi âm.",
               @"Left channel is your mic, right channel is the other person. Recordings stay on this device. Some places require the other party's consent to record.");
}

- (void)tableView:(UITableView *)tv willDisplayHeaderView:(UIView *)v forSection:(NSInteger)s {
    if ([v isKindOfClass:[UITableViewHeaderFooterView class]]) ((UITableViewHeaderFooterView *)v).textLabel.textColor = [UIColor colorWithWhite:1 alpha:0.6];
}
- (void)tableView:(UITableView *)tv willDisplayFooterView:(UIView *)v forSection:(NSInteger)s {
    if ([v isKindOfClass:[UITableViewHeaderFooterView class]]) ((UITableViewHeaderFooterView *)v).textLabel.textColor = [UIColor colorWithWhite:1 alpha:0.5];
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    StyleCell(cell);
    if (ip.section == 0) {
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        UISwitch *sw = [UISwitch new];
        sw.onTintColor = LMAccent();
        if (ip.row == 0) {
            cell.textLabel.text = LMT(@"Tự động ghi âm cuộc gọi", @"Record calls automatically");
            sw.on = LMCallRecEnabled();
            [sw addTarget:self action:@selector(enabledChanged:) forControlEvents:UIControlEventValueChanged];
        } else {
            cell.textLabel.text = LMT(@"Chế độ tương thích (RemoteIO, thử nghiệm)", @"Compat mode (RemoteIO, experimental)");
            cell.textLabel.numberOfLines = 0;
            sw.on = LMCallRecAnyUnit();
            [sw addTarget:self action:@selector(anyChanged:) forControlEvents:UIControlEventValueChanged];
        }
        cell.accessoryView = sw;
        return cell;
    }
    if (_files.count == 0) {
        cell.textLabel.text = LMT(@"Chưa có bản ghi nào", @"No recordings yet");
        cell.textLabel.textColor = [UIColor colorWithWhite:1 alpha:0.5];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }
    NSURL *u = _files[ip.row];
    NSString *name = [[u.lastPathComponent stringByDeletingPathExtension] stringByReplacingOccurrencesOfString:@"Call_" withString:@""];
    NSDateFormatter *in = [NSDateFormatter new]; in.dateFormat = @"yyyyMMdd_HHmmss";
    NSDate *d = [in dateFromString:name];
    cell.textLabel.text = d ? [NSDateFormatter localizedStringFromDate:d dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterMediumStyle] : name;
    NSDictionary *v = [u resourceValuesForKeys:@[NSURLFileSizeKey] error:nil];
    cell.detailTextLabel.text = [NSByteCountFormatter stringFromByteCount:[v[NSURLFileSizeKey] longLongValue] countStyle:NSByteCountFormatterCountStyleFile];
    cell.imageView.image = [UIImage systemImageNamed:[_playing isEqual:u] ? @"stop.circle.fill" : @"play.circle.fill"];
    cell.imageView.tintColor = LMAccent2();

    UIButton *share = [UIButton buttonWithType:UIButtonTypeSystem];
    [share setImage:[UIImage systemImageNamed:@"square.and.arrow.up"] forState:UIControlStateNormal];
    share.tintColor = LMAccent2();
    share.frame = CGRectMake(0, 0, 44, 44);
    share.tag = ip.row;
    [share addTarget:self action:@selector(shareTapped:) forControlEvents:UIControlEventTouchUpInside];
    cell.accessoryView = tv.isEditing ? nil : share;
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    if (tv.isEditing) { [self updateBars]; return; }
    [tv deselectRowAtIndexPath:ip animated:YES];
    if (ip.section != 1 || _files.count == 0) return;
    NSURL *u = _files[ip.row];
    if ([_playing isEqual:u]) { [_player stop]; _player = nil; _playing = nil; }
    else { _player = [[AVAudioPlayer alloc] initWithContentsOfURL:u error:nil]; _playing = _player ? u : nil; [_player play]; }
    [tv reloadData];
}

- (void)shareTapped:(UIButton *)b {
    if (b.tag < 0 || (NSUInteger)b.tag >= _files.count) return;
    UIActivityViewController *vc = [[UIActivityViewController alloc] initWithActivityItems:@[_files[b.tag]] applicationActivities:nil];
    vc.popoverPresentationController.sourceView = b;
    [self presentViewController:vc animated:YES completion:nil];
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tv trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)ip {
    if (ip.section != 1 || _files.count == 0) return nil;
    NSURL *u = _files[ip.row];
    UIContextualAction *del = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive title:LMT(@"Xóa", @"Delete")
        handler:^(UIContextualAction *a, UIView *v, void (^done)(BOOL)) {
            if ([self->_playing isEqual:u]) { [self->_player stop]; self->_player = nil; self->_playing = nil; }
            [NSFileManager.defaultManager removeItemAtURL:u error:nil];
            [self reload];
            done(YES);
        }];
    UIContextualAction *share = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal title:LMT(@"Chia sẻ", @"Share")
        handler:^(UIContextualAction *a, UIView *v, void (^done)(BOOL)) {
            UIActivityViewController *vc = [[UIActivityViewController alloc] initWithActivityItems:@[u] applicationActivities:nil];
            vc.popoverPresentationController.sourceView = v;
            [self presentViewController:vc animated:YES completion:nil];
            done(YES);
        }];
    share.backgroundColor = LMAccent();
    return [UISwipeActionsConfiguration configurationWithActions:@[del, share]];
}

- (void)enabledChanged:(UISwitch *)s { LMCallRecSetEnabled(s.isOn); }
- (void)anyChanged:(UISwitch *)s {
    LMCallRecSetAnyUnit(s.isOn);
    UIAlertController *a = [UIAlertController alertControllerWithTitle:LMT(@"Cần khởi động lại", @"Restart required")
        message:LMT(@"Hãy thoát hẳn và mở lại Zalo để áp dụng.", @"Fully quit and reopen Zalo to apply.") preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

@end

#pragma mark - Auto reply page

@interface LMAutoReplyVC : UITableViewController <UITextFieldDelegate>
@end

@implementation LMAutoReplyVC

- (instancetype)init { return [super initWithStyle:UITableViewStyleInsetGrouped]; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = LMT(@"Trả lời tự động", @"Auto Reply");
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.tableView.backgroundView = MakeBackground();
    self.tableView.backgroundColor = UIColor.clearColor;
    self.tableView.separatorColor = [UIColor colorWithWhite:1 alpha:0.1];
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
}

// sections: 0 switches, 1 fixed reply + cool-down, 2 AI settings
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return 3; }
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return s == 0 ? 2 : (s == 1 ? 2 : 4); }

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    if (s == 1) return LMT(@"Nội dung trả lời cố định", @"Fixed reply");
    if (s == 2) return LMT(@"AI (tùy chọn)", @"AI (optional)");
    return nil;
}
- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)s {
    if (s == 0) return LMT(@"Chỉ trả lời chat 1-1, không trả lời nhóm. Mỗi người tối đa 1 tin trong khoảng chờ, tối đa 30 tin tự động mỗi giờ. Người nhận sẽ thấy tin do bạn gửi, hãy dùng có trách nhiệm.",
                           @"Private chats only, never groups. At most one reply per person per cool-down and 30 auto replies per hour. Recipients see these as your messages, so use it responsibly.");
    if (s == 2) return LMT(@"Dùng API tương thích OpenAI với khóa của bạn. Nội dung tin nhắn đến sẽ được gửi tới dịch vụ AI bạn chọn.",
                           @"Uses an OpenAI-compatible API with your own key. Incoming message text is sent to the AI service you choose.");
    return nil;
}
- (void)tableView:(UITableView *)tv willDisplayHeaderView:(UIView *)v forSection:(NSInteger)s {
    if ([v isKindOfClass:[UITableViewHeaderFooterView class]]) ((UITableViewHeaderFooterView *)v).textLabel.textColor = [UIColor colorWithWhite:1 alpha:0.6];
}
- (void)tableView:(UITableView *)tv willDisplayFooterView:(UIView *)v forSection:(NSInteger)s {
    if ([v isKindOfClass:[UITableViewHeaderFooterView class]]) ((UITableViewHeaderFooterView *)v).textLabel.textColor = [UIColor colorWithWhite:1 alpha:0.5];
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    StyleCell(cell);
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    if (ip.section == 0) {
        UISwitch *sw = [UISwitch new]; sw.onTintColor = LMAccent();
        if (ip.row == 0) {
            cell.textLabel.text = LMT(@"Bật trả lời tự động", @"Enable auto reply");
            sw.on = LMAutoReplyEnabled();
            [sw addTarget:self action:@selector(onChanged:) forControlEvents:UIControlEventValueChanged];
        } else {
            cell.textLabel.text = LMT(@"Dùng AI để soạn câu trả lời", @"Use AI to write the reply");
            sw.on = LMAutoReplyAI();
            [sw addTarget:self action:@selector(aiChanged:) forControlEvents:UIControlEventValueChanged];
        }
        cell.accessoryView = sw;
        return cell;
    }
    NSArray *keys, *titles, *holders;
    if (ip.section == 1) {
        keys = @[@"text", @"cool"];
        titles = @[LMT(@"Nội dung", @"Text"), LMT(@"Khoảng chờ (phút)", @"Cool-down (min)")];
    } else {
        keys = @[@"url", @"model", @"key", @"prompt"];
        titles = @[@"API URL", @"Model", @"API key", LMT(@"Lời nhắc", @"Prompt")];
    }
    holders = nil;
    NSString *key = keys[ip.row];
    cell.textLabel.text = titles[ip.row];
    cell.textLabel.font = [UIFont systemFontOfSize:14];
    cell.textLabel.textColor = [UIColor colorWithWhite:1 alpha:0.6];
    UITextField *f = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 190, 36)];
    f.text = LMAutoReplyGet(key);
    f.textColor = UIColor.whiteColor;
    f.textAlignment = NSTextAlignmentRight;
    f.font = [UIFont systemFontOfSize:15];
    f.autocapitalizationType = UITextAutocapitalizationTypeNone;
    f.autocorrectionType = UITextAutocorrectionTypeNo;
    f.secureTextEntry = [key isEqualToString:@"key"];
    f.keyboardType = [key isEqualToString:@"cool"] ? UIKeyboardTypeNumberPad : ([key isEqualToString:@"url"] ? UIKeyboardTypeURL : UIKeyboardTypeDefault);
    f.accessibilityIdentifier = key;
    f.delegate = self;
    f.returnKeyType = UIReturnKeyDone;
    cell.accessoryView = f;
    return cell;
}

- (void)textFieldDidEndEditing:(UITextField *)f {
    NSString *k = f.accessibilityIdentifier;
    if (k) LMAutoReplySet(k, [f.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet]);
}
- (BOOL)textFieldShouldReturn:(UITextField *)f { [f resignFirstResponder]; return YES; }
- (void)viewWillDisappear:(BOOL)a { [super viewWillDisappear:a]; [self.view endEditing:YES]; }
- (void)onChanged:(UISwitch *)s { LMAutoReplySetEnabled(s.isOn); }
- (void)aiChanged:(UISwitch *)s { LMAutoReplySetAI(s.isOn); }

@end

#pragma mark - Fake GPS page

typedef struct { const char *vi; const char *en; double lat; double lon; } Preset;
static const Preset kPresets[] = {
    { "Hà Nội", "Hanoi", 21.0285, 105.8542 }, { "TP. Hồ Chí Minh", "Ho Chi Minh City", 10.7769, 106.7009 },
    { "Đà Nẵng", "Da Nang", 16.0544, 108.2022 }, { "Huế", "Hue", 16.4637, 107.5909 },
    { "Hải Phòng", "Hai Phong", 20.8449, 106.6881 }, { "Cần Thơ", "Can Tho", 10.0452, 105.7469 },
    { "Nha Trang", "Nha Trang", 12.2388, 109.1967 }, { "Đà Lạt", "Da Lat", 11.9404, 108.4583 },
};
static const NSUInteger kPresetCount = sizeof(kPresets) / sizeof(kPresets[0]);

@interface LMGPSVC : UITableViewController <UITextFieldDelegate>
@end

@implementation LMGPSVC {
    UITextField *_lat, *_lon;
}

- (instancetype)init { return [super initWithStyle:UITableViewStyleInsetGrouped]; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = LMT(@"Vị trí giả", @"Fake GPS");
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.tableView.backgroundView = MakeBackground();
    self.tableView.backgroundColor = UIColor.clearColor;
    self.tableView.separatorColor = [UIColor colorWithWhite:1 alpha:0.1];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self.view action:@selector(endEditing:)];
    tap.cancelsTouchesInView = NO;
    [self.tableView addGestureRecognizer:tap];
}

- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; [self.tableView reloadData]; }
- (void)viewWillDisappear:(BOOL)animated { [super viewWillDisappear:animated]; [self commit]; }

- (BOOL)commit {
    NSString *a = [_lat.text stringByReplacingOccurrencesOfString:@"," withString:@"."];
    NSString *b = [_lon.text stringByReplacingOccurrencesOfString:@"," withString:@"."];
    if (!a.length && !b.length) return NO;
    if (!LMFakeGPSValid(a.doubleValue, b.doubleValue)) return NO;
    LMFakeGPSSetCoordinate(a.doubleValue, b.doubleValue);
    return YES;
}

// sections: 0 map preview + picker, 1 coordinates, 2 options, 3 presets
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return 4; }
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return s == 0 ? 2 : (s == 1 ? 3 : (s == 2 ? 2 : (NSInteger)kPresetCount));
}
- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    NSArray *t = @[ LMT(@"Vị trí", @"Location"), LMT(@"Tọa độ", @"Coordinates"), LMT(@"Tùy chọn", @"Options"), LMT(@"Địa điểm có sẵn", @"Presets") ];
    return t[s];
}
- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)s {
    if (s == 2) return LMT(@"Chỉ áp dụng trong Zalo. Nếu đang ở màn hình vị trí, hãy thoát ra vào lại để nhận tọa độ mới. Nhiễu nhẹ làm vị trí lệch khoảng ±3 m.",
                           @"Applies inside Zalo only. If you are on a location screen, leave and re-enter it. Jitter moves the point about ±3 m.");
    if (s == 1) return LMT(@"Có thể dán \"lat, lon\" copy từ Google Maps.", @"You can paste \"lat, lon\" copied from Google Maps.");
    return nil;
}
- (void)tableView:(UITableView *)tv willDisplayHeaderView:(UIView *)v forSection:(NSInteger)s {
    if ([v isKindOfClass:[UITableViewHeaderFooterView class]]) ((UITableViewHeaderFooterView *)v).textLabel.textColor = [UIColor colorWithWhite:1 alpha:0.6];
}
- (void)tableView:(UITableView *)tv willDisplayFooterView:(UIView *)v forSection:(NSInteger)s {
    if ([v isKindOfClass:[UITableViewHeaderFooterView class]]) ((UITableViewHeaderFooterView *)v).textLabel.textColor = [UIColor colorWithWhite:1 alpha:0.5];
}

- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip {
    return (ip.section == 0 && ip.row == 0) ? 180 : UITableViewAutomaticDimension;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    StyleCell(cell);
    cell.selectionStyle = UITableViewCellSelectionStyleNone;

    if (ip.section == 0 && ip.row == 0) {
        double lat = 21.0285, lon = 105.8542;
        BOOL has = LMFakeGPSGetCoordinate(&lat, &lon);
        MKMapView *map = [[MKMapView alloc] init];
        map.userInteractionEnabled = NO;
        map.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
        [map setRegion:MKCoordinateRegionMakeWithDistance(CLLocationCoordinate2DMake(lat, lon), 1200, 1200) animated:NO];
        [cell.contentView addSubview:map];
        PinEdges(map, cell.contentView);
        UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 20, 20)];
        dot.layer.cornerRadius = 10;
        dot.backgroundColor = LMAccent();
        dot.layer.borderColor = UIColor.whiteColor.CGColor;
        dot.layer.borderWidth = 3;
        dot.translatesAutoresizingMaskIntoConstraints = NO;
        dot.hidden = !has;
        [cell.contentView addSubview:dot];
        [NSLayoutConstraint activateConstraints:@[
            [dot.centerXAnchor constraintEqualToAnchor:cell.contentView.centerXAnchor], [dot.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
            [dot.widthAnchor constraintEqualToConstant:20], [dot.heightAnchor constraintEqualToConstant:20]]];
        if (!has) {
            UILabel *l = [UILabel new];
            l.text = LMT(@"Chưa chọn vị trí", @"No location chosen");
            l.textColor = UIColor.whiteColor;
            l.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
            l.backgroundColor = [UIColor colorWithWhite:0 alpha:0.6];
            l.textAlignment = NSTextAlignmentCenter;
            l.layer.cornerRadius = 12; l.clipsToBounds = YES;
            l.translatesAutoresizingMaskIntoConstraints = NO;
            [cell.contentView addSubview:l];
            [NSLayoutConstraint activateConstraints:@[
                [l.centerXAnchor constraintEqualToAnchor:cell.contentView.centerXAnchor], [l.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
                [l.widthAnchor constraintEqualToConstant:170], [l.heightAnchor constraintEqualToConstant:30]]];
        }
        cell.clipsToBounds = YES;
        return cell;
    }
    if (ip.section == 0) {
        cell.textLabel.text = LMT(@"Chọn trên bản đồ", @"Pick on map");
        cell.textLabel.textColor = LMAccent2();
        cell.imageView.image = [UIImage systemImageNamed:@"map.fill"];
        cell.imageView.tintColor = LMAccent2();
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    } else if (ip.section == 1) {
        if (ip.row == 2) {
            cell.textLabel.text = LMT(@"Dán từ clipboard", @"Paste from clipboard");
            cell.textLabel.textColor = LMAccent2();
            cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        } else {
            BOOL isLat = ip.row == 0;
            cell.textLabel.text = isLat ? LMT(@"Vĩ độ", @"Latitude") : LMT(@"Kinh độ", @"Longitude");
            UITextField *tf = [[UITextField alloc] initWithFrame:CGRectMake(0, 0, 170, 32)];
            tf.textAlignment = NSTextAlignmentRight;
            tf.textColor = UIColor.whiteColor;
            tf.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
            tf.returnKeyType = UIReturnKeyDone;
            tf.attributedPlaceholder = [[NSAttributedString alloc] initWithString:isLat ? @"21.028500" : @"105.854200"
                attributes:@{ NSForegroundColorAttributeName: [UIColor colorWithWhite:1 alpha:0.3] }];
            tf.delegate = self;
            double lat, lon;
            if (LMFakeGPSGetCoordinate(&lat, &lon)) tf.text = [NSString stringWithFormat:@"%.6f", isLat ? lat : lon];
            cell.accessoryView = tf;
            if (isLat) _lat = tf; else _lon = tf;
        }
    } else if (ip.section == 2) {
        UISwitch *sw = [UISwitch new];
        sw.onTintColor = LMAccent();
        if (ip.row == 0) {
            cell.textLabel.text = LMT(@"Bật vị trí giả", @"Enable Fake GPS");
            sw.on = LMFakeGPSEnabled();
            [sw addTarget:self action:@selector(enabledChanged:) forControlEvents:UIControlEventValueChanged];
        } else {
            cell.textLabel.text = LMT(@"Nhiễu nhẹ (±3 m)", @"Slight jitter (±3 m)");
            sw.on = LMFakeGPSJitter();
            [sw addTarget:self action:@selector(jitterChanged:) forControlEvents:UIControlEventValueChanged];
        }
        cell.accessoryView = sw;
    } else {
        const Preset *p = &kPresets[ip.row];
        cell.textLabel.text = LMIsVietnamese() ? @(p->vi) : @(p->en);
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%.4f, %.4f", p->lat, p->lon];
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    }
    return cell;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    [self.view endEditing:YES];
    if (ip.section == 0) {
        [self commit];
        [self.navigationController pushViewController:LMMakeMapPicker() animated:YES];
    } else if (ip.section == 1 && ip.row == 2) {
        NSString *clip = UIPasteboard.generalPasteboard.string ?: @"";
        NSMutableArray *parts = [NSMutableArray array];
        for (NSString *s in [clip componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@", ;\n\t"]])
            if (s.length) [parts addObject:s];
        if (parts.count >= 2 && LMFakeGPSValid([parts[0] doubleValue], [parts[1] doubleValue])) {
            LMFakeGPSSetCoordinate([parts[0] doubleValue], [parts[1] doubleValue]);
            [tv reloadData];
        } else {
            UIAlertController *a = [UIAlertController alertControllerWithTitle:LMT(@"Tọa độ không hợp lệ", @"Invalid coordinates")
                message:LMT(@"Clipboard cần có dạng \"vĩ độ, kinh độ\".", @"Clipboard should look like \"latitude, longitude\".") preferredStyle:UIAlertControllerStyleAlert];
            [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:a animated:YES completion:nil];
        }
    } else if (ip.section == 3) {
        LMFakeGPSSetCoordinate(kPresets[ip.row].lat, kPresets[ip.row].lon);
        [tv reloadData];
    }
}

- (void)enabledChanged:(UISwitch *)s {
    [self commit];
    double la, lo;
    if (s.isOn && !LMFakeGPSGetCoordinate(&la, &lo)) {
        s.on = NO;
        UIAlertController *a = [UIAlertController alertControllerWithTitle:LMT(@"Chưa có tọa độ", @"No coordinates set")
            message:LMT(@"Hãy chọn trên bản đồ, nhập tọa độ hoặc chọn một địa điểm có sẵn.", @"Pick on the map, enter coordinates or choose a preset.") preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
        return;
    }
    LMFakeGPSSetEnabled(s.isOn);
}
- (void)jitterChanged:(UISwitch *)s { LMFakeGPSSetJitter(s.isOn); }
- (BOOL)textFieldShouldReturn:(UITextField *)tf { [tf resignFirstResponder]; return YES; }
- (void)textFieldDidEndEditing:(UITextField *)tf { [self commit]; }

@end

#pragma mark - Log page

@interface LMLogVC : UIViewController
@end

@implementation LMLogVC {
    UITextView *_tv;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = LMT(@"Nhật ký", @"Log");
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    LMGradientView *bg = MakeBackground();
    [self.view addSubview:bg];
    PinEdges(bg, self.view);

    _tv = [UITextView new];
    _tv.editable = NO;
    _tv.backgroundColor = [UIColor colorWithWhite:0 alpha:0.35];
    _tv.textColor = [UIColor colorWithWhite:1 alpha:0.85];
    _tv.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular];
    _tv.layer.cornerRadius = 14;
    _tv.textContainerInset = UIEdgeInsetsMake(12, 10, 12, 10);
    _tv.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_tv];
    UILayoutGuide *g = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [_tv.topAnchor constraintEqualToAnchor:g.topAnchor constant:8],
        [_tv.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-12],
        [_tv.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:12],
        [_tv.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-12]]];

    self.navigationItem.rightBarButtonItems = @[
        [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"square.and.arrow.up"] style:UIBarButtonItemStylePlain target:self action:@selector(share:)],
        [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"trash"] style:UIBarButtonItemStylePlain target:self action:@selector(clear)],
        [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"arrow.clockwise"] style:UIBarButtonItemStylePlain target:self action:@selector(reload)]];
    [self reload];
}

- (void)reload {
    NSString *t = LMLogText();
    _tv.text = t.length ? t : LMT(@"(Chưa có nhật ký)", @"(No log yet)");
    if (t.length) [_tv scrollRangeToVisible:NSMakeRange(_tv.text.length - 1, 1)];
}

- (void)clear { LMLogClear(); [self reload]; }

- (void)share:(UIBarButtonItem *)b {
    UIActivityViewController *vc = [[UIActivityViewController alloc] initWithActivityItems:@[LMLogText()] applicationActivities:nil];
    vc.popoverPresentationController.barButtonItem = b;
    [self presentViewController:vc animated:YES completion:nil];
}

@end

#pragma mark - Dashboard

@interface LMDashboardVC : UIViewController
@end

@implementation LMDashboardVC {
    UIStackView *_stack;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    LMGradientView *bg = MakeBackground();
    [self.view addSubview:bg];
    PinEdges(bg, self.view);

    UIScrollView *scroll = [UIScrollView new];
    scroll.alwaysBounceVertical = YES;
    scroll.showsVerticalScrollIndicator = NO;
    [self.view addSubview:scroll];
    PinEdges(scroll, self.view);

    _stack = [UIStackView new];
    _stack.axis = UILayoutConstraintAxisVertical;
    _stack.spacing = 14;
    _stack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:_stack];
    [NSLayoutConstraint activateConstraints:@[
        [_stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:28],
        [_stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-32],
        [_stack.leadingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.leadingAnchor constant:20],
        [_stack.trailingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.trailingAnchor constant:-20],
    ]];

    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:26 weight:UIImageSymbolWeightRegular];
    [close setImage:[UIImage systemImageNamed:@"xmark.circle.fill" withConfiguration:cfg] forState:UIControlStateNormal];
    close.tintColor = [UIColor colorWithWhite:1 alpha:0.45];
    close.translatesAutoresizingMaskIntoConstraints = NO;
    [close addTarget:self action:@selector(closeTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:close];
    [NSLayoutConstraint activateConstraints:@[
        [close.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:10],
        [close.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [close.widthAnchor constraintEqualToConstant:40], [close.heightAnchor constraintEqualToConstant:40]]];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:YES animated:animated];
    [self rebuild];
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (self.isBeingDismissed || self.navigationController.isBeingDismissed) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ LMEntryRefresh(); });
    }
}

- (void)closeTapped { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)push:(UIViewController *)vc {
    [self.navigationController setNavigationBarHidden:NO animated:YES];
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)rebuild {
    for (UIView *v in [_stack.arrangedSubviews copy]) { [_stack removeArrangedSubview:v]; [v removeFromSuperview]; }

    // Header
    UILabel *brand = [UILabel new];
    brand.text = LM_BRAND;
    UIFontDescriptor *fd = [[UIFont systemFontOfSize:38 weight:UIFontWeightHeavy].fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignRounded];
    brand.font = fd ? [UIFont fontWithDescriptor:fd size:38] : [UIFont systemFontOfSize:38 weight:UIFontWeightHeavy];
    brand.textColor = UIColor.whiteColor;
    UILabel *tag = [UILabel new];
    tag.text = [NSString stringWithFormat:LMT(@"Bộ công cụ cho Zalo · v%@", @"Toolkit for Zalo · v%@"), LM_VERSION];
    tag.font = [UIFont systemFontOfSize:14];
    tag.textColor = [UIColor colorWithWhite:1 alpha:0.55];
    UIStackView *head = [[UIStackView alloc] initWithArrangedSubviews:@[brand, tag]];
    head.axis = UILayoutConstraintAxisVertical;
    head.spacing = 2;
    [_stack addArrangedSubview:head];
    [_stack setCustomSpacing:22 afterView:head];

    NSString *on = LMT(@"Đang bật", @"On"), *off = LMT(@"Đang tắt", @"Off");
    UIColor *violet = LMAccent(), *cyan = LMAccent2();

    // Fake GPS
    double lat, lon;
    NSString *gpsSub = LMFakeGPSGetCoordinate(&lat, &lon)
        ? [NSString stringWithFormat:@"%@ · %.4f, %.4f", LMFakeGPSEnabled() ? on : off, lat, lon]
        : LMT(@"Chưa chọn vị trí", @"No location chosen");
    LMCard *gps = [[LMCard alloc] initWithSymbol:@"location.fill" c1:[UIColor colorWithRed:1.0 green:0.35 blue:0.45 alpha:1] c2:[UIColor colorWithRed:1.0 green:0.6 blue:0.3 alpha:1]
        title:LMT(@"Vị trí giả", @"Fake GPS") subtitle:gpsSub toggle:YES chevron:YES];
    gps.toggle.on = LMFakeGPSEnabled();
    __weak typeof(self) ws = self;
    gps.onToggle = ^(BOOL isOn) {
        double a, b;
        if (isOn && !LMFakeGPSGetCoordinate(&a, &b)) {
            [ws push:[LMGPSVC new]];     // needs a location first
            [ws rebuild];
            return;
        }
        LMFakeGPSSetEnabled(isOn);
        [ws rebuild];
    };
    [gps addTarget:self action:@selector(openGPS) forControlEvents:UIControlEventTouchUpInside];
    [_stack addArrangedSubview:gps];

    // Call recording
    LMCard *rec = [[LMCard alloc] initWithSymbol:@"waveform.circle.fill" c1:[UIColor colorWithRed:0.2 green:0.8 blue:0.5 alpha:1] c2:cyan
        title:LMT(@"Ghi âm cuộc gọi", @"Call Recording")
        subtitle:LMCallRecEnabled() ? LMT(@"Đang bật · lưu & chia sẻ bản ghi", @"On · save & share recordings") : off
        toggle:YES chevron:YES];
    rec.toggle.on = LMCallRecEnabled();
    rec.onToggle = ^(BOOL isOn) { LMCallRecSetEnabled(isOn); [ws rebuild]; };
    [rec addTarget:self action:@selector(openRec) forControlEvents:UIControlEventTouchUpInside];
    [_stack addArrangedSubview:rec];

    // Anti-recall
    LMCard *ar = [[LMCard alloc] initWithSymbol:@"arrow.uturn.backward.circle.fill" c1:[UIColor colorWithRed:0.95 green:0.35 blue:0.65 alpha:1] c2:violet
        title:LMT(@"Chống thu hồi tin nhắn", @"Anti-Recall")
        subtitle:LMAntiRecallEnabled() ? LMT(@"Đang bật · giữ tin người khác thu hồi", @"On · keep messages others recall") : off
        toggle:YES chevron:NO];
    ar.toggle.on = LMAntiRecallEnabled();
    ar.onToggle = ^(BOOL isOn) { LMAntiRecallSetEnabled(isOn); [ws rebuild]; };
    [_stack addArrangedSubview:ar];

    // Auto reply
    LMCard *arp = [[LMCard alloc] initWithSymbol:@"bubble.left.and.text.bubble.right.fill" c1:[UIColor colorWithRed:0.25 green:0.7 blue:1 alpha:1] c2:[UIColor colorWithRed:0.4 green:0.45 blue:1 alpha:1]
        title:LMT(@"Trả lời tự động", @"Auto Reply")
        subtitle:LMAutoReplyEnabled() ? (LMAutoReplyAI() ? LMT(@"Đang bật · AI soạn câu trả lời", @"On · AI-written replies") : LMT(@"Đang bật · trả lời cố định", @"On · fixed reply")) : off
        toggle:YES chevron:NO];
    arp.toggle.on = LMAutoReplyEnabled();
    arp.onToggle = ^(BOOL isOn) { LMAutoReplySetEnabled(isOn); [ws rebuild]; };
    [arp addTarget:self action:@selector(openAutoReply) forControlEvents:UIControlEventTouchUpInside];
    [_stack addArrangedSubview:arp];

    // Screenshot
    LMCard *shot = [[LMCard alloc] initWithSymbol:@"camera.viewfinder" c1:violet c2:[UIColor colorWithRed:0.35 green:0.55 blue:1 alpha:1]
        title:LMT(@"Cho phép chụp màn hình", @"Allow Screenshots")
        subtitle:LMScreenGuardEnabled() ? LMT(@"Đang bật · chụp/quay không bị đen", @"On · captures are not blanked") : off
        toggle:YES chevron:NO];
    shot.toggle.on = LMScreenGuardEnabled();
    shot.onToggle = ^(BOOL isOn) { LMScreenGuardSetEnabled(isOn); [ws rebuild]; };
    [_stack addArrangedSubview:shot];

    // Entry button
    LMCard *entry = [[LMCard alloc] initWithSymbol:@"slider.horizontal.3" c1:[UIColor colorWithRed:0.45 green:0.45 blue:0.55 alpha:1] c2:[UIColor colorWithRed:0.25 green:0.28 blue:0.38 alpha:1]
        title:LMT(@"Nút Dép Lào ở màn hình chính", @"Dép Lào Button on Main Screen")
        subtitle:LMT(@"Hiện cạnh biểu tượng quét mã", @"Shown next to the QR icon")
        toggle:YES chevron:NO];
    entry.toggle.on = LMEntryEnabled();
    entry.onToggle = ^(BOOL isOn) { LMEntrySetEnabled(isOn); LMEntryRefresh(); };
    [_stack addArrangedSubview:entry];

    // Log
    LMCard *log = [[LMCard alloc] initWithSymbol:@"doc.text.magnifyingglass" c1:[UIColor colorWithRed:0.45 green:0.45 blue:0.55 alpha:1] c2:[UIColor colorWithRed:0.25 green:0.28 blue:0.38 alpha:1]
        title:LMT(@"Nhật ký", @"Log")
        subtitle:LMT(@"Xem và gửi nhật ký để gỡ lỗi", @"View and share the debug log")
        toggle:NO chevron:YES];
    [log addTarget:self action:@selector(openLog) forControlEvents:UIControlEventTouchUpInside];
    [_stack addArrangedSubview:log];

    // Language
    UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:@[@"Tiếng Việt", @"English"]];
    seg.selectedSegmentIndex = LMIsVietnamese() ? 0 : 1;
    seg.selectedSegmentTintColor = LMAccent();
    [seg setTitleTextAttributes:@{ NSForegroundColorAttributeName: UIColor.whiteColor } forState:UIControlStateNormal];
    [seg addTarget:self action:@selector(langChanged:) forControlEvents:UIControlEventValueChanged];
    [_stack addArrangedSubview:seg];

    // Footer
    UILabel *foot = [UILabel new];
    foot.numberOfLines = 0;
    foot.textAlignment = NSTextAlignmentCenter;
    foot.font = [UIFont systemFontOfSize:12];
    foot.textColor = [UIColor colorWithWhite:1 alpha:0.4];
    foot.text = [NSString stringWithFormat:@"© 2026 %@ · MIT License\n%@\nfishhook © Facebook, Inc. (BSD)", LM_AUTHOR, LM_CONTACT];
    [_stack addArrangedSubview:foot];
}

- (void)openGPS { [self push:[LMGPSVC new]]; }
- (void)openRec { [self push:[LMRecordingsVC new]]; }
- (void)openLog { [self push:[LMLogVC new]]; }
- (void)openAutoReply { [self push:[LMAutoReplyVC new]]; }
- (void)langChanged:(UISegmentedControl *)s { LMSetVietnamese(s.selectedSegmentIndex == 0); [self rebuild]; }

@end

#pragma mark - Presenting

void LMPresentDashboard(void) {
    UIViewController *top = LMTopViewController();
    if (!top || [NSStringFromClass(top.class) hasPrefix:@"LM"]) return;

    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:[LMDashboardVC new]];
    nav.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    UINavigationBarAppearance *ap = [UINavigationBarAppearance new];
    [ap configureWithTransparentBackground];
    ap.titleTextAttributes = @{ NSForegroundColorAttributeName: UIColor.whiteColor };
    nav.navigationBar.standardAppearance = ap;
    nav.navigationBar.scrollEdgeAppearance = ap;
    nav.navigationBar.tintColor = LMAccent2();
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    if (@available(iOS 15.0, *)) {
        nav.sheetPresentationController.detents = @[UISheetPresentationControllerDetent.largeDetent];
        nav.sheetPresentationController.prefersGrabberVisible = YES;
    }
    [top presentViewController:nav animated:YES completion:nil];
}
