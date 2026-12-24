//
//  BTGlobalTools.h
//  BaseTools
//
//  Created by shenma on 2025/10/11.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// 由 ToolsConfig.setup(environment:) 同步：非 prod 环境为 YES
FOUNDATION_EXPORT bool BTLogEnabled;
FOUNDATION_EXPORT void BTLog(NSString *format, ...) NS_FORMAT_FUNCTION(1,2) NS_NO_TAIL_CALL;

// 主线程调用会直接执行，其它线程调用会派发到主线程。
void BTDispatchAsyncMain(dispatch_block_t block);

/**
 缩放矩形大小
  
 @param dx 水平方向缩放量
 @param dy 垂直方向缩放量
 
 以中心为锚点，正值放大，负值缩小。
 */
CGRect BTRectExpand(CGRect rect, CGFloat dx, CGFloat dy);

/**
 取中点
 */
CGPoint BTPointMiddle(CGPoint p0, CGPoint p1);

#ifdef __cplusplus
extern "C" {
#endif

/**
 缩放矩形数值
  
 @param factor 所有数值的倍数
 
 x、y、width、height 都乘以 factor
 */
CGRect BTRectScale(CGRect rect, CGFloat factor);
/**
 返回Rect的中心点
 */
CGPoint BTCenterForRect(CGRect rect);

#ifdef __cplusplus
}
#endif

NS_ASSUME_NONNULL_END
