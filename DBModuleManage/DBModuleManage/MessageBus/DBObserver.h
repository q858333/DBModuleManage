//
//  DBObserver.h
//  CustomNotification
//
//  Created by dengbinOld on 2020/4/8.
//  Copyright © 2020 DengBin. All rights reserved.
//

#import "MessageBusManager.h"

NS_ASSUME_NONNULL_BEGIN

@interface DBObserver : NSObject

@property (atomic, weak, nullable) NSObject *observer;
@property (nonatomic) SEL selector;
@property (nonatomic) NSInteger priority;
@property (nonatomic) ObserverEcuteThreadMode excuteThreadMode;

@end

NS_ASSUME_NONNULL_END
