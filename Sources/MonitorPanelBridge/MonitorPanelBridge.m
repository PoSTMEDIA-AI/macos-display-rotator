#import "MonitorPanelBridge.h"
#import <dispatch/dispatch.h>

// MonitorPanel.framework의 비공개 MPDisplay 클래스(시스템 설정 디스플레이 패널이 쓰는 것).
// 참고: displayplacer src/MonitorPanel.m
@interface NSObject (MPDisplayPrivate)
- (instancetype)initWithCGSDisplayID:(int)displayID;
- (void)setOrientation:(int)degrees;
@end

static NSString *const kMonitorPanelPath = @"/System/Library/PrivateFrameworks/MonitorPanel.framework";

// 회전은 비동기로 진행되므로 마지막 요청 객체를 다음 요청 전까지 살려둔다.
static id gLastDisplay = nil;

static Class MPDisplayClass(void) {
    static Class cls = Nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSBundle *bundle = [NSBundle bundleWithPath:kMonitorPanelPath];
        if (bundle == nil || ![bundle load]) { return; }
        Class candidate = NSClassFromString(@"MPDisplay");
        if (candidate != Nil
            && [candidate instancesRespondToSelector:@selector(initWithCGSDisplayID:)]
            && [candidate instancesRespondToSelector:@selector(setOrientation:)]) {
            cls = candidate;
        }
    });
    return cls;
}

BOOL MPBridgeIsAvailable(void) {
    return MPDisplayClass() != Nil;
}

BOOL MPBridgeRequestRotation(uint32_t displayID, int degrees) {
    Class cls = MPDisplayClass();
    if (cls == Nil) { return NO; }
    id display = [[cls alloc] initWithCGSDisplayID:(int)displayID];
    if (display == nil) { return NO; }
    [display setOrientation:degrees];
    gLastDisplay = display;
    return YES;
}
