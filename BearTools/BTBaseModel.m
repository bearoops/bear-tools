//
//  BTBaseModel.m
//  BearTools
//

#import "BTBaseModel.h"

@implementation BTBaseModel

- (instancetype)initWithDict:(NSDictionary *)dict {
    if (self = [super init]) {
        [self initProps];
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

- (void)initProps {}

@end
