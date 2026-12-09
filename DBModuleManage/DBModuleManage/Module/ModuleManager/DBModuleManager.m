//
//  DBModuleManage.m
//  ModuleManage
//
//  Created by dengbinOld on 2020/6/1.
//  Copyright © 2020 dengsir. All rights reserved.
//

#import "DBModuleManager.h"
#import "../../DBModule.h"

@interface DBModule (DBModuleManagerAccess)
- (void)setIdentifier:(NSString *)identifier;
@end

@interface MessageBusManager (DBModuleManagerAccess)
- (void)invalidateManagedMessages;
@end

@interface DBModuleManager ()
@property (nonatomic, strong) NSMutableArray<DBModuleConfig *> *pendingModules;
@property (nonatomic, strong) NSMutableDictionary<NSString *, DBModule *> *installedModules;
@property (nonatomic, strong) NSMutableArray<DBModule *> *installationOrder;
@property (nonatomic, strong) NSMutableSet<DBModule *> *initializingModules;
@property (nonatomic, strong) NSMutableSet<DBModule *> *readyModules;
@property (nonatomic) BOOL didInstall;
@property (nonatomic) BOOL environmentReady;
@property (nonatomic) BOOL uninstalling;
// 卸载时递增，使尚未执行的旧批次失效。
@property (nonatomic) NSUInteger generation;
@end

@implementation DBModuleManager

@synthesize messageBusManager = _messageBusManager;

- (instancetype)init {
    return [self initWithSceneIdentifier:nil context:nil];
}

- (instancetype)initWithSceneIdentifier:(NSString *)sceneIdentifier context:(id)context {
    self = [super init];
    if (self) {
        _sceneIdentifier = [sceneIdentifier copy];
        _context = context;
        _pendingModules = [NSMutableArray array];
        _installedModules = [NSMutableDictionary dictionary];
        _installationOrder = [NSMutableArray array];
        _initializingModules = [NSMutableSet set];
        _readyModules = [NSMutableSet set];
        _messageBusManager = [[MessageBusManager alloc] init];
        _messageBusManager.moduleManager = self;
    }
    return self;
}

- (void)setMessageBusManager:(MessageBusManager *)messageBusManager {
    NSAssert(NSThread.isMainThread, @"Configure the module manager on the main thread");
    if (messageBusManager == _messageBusManager) {
        return;
    }
    if (!messageBusManager || self.didInstall || self.installedModules.count || self.uninstalling ||
        (messageBusManager.moduleManager && messageBusManager.moduleManager != self)) {
        return;
    }
    [_messageBusManager invalidateManagedMessages];
    if (_messageBusManager.moduleManager == self) {
        _messageBusManager.moduleManager = nil;
    }
    _messageBusManager = messageBusManager;
    _messageBusManager.moduleManager = self;
}

- (DBModuleConfig *)pendingConfigForIdentifier:(NSString *)identifier {
    for (DBModuleConfig *config in self.pendingModules) {
        if ([config.identifier isEqualToString:identifier]) {
            return config;
        }
    }
    return nil;
}

- (void)registerModule:(DBModuleConfig *)module {
    NSAssert(NSThread.isMainThread, @"Register modules on the main thread");
    if (self.uninstalling || !module.identifier.length || module.priority > DBModulePriorityWhenUse) {
        return;
    }
    if (module.sceneIdentifiers.count &&
        (!self.sceneIdentifier || ![module.sceneIdentifiers containsObject:self.sceneIdentifier])) {
        return;
    }
    if (self.installedModules[module.identifier] || [self pendingConfigForIdentifier:module.identifier]) {
        return;
    }

    Class moduleClass = module.moduleClass ?: NSClassFromString(module.className ?: @"");
    if (![moduleClass isSubclassOfClass:DBModule.class]) {
        return;
    }
    // 保留注册时的配置，避免调用方后续修改影响待装载模块。
    DBModuleConfig *config = [module copy];
    config.moduleClass = moduleClass;
    [self.pendingModules addObject:config];
    if (self.didInstall && config.priority != DBModulePriorityWhenUse) {
        [self loadModule:config];
    }
}

- (void)installModule {
    NSAssert(NSThread.isMainThread, @"Install modules on the main thread");
    if (self.didInstall || self.uninstalling) {
        return;
    }
    self.didInstall = YES;
    [self loadPriority:DBModulePriorityHigh generation:self.generation];
}

- (void)loadPriority:(DBModulePriority)priority generation:(NSUInteger)generation {
    if (generation != self.generation) {
        return;
    }
    BOOL loaded = NO;
    // 遍历快照，因为装载会从待加载列表移除配置。
    for (DBModuleConfig *config in [self.pendingModules copy]) {
        if (generation != self.generation) {
            return;
        }
        if (config.priority == priority) {
            loaded |= [self loadModule:config] != nil;
        }
    }
    if (priority == DBModulePriorityLow || generation != self.generation) {
        return;
    }
    if (loaded && self.loadBatchDelay > 0) {
        __weak typeof(self) weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(self.loadBatchDelay * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [weakSelf loadPriority:priority - 1 generation:generation];
        });
    } else {
        [self loadPriority:priority - 1 generation:generation];
    }
}

