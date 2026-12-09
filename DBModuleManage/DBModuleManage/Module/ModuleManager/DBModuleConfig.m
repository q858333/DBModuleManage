//
//  DBModule.m
//  ModuleManage
//
//  Created by dengbinOld on 2020/6/1.
//  Copyright © 2020 dengsir. All rights reserved.
//

#import "DBModuleConfig.h"

@implementation DBModuleConfig

- (instancetype)init {
    self = [super init];
    if (self) {
        _messages = @[];
        _optionalMessages = @[];
        _sceneIdentifiers = [NSSet set];
    }
    return self;
}

- (NSString *)idenfiter {
    return self.identifier;
}

- (void)setIdenfiter:(NSString *)idenfiter {
    self.identifier = idenfiter;
}

- (id)copyWithZone:(NSZone *)zone {
    DBModuleConfig *copy = [[[self class] allocWithZone:zone] init];
    copy.moduleClass = self.moduleClass;
    copy.className = self.className;
    copy.identifier = self.identifier;
    copy.des = self.des;
    copy.priority = self.priority;
    copy.messages = self.messages;
    copy.optionalMessages = self.optionalMessages;
    copy.sceneIdentifiers = self.sceneIdentifiers;
    return copy;
}

@end
