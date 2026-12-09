//
//  DBModuleManage.h
//  ModuleManage
//
//  Created by dengbinOld on 2020/6/1.
//  Copyright © 2020 dengsir. All rights reserved.
//

#import <Foundation/Foundation.h>
#import "DBModuleConfig.h"
#import "../../MessageBus/MessageBusManager.h"

@class DBModule, UIViewController;

NS_ASSUME_NONNULL_BEGIN

/// 每个宿主或场景使用独立的管理器。管理器接口在主线程调用。
@interface DBModuleManager : NSObject

/// 管理器默认创建独立总线。可以在装载模块前更换。
@property (nonatomic, strong) MessageBusManager *messageBusManager;
/// iOS 宿主可传入页面控制器供模块访问。
@property (nonatomic, weak, nullable) UIViewController *viewController;
@property (nonatomic, copy, readonly, nullable) NSString *sceneIdentifier;
/// 管理器持有的宿主上下文，可用于向模块提供共享数据或服务。
@property (nonatomic, strong, readonly, nullable) id context;
/// 预装载批次之间的间隔，单位为秒。请在安装前设置，默认为 0。
@property (nonatomic) NSTimeInterval loadBatchDelay;

- (instancetype)initWithSceneIdentifier:(nullable NSString *)sceneIdentifier
                                context:(nullable id)context NS_DESIGNATED_INITIALIZER;
- (instancetype)init;

/// 注册时复制配置，并按当前场景筛选。相同标识只接受首个有效配置。
- (void)registerModule:(DBModuleConfig *)module;
/// 总线投递前调用，装载将该消息声明为必需消息的待加载模块。
- (void)checkRegisterModuleWithMessage:(NSString *)messageName;

/// 开始按优先级预装载模块。
- (void)installModule;
/// 通知模块宿主环境已就绪。之后装载的模块也会收到就绪回调。
- (void)notifyEnvironmentReady;
/// 清除订阅和待装载配置，按装载的逆序销毁实例。复用时需重新注册。
- (void)uninstallModule;

/// 按标识取模块。已注册且尚未装载时，立即尝试装载。
- (nullable DBModule *)moduleWithIdentifier:(NSString *)identifier;
/// 查询已装载且未处于初始化回调中的模块。
- (nullable DBModule *)installedModuleWithIdentifier:(NSString *)identifier;

@end

NS_ASSUME_NONNULL_END
