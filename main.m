#import <AppKit/AppKit.h>
#import <Sparkle/Sparkle.h>
#import "AudioRoute.h"
#import "VolumePanel.h"
#import "Language.h"
#import <signal.h>

static NSString *const HideMenuBarIcon = @"HideMenuBarIcon";

@interface AppDelegate : NSObject <NSApplicationDelegate>
@end

@implementation AppDelegate {
    AudioRoute *_route;
    NSStatusItem *_item;
    VolumePanel *_panel;
    NSPopover *_popover;
    SPUStandardUpdaterController *_updates;
    NSTimer *_timer;
    dispatch_source_t _termination;
}

- (void)applicationDidFinishLaunching:(NSNotification *)note {
    _item = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    NSImage *statusIcon = [NSBundle.mainBundle imageForResource:@"MenuBarTemplate"];
    statusIcon.template = YES;
    statusIcon.accessibilityDescription = @"Airoha Mac";
    _item.button.image = statusIcon;
    [_item.button setAccessibilityLabel:@"Airoha Mac"];
    _item.button.target = self;
    _item.button.action = @selector(togglePanel:);
    _item.visible = ![NSUserDefaults.standardUserDefaults boolForKey:HideMenuBarIcon];

    _panel = [VolumePanel new];
    [_panel view];
    _panel.slider.target = self;
    _panel.slider.action = @selector(adjust:);
    _panel.more.target = self;
    _panel.more.action = @selector(showMore:);
    _panel.retry.target = self;
    _panel.retry.action = @selector(retry:);
    _popover = [NSPopover new];
    _popover.contentViewController = _panel;
    _popover.behavior = NSPopoverBehaviorTransient;

    _updates = [[SPUStandardUpdaterController alloc] initWithStartingUpdater:YES updaterDelegate:nil userDriverDelegate:nil];
    _route = [AudioRoute new];
    [_route startMonitoring];
    _timer = [NSTimer timerWithTimeInterval:0.35 target:self selector:@selector(update:) userInfo:nil repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:_timer forMode:NSRunLoopCommonModes];
    [self update:nil];

    signal(SIGTERM, SIG_IGN);
    _termination = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, SIGTERM, 0, dispatch_get_main_queue());
    dispatch_source_set_event_handler(_termination, ^{ [NSApp terminate:nil]; });
    dispatch_resume(_termination);
}
- (void)update:(id)sender {
    _item.button.toolTip = _route.status;
    if (_popover.shown) [self refreshPanel];
}
- (void)refreshPanel {
    [_panel displayVolume:_route.volume active:_route.active failed:_route.failed status:_route.status];
    if (!NSEqualSizes(_popover.contentSize, _panel.preferredContentSize))
        _popover.contentSize = _panel.preferredContentSize;
}
- (void)togglePanel:(id)sender {
    if (_popover.shown) { [_popover performClose:nil]; return; }
    [self refreshPanel];
    [_popover showRelativeToRect:_item.button.bounds ofView:_item.button preferredEdge:NSRectEdgeMinY];
    [_popover.contentViewController.view.window makeKeyWindow];
}
- (NSMenu *)headphonesMenu {
    NSMenu *menu = [[NSMenu alloc] initWithTitle:AppString(@"Select Earbuds")];
    menu.autoenablesItems = NO;
    NSDictionary<NSString *, NSString *> *devices = [_route connectedHeadphones];
    NSString *selected = _route.headphoneUID;
    if (selected && !devices[selected]) {
        NSMenuItem *offline = [menu addItemWithTitle:[NSString stringWithFormat:AppString(@"%@ (disconnected)"), selected]
                                             action:NULL keyEquivalent:@""];
        offline.enabled = NO;
        offline.state = NSControlStateValueOn;
    }
    if (!devices.count) [menu addItemWithTitle:AppString(@"No earbuds connected") action:NULL keyEquivalent:@""].enabled = NO;
    for (NSString *uid in [devices keysSortedByValueUsingSelector:@selector(localizedStandardCompare:)]) {
        NSMenuItem *item = [menu addItemWithTitle:devices[uid] action:@selector(bind:) keyEquivalent:@""];
        item.target = self;
        item.representedObject = uid;
        item.state = [uid isEqualToString:selected] ? NSControlStateValueOn : NSControlStateValueOff;
    }
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItemWithTitle:AppString(@"Choose in Sound Settings…") action:@selector(selectInSettings:) keyEquivalent:@""].target = self;
    if (selected) [menu addItemWithTitle:AppString(@"Clear Selection") action:@selector(bind:) keyEquivalent:@""].target = self;
    return menu;
}
- (void)bind:(NSMenuItem *)sender { [_route bindHeadphoneUID:sender.representedObject]; }
- (void)selectInSettings:(id)sender {
    NSURL *settings = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.Sound-Settings.extension"];
    if ([NSWorkspace.sharedWorkspace openURL:settings]) [_route waitForOutputSelection];
}
- (void)adjust:(NSSlider *)slider { [_route setListeningVolume:slider.floatValue / 100]; [self update:nil]; }
- (void)retry:(id)sender { [_route retry]; }
- (NSMenu *)languageMenu {
    NSMenu *menu = [[NSMenu alloc] initWithTitle:AppString(@"Language")];
    NSString *current = AppLanguageOverride();
    NSMenuItem *system = [menu addItemWithTitle:AppString(@"System Default") action:@selector(changeLanguage:) keyEquivalent:@""];
    system.target = self;
    system.state = current ? NSControlStateValueOff : NSControlStateValueOn;
    for (NSString *code in @[@"en", @"ru"]) {
        NSString *name = [code isEqual:@"ru"] ? @"Русский" : @"English";
        NSMenuItem *item = [menu addItemWithTitle:name action:@selector(changeLanguage:) keyEquivalent:@""];
        item.target = self;
        item.representedObject = code;
        item.state = [current isEqual:code] ? NSControlStateValueOn : NSControlStateValueOff;
    }
    return menu;
}
- (void)changeLanguage:(NSMenuItem *)sender {
    SetAppLanguage(sender.representedObject);
    [_panel refreshLanguage];
    [self refreshPanel];
    _item.button.toolTip = _route.status;
}
- (void)showMore:(NSButton *)sender {
    NSMenu *menu = [[NSMenu alloc] initWithTitle:AppString(@"More")];
    menu.autoenablesItems = NO;
    NSString *version = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    [menu addItemWithTitle:[@"Airoha Mac " stringByAppendingString:version] action:NULL keyEquivalent:@""].enabled = NO;
    NSMenu *headphones = [self headphonesMenu];
    [menu addItemWithTitle:headphones.title action:NULL keyEquivalent:@""].submenu = headphones;
    NSMenu *language = [self languageMenu];
    [menu addItemWithTitle:language.title action:NULL keyEquivalent:@""].submenu = language;
    [menu addItem:NSMenuItem.separatorItem];
    NSMenuItem *check = [menu addItemWithTitle:AppString(@"Check for Updates…") action:@selector(checkUpdates:) keyEquivalent:@""];
    check.target = self;
    check.enabled = _updates.updater.canCheckForUpdates;

    NSMenu *options = [[NSMenu alloc] initWithTitle:AppString(@"Automatic Updates")];
    options.autoenablesItems = NO;
    NSMenuItem *checks = [options addItemWithTitle:AppString(@"Check Automatically") action:@selector(toggleChecks:) keyEquivalent:@""];
    checks.target = self;
    checks.state = _updates.updater.automaticallyChecksForUpdates ? NSControlStateValueOn : NSControlStateValueOff;
    NSMenuItem *install = [options addItemWithTitle:AppString(@"Install Automatically") action:@selector(toggleInstalls:) keyEquivalent:@""];
    install.target = self;
    install.enabled = _updates.updater.allowsAutomaticUpdates && _updates.updater.automaticallyChecksForUpdates;
    install.state = install.enabled && _updates.updater.automaticallyDownloadsUpdates ? NSControlStateValueOn : NSControlStateValueOff;
    [menu addItemWithTitle:options.title action:NULL keyEquivalent:@""].submenu = options;

    [menu addItem:NSMenuItem.separatorItem];
    NSMenuItem *hide = [menu addItemWithTitle:AppString(@"Hide Icon") action:@selector(hideMenuBarIcon:) keyEquivalent:@""];
    hide.target = self;
    hide.toolTip = AppString(@"Open Airoha Mac again to show the icon.");
    [menu addItemWithTitle:AppString(@"Quit") action:@selector(terminate:) keyEquivalent:@"q"].target = NSApp;
    [menu popUpMenuPositioningItem:nil atLocation:NSMakePoint(0, NSMinY(sender.bounds)) inView:sender];
}
- (void)checkUpdates:(id)sender {
    [_popover performClose:nil];
    [NSApp activate];
    [_updates checkForUpdates:sender];
}
- (void)toggleChecks:(id)sender {
    _updates.updater.automaticallyChecksForUpdates = !_updates.updater.automaticallyChecksForUpdates;
}
- (void)toggleInstalls:(id)sender {
    _updates.updater.automaticallyDownloadsUpdates = !_updates.updater.automaticallyDownloadsUpdates;
}
- (void)hideMenuBarIcon:(id)sender {
    [_popover performClose:nil];
    [NSUserDefaults.standardUserDefaults setBool:YES forKey:HideMenuBarIcon];
    _item.visible = NO;
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)visible {
    [NSUserDefaults.standardUserDefaults removeObjectForKey:HideMenuBarIcon];
    _item.visible = YES;
    return NO;
}
- (void)applicationWillTerminate:(NSNotification *)note { [_route stop]; }
@end

int main(void) {
    @autoreleasepool {
        NSApplication *app = NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        __attribute__((objc_precise_lifetime)) AppDelegate *delegate = [AppDelegate new];
        app.delegate = delegate;
        [app run];
    }
    return 0;
}
