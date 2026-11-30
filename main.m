#import <AppKit/AppKit.h>
#import "AudioRoute.h"
#import <signal.h>

static NSString *const HideMenuBarIcon = @"HideMenuBarIcon";

@interface AppDelegate : NSObject <NSApplicationDelegate, NSMenuDelegate>
@end

@implementation AppDelegate {
    AudioRoute *_route;
    NSStatusItem *_item;
    NSMenuItem *_statusLine, *_retry;
    NSMenu *_headphones;
    NSSlider *_slider;
    NSTextField *_percentage;
    NSTimer *_timer;
    dispatch_source_t _termination;
}

- (void)applicationDidFinishLaunching:(NSNotification *)note {
    _item = [[NSStatusBar systemStatusBar] statusItemWithLength:NSSquareStatusItemLength];
    _item.button.image = [NSImage imageWithSystemSymbolName:@"headphones" accessibilityDescription:@"Airoha Mac"];
    NSMenu *menu = [NSMenu new];
    menu.autoenablesItems = NO;
    menu.delegate = self;
    _statusLine = [menu addItemWithTitle:@"Airoha Mac" action:NULL keyEquivalent:@""];
    _statusLine.enabled = NO;
    NSView *control = [[NSView alloc] initWithFrame:NSMakeRect(0,0,240,36)];
    _slider = [NSSlider sliderWithValue:12.5 minValue:0 maxValue:100 target:self action:@selector(adjust:)];
    _slider.frame = NSMakeRect(15,6,160,24);
    [_slider setAccessibilityLabel:@"Громкость наушников"];
    [control addSubview:_slider];
    _percentage = [NSTextField labelWithString:@"—"];
    _percentage.frame = NSMakeRect(179,10,48,18);
    [control addSubview:_percentage];
    NSMenuItem *row = [NSMenuItem new];
    row.view = control;
    [menu addItem:row];
    _headphones = [[NSMenu alloc] initWithTitle:@"Привязка наушников"];
    _headphones.autoenablesItems = NO;
    _headphones.delegate = self;
    [menu addItemWithTitle:_headphones.title action:NULL keyEquivalent:@""].submenu = _headphones;
    _retry = [menu addItemWithTitle:@"Повторить подключение" action:@selector(retry:) keyEquivalent:@""];
    _retry.target = self;
    [menu addItem:NSMenuItem.separatorItem];
    NSMenuItem *hide = [menu addItemWithTitle:@"Скрыть значок" action:@selector(hideMenuBarIcon:) keyEquivalent:@""];
    hide.target = self;
    hide.toolTip = @"Чтобы вернуть значок, снова откройте Airoha Mac.";
    [menu addItemWithTitle:@"Выйти" action:@selector(terminate:) keyEquivalent:@"q"].target = NSApp;
    _item.menu = menu;
    _item.visible = ![NSUserDefaults.standardUserDefaults boolForKey:HideMenuBarIcon];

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
    _statusLine.title = _route.status;
    _item.button.toolTip = _route.status;
    _slider.enabled = _route.active;
    _slider.doubleValue = 100 * _route.volume;
    _percentage.stringValue = _route.active ? [NSString stringWithFormat:@"%.0f %%", 100 * _route.volume] : @"—";
    _retry.hidden = !_route.failed;
}
- (void)menuWillOpen:(NSMenu *)menu { [self update:nil]; }
- (void)menuNeedsUpdate:(NSMenu *)menu {
    if (menu != _headphones) return;
    [menu removeAllItems];
    NSDictionary<NSString *, NSString *> *devices = [_route connectedHeadphones];
    NSString *selected = _route.headphoneUID;
    if (selected && !devices[selected]) {
        NSMenuItem *offline = [menu addItemWithTitle:[NSString stringWithFormat:@"%@ (отключены)", selected]
                                             action:NULL keyEquivalent:@""];
        offline.enabled = NO;
        offline.state = NSControlStateValueOn;
    }
    if (!devices.count) [menu addItemWithTitle:@"Нет подключённых наушников" action:NULL keyEquivalent:@""].enabled = NO;
    for (NSString *uid in [devices keysSortedByValueUsingSelector:@selector(localizedStandardCompare:)]) {
        NSMenuItem *item = [menu addItemWithTitle:devices[uid] action:@selector(bind:) keyEquivalent:@""];
        item.target = self;
        item.representedObject = uid;
        item.state = [uid isEqualToString:selected] ? NSControlStateValueOn : NSControlStateValueOff;
    }
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItemWithTitle:@"Выбрать в настройках звука…" action:@selector(selectInSettings:) keyEquivalent:@""].target = self;
    if (selected) [menu addItemWithTitle:@"Снять привязку" action:@selector(bind:) keyEquivalent:@""].target = self;
}
- (void)bind:(NSMenuItem *)sender { [_route bindHeadphoneUID:sender.representedObject]; }
- (void)selectInSettings:(id)sender {
    NSURL *settings = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.Sound-Settings.extension"];
    if ([NSWorkspace.sharedWorkspace openURL:settings]) [_route waitForOutputSelection];
}
- (void)adjust:(NSSlider *)slider { [_route setListeningVolume:slider.floatValue / 100]; [self update:nil]; }
- (void)retry:(id)sender { [_route retry]; }
- (void)hideMenuBarIcon:(id)sender {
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
