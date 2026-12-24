//
//  BTHandwriteView.m
//  BTHandwrite
//
//  Created by 李招雄 on 2024/6/11.
//

#import "BTHandwriteView.h"
#import "BTGlobalTools.h"
#import <PencilKit/PencilKit.h>

@interface BTHandwriteView ()

@property (nonatomic, assign) CGMutablePathRef strokePath;
// 手指是否滑出画布
@property (nonatomic, assign) BOOL slideOut;

@end

@implementation BTHandwriteView

- (instancetype)initWithFrame:(CGRect)frame {
    if (self = [super initWithFrame:frame]) {
        self.strokePath = CGPathCreateMutable();
        self.strokeColor = UIColor.blackColor;
        self.strokeWidth = 4;
        self.backgroundColor = UIColor.clearColor;
        self.isAccessibilityElement = YES;
        // TODO: 支持配置多语言
        self.accessibilityLabel = @"手写签名区域";
        // 设置无障碍特性
        self.accessibilityTraits = UIAccessibilityTraitAllowsDirectInteraction;
    }
    return self;
}

- (void)dealloc {
    CGPathRelease(_strokePath);
}

- (void)erase {
    self.strokePath = CGPathCreateMutable();
    [self setNeedsDisplay];
}

- (UIImage *)generateImageWithFlag:(BTHandwriteSizeFlag)flag {
    CGRect rect = CGPathGetPathBoundingBox(_strokePath);
    // 超出画布的区域要去除
    rect = CGRectIntersection(rect, self.bounds);
    if (CGRectIsNull(rect)) {
        return nil; // 没有笔迹返回空
    }
    CGSize size;
    switch (flag) {
        case BTHandwriteSizeFlagCanvas: {
            size = self.bounds.size;
            break;
        }
        default: {
            // 在边缘需要扩充笔画厚度
            rect = BTRectExpand(rect, _strokeWidth, _strokeWidth);
            size = rect.size;
            break;
        }
    }
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        switch (flag) {
            case BTHandwriteSizeFlagWriting: {
                // 图片从笔迹的左上角开始
                CGContextTranslateCTM(context.CGContext, -rect.origin.x, -rect.origin.y);
                break;
            }
            default:
                break;
        }
        [self.layer renderInContext:context.CGContext];
    }];
}

// Only override drawRect: if you perform custom drawing.
// An empty implementation adversely affects performance during animation.
- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextSetStrokeColorWithColor(ctx, _strokeColor.CGColor);
    CGContextSetLineWidth(ctx, _strokeWidth);
    CGContextAddPath(ctx, _strokePath);
    CGContextStrokePath(ctx);
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    CGPoint point = [touches.anyObject locationInView:self];
    CGPathMoveToPoint(_strokePath, NULL, point.x, point.y);
    [self setNeedsDisplay];
    self.slideOut = NO;
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    CGPoint point = [touches.anyObject locationInView:self];
    [self addQuadCurve:touches];
    if (CGRectContainsPoint(self.bounds, point)) {
        if (self.slideOut) {
            self.slideOut = NO;
            SEL sel = @selector(accessibilityTipsWhenSlideIn);
            if ([_delegate respondsToSelector:sel]) {
                NSString *tips = [_delegate accessibilityTipsWhenSlideIn];
                UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, tips);
            }
        }
    } else { // 在画板外面
        if (!self.slideOut) {
            self.slideOut = YES;
            SEL sel = @selector(accessibilityTipsWhenSlideOut);
            if ([_delegate respondsToSelector:sel]) {
                NSString *tips = [_delegate accessibilityTipsWhenSlideOut];
                UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, tips);
            }
        }
    }
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self addQuadCurve:touches];
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self addQuadCurve:touches];
}

- (void)addQuadCurve:(NSSet<UITouch *> *)touches {
    UITouch *touch = [touches anyObject];
    CGPoint point = [touch locationInView:self];
    CGPoint previousPoint = [touch previousLocationInView:self];
    CGPoint midPoint = BTPointMiddle(previousPoint, point);
    CGPathAddQuadCurveToPoint(_strokePath, nil, previousPoint.x, previousPoint.y, midPoint.x, midPoint.y);
    [self setNeedsDisplay];
}

@end
