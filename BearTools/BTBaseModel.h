//
//  BTBaseModel.h
//  BearTools
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface BTBaseModel : NSObject

@property (nonatomic, strong) NSDictionary *dict;

- (instancetype)initWithDict:(nullable NSDictionary *)dict;

- (void)initProps;

@end

NS_ASSUME_NONNULL_END
