//
//  BTBaseModel.h
//  BearTools
//
//  Created by 李招雄 on 2024/5/11.
//  Copyright © 2024 jhb. All rights reserved.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface BTBaseModel : NSObject

@property (nonatomic, strong) NSDictionary *dict;

- (instancetype)initWithDict:(nullable NSDictionary *)dict;

- (void)initProperties;

@end

NS_ASSUME_NONNULL_END
