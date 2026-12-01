//
//  BTBaseModel.m
//  BearTools
//
//  Created by 李招雄 on 2024/5/11.
//  Copyright © 2024 jhb. All rights reserved.
//

#import "BTBaseModel.h"

@implementation BTBaseModel

- (instancetype)initWithDict:(NSDictionary *)dict {
    if (self = [super init]) {
        [self initProperties];
        if ([dict isKindOfClass:NSDictionary.class]) {
            self.dict = dict;
            [self setValuesForKeysWithDictionary:dict];
        } else {
            self.dict = [NSDictionary dictionary];
        }
    }
    return self;
}

- (void)setNilValueForKey:(NSString *)key {}
- (void)setValue:(id)value forUndefinedKey:(NSString *)key {}

- (void)initProperties {}

@end
