#import <AppKit/AppKit.h>

@interface VolumePanel : NSViewController
@property (nonatomic, readonly) NSSlider *slider;
@property (nonatomic, readonly) NSButton *more;
@property (nonatomic, readonly) NSButton *retry;
- (void)refreshLanguage;
- (void)displayVolume:(float)volume active:(BOOL)active failed:(BOOL)failed status:(NSString *)status;
@end
