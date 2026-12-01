//
//  BTHandwriteView.h
//  BTHandwrite
//
//  Created by 李招雄 on 2024/6/11.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, BTHandwriteSizeFlag) {
    BTHandwriteSizeFlagWriting, // 笔迹大小
    BTHandwriteSizeFlagCanvas, // 画布大小
};

@protocol BTHandwriteViewProtocol <NSObject>

@optional
- (NSString *)accessibilityTipsWhenSlideOut;
- (NSString *)accessibilityTipsWhenSlideIn;

@end

@interface BTHandwriteView : UIView

/**
 画笔颜色
 
 默认黑色
 */
@property (nonatomic, strong) UIColor *strokeColor;
/**
 笔迹大小
 
 默认4
 */
@property (nonatomic, assign) CGFloat strokeWidth;
@property (nonatomic, weak) id<BTHandwriteViewProtocol> delegate;

// 擦除全部笔画
- (void)erase;
// 生成图片
- (nullable UIImage *)generateImageWithFlag:(BTHandwriteSizeFlag)flag;

@end

NS_ASSUME_NONNULL_END
