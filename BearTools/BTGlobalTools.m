//
//  BTGlobalTools.m
//  BaseTools
//
//  Created by shenma on 2025/10/11.
//

#import "BTGlobalTools.h"
#import <mach/mach.h>
#import <BearTools-Swift.h>

void BTLog(NSString *format, ...) {
    BTEnvironment env = BTToolsConfig.shared.environment;
    if (env == BTEnvironmentProd) {
        return;
    }
    va_list args;
    va_start(args, format);
    NSLogv(format, args);
    va_end(args);
}

void BTDispatchAsyncMain(dispatch_block_t block) {
    if (!block) { return; }
    if (NSThread.isMainThread) {
        block();
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

CGRect BTRectExpand(CGRect rect, CGFloat dx, CGFloat dy) {
    return CGRectMake(rect.origin.x - dx / 2,
                      rect.origin.y - dy / 2,
                      rect.size.width + dx,
                      rect.size.height + dy);
}

CGRect BTRectScale(CGRect rect, CGFloat factor) {
    return CGRectMake(rect.origin.x * factor,
                      rect.origin.y * factor,
                      rect.size.width * factor,
                      rect.size.height * factor);
}

CGPoint BTPointMiddle(CGPoint p0, CGPoint p1) {
    return (CGPoint) {
        (p0.x + p1.x) / 2.0,
        (p0.y + p1.y) / 2.0
    };
}

CGPoint BTCenterForRect(CGRect rect) {
    CGFloat x = rect.origin.x + rect.size.width / 2;
    CGFloat y = rect.origin.y + rect.size.height / 2;
    return CGPointMake(x, y);
}