- (DBModule *)loadModule:(DBModuleConfig *)config {
    if (![self.pendingModules containsObject:config]) {
        return nil;
    }
    [self.pendingModules removeObject:config];

    DBModule *module = [[config.moduleClass alloc] init];
    if (!module) {
        return nil;
    }
    module.moduleManage = self;
    [module setIdentifier:config.identifier];
    // 先登记实例，初始化期间暂不通过查询接口把它交给其他模块。
    self.installedModules[config.identifier] = module;
    [self.installationOrder addObject:module];

    [self.initializingModules addObject:module];
    [module run];
    // 模块回调可能触发卸载。继续初始化前检查实例是否仍属于当前会话。
    [self.initializingModules removeObject:module];
    if (self.installedModules[config.identifier] != module) {
        return nil;
    }

    [self makeModuleReady:module];
    if (self.installedModules[config.identifier] != module) {
        return nil;
    }
    // 必需和可选消息可能重复声明，合并后只订阅一次。
    NSOrderedSet<NSString *> *messages =
        [NSOrderedSet orderedSetWithArray:[config.messages arrayByAddingObjectsFromArray:config.optionalMessages]];
    for (NSString *message in messages) {
        [self.messageBusManager addAppObserver:module messageName:message
                                      selector:@selector(onReceiveMessage:)
                                      priority:0 excuteThreadMode:ObserverEcuteThreadModeMain];
    }
    return module;
}

- (void)makeModuleReady:(DBModule *)module {
    if (!self.environmentReady || self.installedModules[module.identifier] != module ||
        [self.initializingModules containsObject:module] || [self.readyModules containsObject:module]) {
        return;
    }
    [self.readyModules addObject:module];
    [self.initializingModules addObject:module];
    [module environmentDidLoad];
    [self.initializingModules removeObject:module];
}

- (void)notifyEnvironmentReady {
    NSAssert(NSThread.isMainThread, @"Mark the environment ready on the main thread");
    if (self.environmentReady || self.uninstalling) {
        return;
    }
    self.environmentReady = YES;
    for (DBModule *module in [self.installationOrder copy]) {
        [self makeModuleReady:module];
    }
}

- (DBModule *)installedModuleWithIdentifier:(NSString *)identifier {
    NSAssert(NSThread.isMainThread, @"Look up modules on the main thread");
    DBModule *module = identifier.length ? self.installedModules[identifier] : nil;
    return module && ![self.initializingModules containsObject:module] ? module : nil;
}

// 保留旧拼写，兼容通过原有选择器查询的调用方。
- (DBModule *)moduleByIdenfiter:(NSString *)identifier {
    return [self moduleWithIdentifier:identifier];
}

- (DBModule *)moduleWithIdentifier:(NSString *)identifier {
    NSAssert(NSThread.isMainThread, @"Look up modules on the main thread");
    if (!identifier.length || self.uninstalling) {
        return nil;
    }
    DBModule *module = self.installedModules[identifier];
    if (module) {
        [self makeModuleReady:module];
        return [self installedModuleWithIdentifier:identifier] == module ? module : nil;
    }
    DBModuleConfig *config = [self pendingConfigForIdentifier:identifier];
    return config ? [self loadModule:config] : nil;
}

- (void)checkRegisterModuleWithMessage:(NSString *)messageName {
    NSAssert(NSThread.isMainThread, @"Load message subscribers on the main thread");
    NSUInteger generation = self.generation;
    for (DBModuleConfig *config in [self.pendingModules copy]) {
        if (generation != self.generation) {
            return;
        }
        if ([config.messages containsObject:messageName]) {
            [self loadModule:config];
        }
    }
}

- (void)uninstallModule {
    NSAssert(NSThread.isMainThread, @"Uninstall modules on the main thread");
    if (self.uninstalling) {
        return;
    }
    self.uninstalling = YES;
    self.generation++;
    self.didInstall = NO;
    self.environmentReady = NO;
    [self.messageBusManager invalidateManagedMessages];

    // 先清除注册表和订阅，避免销毁回调重新触发当前会话的模块。
    NSArray<DBModule *> *modules = [self.installationOrder copy];
    [self.pendingModules removeAllObjects];
    [self.installedModules removeAllObjects];
    [self.installationOrder removeAllObjects];
    [self.initializingModules removeAllObjects];
    [self.readyModules removeAllObjects];
    for (DBModule *module in modules) {
        [self.messageBusManager removeObserver:module];
    }
    for (DBModule *module in modules.reverseObjectEnumerator) {
        [module onDestroy];
        module.moduleManage = nil;
    }
    self.uninstalling = NO;
}

@end
