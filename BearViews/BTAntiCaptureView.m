 //
//  BTAntiCaptureView.m
//  BTAntiCapture
//
//  Created by 李招雄 on 2025/1/2.
//

#import "BTAntiCaptureView.h"
#import <objc/runtime.h>

@interface BTAntiCaptureView ()

@property (nonatomic, strong) UITextField *antiTextField;
@property (nonatomic, strong) UIView *antiSecureView;

@end

@implementation BTAntiCaptureView

- (instancetype)initWithFrame:(CGRect)frame {
    if (self = [super initWithFrame:frame]) {
        self.backgroundColor = UIColor.whiteColor;
        _antiTextField = [[UITextField alloc] init];
        _antiTextField.secureTextEntry = YES;
        if (@available(iOS 13.2, *)) {
            // _UITextFieldCanvasView _UITextLayoutCanvasView
            _antiSecureView = _antiTextField.subviews.firstObject;
            // 旧版本系统无法点击问题修复
            _antiSecureView.userInteractionEnabled = YES;
        }
        if (!_antiSecureView) {
            // 防截屏不可用时，确保防录屏在最上面。
            _antiSecureView = [[UIView alloc] init];
        }
        [super addSubview:_antiSecureView];
        // 显示前开始录屏也要防住
        [self antiRefreshRecordView];
        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserver:self selector:@selector(antiCapturedDidChange:) name:UIScreenCapturedDidChangeNotification object:nil];
        [nc addObserver:self selector:@selector(antiWillResignActive:) name:UIApplicationWillResignActiveNotification object:nil];
        [nc addObserver:self selector:@selector(antiDidBecomeActive:) name:UIApplicationDidBecomeActiveNotification object:nil];
//        _antiRecordView = [[UIView alloc] init];
//        _antiRecordView.backgroundColor = UIColor.redColor;
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    _antiSecureView.frame = self.bounds;
    _antiRecordView.frame = self.bounds;
}

- (void)switchAntiCapture:(NSNumber *)anti {
    _antiTextField.secureTextEntry = anti.boolValue;
    [self antiRefreshRecordView];
}

- (void)addSubview:(UIView *)view {
    if (_antiSecureView) {
        [_antiSecureView addSubview:view];
    } else {
        [super addSubview:view];
    }
}

- (void)bringSubviewToFront:(UIView *)view {
    if (_antiSecureView) {
        [_antiSecureView bringSubviewToFront:view];
    } else {
        [super bringSubviewToFront:view];
    }
}

- (void)antiDidBecomeActive:(NSNotification *)notif {
    // 录屏时不能显示
    _antiSecureView.hidden = UIScreen.mainScreen.isCaptured && _antiTextField.secureTextEntry;
}
// 前后台切换会收到录屏变化通知
- (void)antiWillResignActive:(NSNotification *)notif {
    _antiSecureView.hidden = _antiTextField.secureTextEntry;
}

- (void)antiCapturedDidChange:(NSNotification *)notif {
    [self antiRefreshRecordView];
}

- (void)antiRefreshRecordView {
    if (UIScreen.mainScreen.isCaptured &&
        _antiTextField.secureTextEntry) {
        _antiSecureView.hidden = YES;
        if (_antiRecordView) {
            _antiRecordView.frame = self.bounds;
            [super addSubview:_antiRecordView];
        }
    } else {
        _antiSecureView.hidden = NO;
        [_antiRecordView removeFromSuperview];
    }
}

static const void * const kMakeSecureWindowKey = &kMakeSecureWindowKey;

+ (void)makeSecureWindow:(UIWindow *)window color:(UIColor *)color {
    UITextField *textField = [[UITextField alloc] initWithFrame:window.bounds];
    textField.backgroundColor = color ?: UIColor.whiteColor;
    textField.secureTextEntry = YES;
    objc_setAssociatedObject(window, kMakeSecureWindowKey, textField, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CALayer *superLayer = window.layer.superlayer;// _UIWindowTransformLayer
    [superLayer addSublayer:textField.layer];
    CALayer *secureLayer = textField.layer.sublayers.lastObject; // _UITextLayoutCanvasView
    [secureLayer addSublayer:window.layer];
}

+ (void)removeSecureWindow:(UIWindow *)window {
    UITextField *textField = objc_getAssociatedObject(window, kMakeSecureWindowKey);
    objc_setAssociatedObject(window, kMakeSecureWindowKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CALayer *superLayer = textField.layer.superlayer; // _UIWindowTransformLayer
    [textField.layer removeFromSuperlayer];
    [superLayer addSublayer:window.layer];
}

@end
