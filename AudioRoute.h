#import <Foundation/Foundation.h>

@interface AudioRoute : NSObject
@property (readonly) NSString *status;
@property (readonly) BOOL active;
@property (readonly) BOOL failed;
@property (readonly) float volume;
@property (readonly, copy) NSString *headphoneUID;
- (NSDictionary<NSString *, NSString *> *)connectedHeadphones;
- (void)bindHeadphoneUID:(NSString *)uid;
- (void)waitForOutputSelection;
- (void)startMonitoring;
- (void)setListeningVolume:(float)volume;
- (void)retry;
- (void)stop;
@end
