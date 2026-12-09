//
//  MessageBusManager.m
//  CustomNotification
//
//  Created by dengbinOld on 2020/4/8.
//  Copyright © 2020 DengBin. All rights reserved.
//

#import "MessageBusManager.h"
#import "DBObserver.h"
#import "DBMessage.h"
#import "../DBModule.h"

@interface MessageBusManager ()
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSMutableArray<DBObserver *> *> *observers;
@property (nonatomic, copy) NSString *deliveryQueueKey;
// 标识当前会话，防止旧会话的排队消息进入新会话。
@property (atomic) NSUInteger managedGeneration;
@end

@implementation MessageBusManager

+ (instancetype)shareMessageManager {
    static MessageBusManager *bus;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        bus = [[MessageBusManager alloc] init];
    });
    return bus;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _observers = [NSMutableDictionary dictionary];
        _deliveryQueueKey = [@"DBModuleManage.delivery." stringByAppendingString:NSUUID.UUID.UUIDString];
    }
    return self;
}

- (void)invalidateManagedMessages {
    self.managedGeneration++;
}

- (void)addAppObserver:(NSObject *)observer
           messageName:(NSString *)messageName
              selector:(SEL)selector
              priority:(NSInteger)priority
      excuteThreadMode:(NSInteger)excuteThreadMode {
    if (!messageName.length || !selector || ![observer respondsToSelector:selector]) {
        return;
    }
    DBObserver *entry = [[DBObserver alloc] init];
    entry.observer = observer;
    entry.selector = selector;
    entry.priority = priority;
    entry.excuteThreadMode = excuteThreadMode;
    @synchronized (self) {
        NSMutableArray<DBObserver *> *entries = self.observers[messageName];
        if (!entries) {
            entries = [NSMutableArray array];
            self.observers[messageName] = entries;
        }
        NSUInteger index = [entries indexOfObjectPassingTest:^BOOL(DBObserver *current, NSUInteger idx, BOOL *stop) {
            return current.priority < priority;
        }];
        [entries insertObject:entry atIndex:index == NSNotFound ? entries.count : index];
    }
}

- (void)removeObserver:(NSObject *)observer {
    @synchronized (self) {
        for (NSString *name in self.observers.allKeys) {
            NSMutableArray<DBObserver *> *entries = self.observers[name];
            NSIndexSet *matches = [entries indexesOfObjectsPassingTest:^BOOL(DBObserver *entry, NSUInteger idx, BOOL *stop) {
                NSObject *target = entry.observer;
                if (!target || target == observer) {
                    // 让已经复制到投递快照中的监听项也失效。
                    entry.observer = nil;
                    return YES;
                }
                return NO;
            }];
            [entries removeObjectsAtIndexes:matches];
            if (!entries.count) {
                [self.observers removeObjectForKey:name];
            }
        }
    }
}

- (void)sortObserver {
    // 保留旧接口。新增订阅时已按优先级插入。
}

- (void)postMessageWithMessageName:(NSString *)messageName {
    [self postMessageWithMessageName:messageName data:nil];
}

- (void)postMessageWithMessageName:(NSString *)messageName data:(id)data {
    if (!messageName.length) {
        return;
    }
    DBMessage *message = [[DBMessage alloc] init];
    message.messageName = messageName;
    message.data = data;

    DBModuleManager *manager = self.moduleManager;
    NSUInteger generation = self.managedGeneration;
    __weak DBModuleManager *weakManager = manager;
    BOOL managed = manager != nil;
    dispatch_block_t delivery = ^{
        DBModuleManager *currentManager = weakManager;
        if (managed && (!currentManager || self.moduleManager != currentManager ||
                        generation != self.managedGeneration)) {
            return;
        }
        // 先装载必需订阅者，再读取监听列表，让它收到触发装载的消息。
        [currentManager checkRegisterModuleWithMessage:message.messageName];
        if (managed && generation != self.managedGeneration) {
            return;
        }
        [self deliverMessage:message];
    };
    if (managed && !NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self enqueueDelivery:delivery];
        });
    } else {
        [self enqueueDelivery:delivery];
    }
}

- (void)enqueueDelivery:(dispatch_block_t)delivery {
    // 回调中新发出的消息排在当前消息之后。调用回调时不持有订阅表的锁。
    NSMutableDictionary *threadState = NSThread.currentThread.threadDictionary;
    NSMutableArray<dispatch_block_t> *queue = threadState[self.deliveryQueueKey];
    if (queue) {
        [queue addObject:delivery];
        return;
    }
    queue = [NSMutableArray arrayWithObject:delivery];
    threadState[self.deliveryQueueKey] = queue;
    @try {
        for (NSUInteger index = 0; index < queue.count; index++) {
            dispatch_block_t next = queue[index];
            next();
        }
    } @finally {
        [threadState removeObjectForKey:self.deliveryQueueKey];
    }
}

- (void)deliverMessage:(DBMessage *)message {
    NSArray<DBObserver *> *entries;
    @synchronized (self) {
        // 复制监听列表后释放锁，允许回调中增删订阅。
        entries = [self.observers[message.messageName] copy];
    }
    for (DBObserver *entry in entries) {
        dispatch_block_t invoke = ^{
            NSObject *target = entry.observer;
            if ([target isKindOfClass:DBModule.class]) {
                DBModule *module = (DBModule *)target;
                DBModuleManager *manager = module.moduleManage;
                if (manager == self.moduleManager && manager &&
                    [manager installedModuleWithIdentifier:module.identifier] != module) {
                    return;
                }
            }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
            [target performSelector:entry.selector withObject:message];
#pragma clang diagnostic pop
        };
        if (entry.excuteThreadMode == ObserverEcuteThreadModeMain && !NSThread.isMainThread) {
            dispatch_async(dispatch_get_main_queue(), invoke);
        } else {
            invoke();
        }
    }
}

@end
