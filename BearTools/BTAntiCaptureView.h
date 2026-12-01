//
//  BTAntiCaptureView.h
//  BTAntiCapture
//
//  Created by 李招雄 on 2025/1/2.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/**
 防截屏录屏视图
 
 其子视图会在截屏或录屏时消失
 */
@interface BTAntiCaptureView : UIView

/**
 录屏时的自定义提示视图
 
 默认为空，录屏时会盖在此视图上面。
 */
@property (nonatomic, strong, nullable) UIView *antiRecordView;

/**
 防截屏录屏开关
 
 默认YES，打开防护。
 */
- (void)switchAntiCapture:(NSNumber *)anti;

/**
 Window开启防截屏
 
 @param color 截图颜色
 
 默认白色
 */
+ (void)makeSecureWindow:(UIWindow *)window color:(nullable UIColor *)color;
// Window关闭防截屏
+ (void)removeSecureWindow:(UIWindow *)window;

@end

NS_ASSUME_NONNULL_END
