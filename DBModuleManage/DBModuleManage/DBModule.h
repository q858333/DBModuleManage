//
//  DBModule.h
//  ModuleManage
//
//  Created by dengbinOld on 2020/6/1.
//  Copyright © 2020 dengsir. All rights reserved.
//
#import <Foundation/Foundation.h>
#import "Module/ModuleManager/DBModuleManager.h"
#import "MessageBus/DBMessage.h"

NS_ASSUME_NONNULL_BEGIN

@interface DBModule : NSObject

/// 所属管理器。卸载完成后解除关联。
@property (nonatomic, weak, nullable) DBModuleManager *moduleManage;
/// 管理器在装载时赋予的模块标识。
@property (nonatomic, copy, readonly, nullable) NSString *identifier;

/// 模块装载时调用一次，可用于初始化模块自身的状态。
- (void)run;
/// 宿主环境就绪后调用一次。依赖宿主视图或共享数据的操作可放在这里。
- (void)environmentDidLoad;
/// 模块卸载时调用，用于移除视图、取消任务并释放资源。
- (void)onDestroy;
/// 接收模块在配置中订阅的消息。
- (void)onReceiveMessage:(DBMessage *)message;

@end

NS_ASSUME_NONNULL_END
