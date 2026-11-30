#import "VolumePanel.h"

static NSImage *symbol(NSString *name) {
    return [NSImage imageWithSystemSymbolName:name accessibilityDescription:nil];
}

static NSStackView *row(NSArray<NSView *> *views, CGFloat spacing) {
    NSStackView *stack = [NSStackView stackViewWithViews:views];
    stack.alignment = NSLayoutAttributeCenterY;
    stack.spacing = spacing;
    return stack;
}

static NSColor *accent(void) {
    return [NSColor colorWithName:@"AirohaVolume" dynamicProvider:^NSColor *(NSAppearance *appearance) {
        BOOL dark = [[appearance bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]]
                     isEqualToString:NSAppearanceNameDarkAqua];
        return dark ? [NSColor colorWithSRGBRed:0.76 green:0.72 blue:1 alpha:1] :
                      [NSColor colorWithSRGBRed:0.36 green:0.28 blue:0.66 alpha:1];
    }];
}

@implementation VolumePanel {
    NSTextField *_status, *_amount;
    NSNumberFormatter *_percent;
}

- (void)loadView {
    self.view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, 332, 210)];

    NSImageView *icon = [NSImageView imageViewWithImage:NSApp.applicationIconImage];
    [icon.widthAnchor constraintEqualToConstant:34].active = YES;
    [icon.heightAnchor constraintEqualToConstant:34].active = YES;
    [icon setAccessibilityElement:NO];
    NSTextField *title = [NSTextField labelWithString:@"Airoha Mac"];
    title.font = [NSFont systemFontOfSize:17 weight:NSFontWeightSemibold];
    _more = [NSButton buttonWithImage:symbol(@"ellipsis.circle") target:nil action:NULL];
    _more.bordered = NO;
    _more.toolTip = @"Ещё";
    [_more setAccessibilityLabel:@"Ещё"];
    NSStackView *header = row(@[icon, title, [NSView new], _more], 8);

    NSTextField *label = [NSTextField labelWithString:@"Громкость"];
    label.font = [NSFont systemFontOfSize:14 weight:NSFontWeightMedium];
    _amount = [NSTextField labelWithString:@"—"];
    _amount.font = [NSFont monospacedDigitSystemFontOfSize:25 weight:NSFontWeightSemibold];
    NSStackView *level = row(@[label, [NSView new], _amount], 6);
    _percent = [NSNumberFormatter new];
    _percent.numberStyle = NSNumberFormatterPercentStyle;
    _percent.maximumFractionDigits = 1;

    _slider = [NSSlider sliderWithValue:0 minValue:0 maxValue:100 target:nil action:NULL];
    _slider.continuous = YES;
    _slider.trackFillColor = accent();
    [_slider setAccessibilityLabel:@"Громкость наушников"];
    NSImageView *quiet = [NSImageView imageViewWithImage:symbol(@"speaker.fill")];
    NSImageView *loud = [NSImageView imageViewWithImage:symbol(@"speaker.wave.3.fill")];
    for (NSImageView *speaker in @[quiet, loud]) {
        speaker.contentTintColor = NSColor.secondaryLabelColor;
        [speaker.widthAnchor constraintEqualToConstant:20].active = YES;
        [speaker setAccessibilityElement:NO];
    }
    [_slider setContentHuggingPriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    NSStackView *control = row(@[quiet, _slider, loud], 8);
    _status = [NSTextField wrappingLabelWithString:@""];
    _status.font = [NSFont systemFontOfSize:12];
    _status.maximumNumberOfLines = 0;

    NSBox *card = [NSBox new];
    card.boxType = NSBoxCustom;
    card.titlePosition = NSNoTitle;
    card.cornerRadius = 12;
    card.borderWidth = 1;
    card.borderColor = NSColor.separatorColor;
    card.fillColor = NSColor.controlBackgroundColor;
    card.contentViewMargins = NSZeroSize;
    NSStackView *volumeCard = [NSStackView stackViewWithViews:@[level, control, _status]];
    volumeCard.orientation = NSUserInterfaceLayoutOrientationVertical;
    volumeCard.alignment = NSLayoutAttributeLeading;
    volumeCard.spacing = 5;
    [card addSubview:volumeCard];
    volumeCard.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [volumeCard.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:13],
        [volumeCard.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-13],
        [volumeCard.topAnchor constraintEqualToAnchor:card.topAnchor constant:10],
        [volumeCard.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-12],
        [level.widthAnchor constraintEqualToAnchor:volumeCard.widthAnchor],
        [control.widthAnchor constraintEqualToAnchor:volumeCard.widthAnchor],
        [_status.widthAnchor constraintEqualToAnchor:volumeCard.widthAnchor],
    ]];

    _devices = [NSButton buttonWithTitle:@"Привязка наушников" image:symbol(@"headphones") target:nil action:NULL];
    _devices.bezelStyle = NSBezelStyleRounded;
    _retry = [NSButton buttonWithTitle:@"Повторить" target:nil action:NULL];
    _retry.toolTip = @"Повторить подключение";
    [_retry setAccessibilityLabel:@"Повторить подключение"];
    NSStackView *footer = row(@[_devices, [NSView new], _retry], 5);
    _retry.hidden = YES;

    NSStackView *body = [NSStackView stackViewWithViews:@[header, card, footer]];
    body.orientation = NSUserInterfaceLayoutOrientationVertical;
    body.alignment = NSLayoutAttributeLeading;
    body.spacing = 10;
    body.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:body];
    [NSLayoutConstraint activateConstraints:@[
        [body.topAnchor constraintEqualToAnchor:self.view.topAnchor constant:14],
        [body.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:14],
        [body.widthAnchor constraintEqualToConstant:304],
        [header.widthAnchor constraintEqualToAnchor:body.widthAnchor],
        [card.widthAnchor constraintEqualToAnchor:body.widthAnchor],
        [footer.widthAnchor constraintEqualToAnchor:body.widthAnchor],
    ]];
}

- (void)displayVolume:(float)volume active:(BOOL)active failed:(BOOL)failed status:(NSString *)status {
    [self view];
    _slider.enabled = active;
    _slider.doubleValue = active ? volume * 100 : 0;
    _amount.stringValue = active ? [_percent stringFromNumber:@(volume)] : @"—";
    _amount.textColor = active ? accent() : NSColor.secondaryLabelColor;
    _status.stringValue = status;
    _status.textColor = failed ? NSColor.systemRedColor : NSColor.secondaryLabelColor;
    _retry.hidden = !failed;
    [self.view layoutSubtreeIfNeeded];
    NSSize content = self.view.subviews.firstObject.fittingSize;
    self.preferredContentSize = NSMakeSize(332, ceil(content.height) + 28);
}
@end
