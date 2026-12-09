//
//  MessageBusManager.h
//  CustomNotification
//
//  Created by dengbinOld on 2020/4/8.
//  Copyright © 2020 DengBin. All rights reserved.
//

#import <Foundation/Foundation.h>

@class DBModuleManager;

typedef NS_ENUM(NSInteger, ObserverEcuteThreadMode) {
    ObserverEcuteThreadModeCurrent = 0, // 在当前投递线程执行。
    ObserverEcuteThreadModeMain = 1, // 在主线程执行。
};

NS_ASSUME_NONNULL_BEGIN

@interface MessageBusManager : NSObject

@property (atomic, weak, nullable) DBModuleManager *moduleManager;

/// 全局共享总线。宿主范围内的消息使用管理器持有的独立总线。
+ (instancetype)shareMessageManager;
/// 注册弱引用监听者。优先级越高越早收到消息，同优先级按注册顺序投递。
- (void)addAppObserver:(NSObject *)observer
           messageName:(NSString *)messageName
              selector:(SEL)selector
              priority:(NSInteger)priority
      excuteThreadMode:(NSInteger)excuteThreadMode;
/// 取消该监听者的所有订阅。
- (void)removeObserver:(NSObject *)observer;

/// 关联模块管理器后，消息在主线程投递，后台发送的消息异步入队。
- (void)postMessageWithMessageName:(NSString *)messageName;
- (void)postMessageWithMessageName:(NSString *)messageName data:(nullable id)data;
/// 兼容旧调用。新增订阅时已维护优先级顺序。
- (void)sortObserver;

@end

NS_ASSUME_NONNULL_END
