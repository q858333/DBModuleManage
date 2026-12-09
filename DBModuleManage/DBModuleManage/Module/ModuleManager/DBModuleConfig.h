//
//  DBModule.h
//  ModuleManage
//
//  Created by dengbinOld on 2020/6/1.
//  Copyright © 2020 dengsir. All rights reserved.
//

#import <Foundation/Foundation.h>

// 预装载按高、普通、低的顺序执行，按需模块等待消息或显式查询。
typedef NS_ENUM(NSUInteger, DBModulePriority) {
    DBModulePriorityLow = 0,
    DBModulePriorityNormal = 1,
    DBModulePriorityHigh = 2,
    DBModulePriorityHight = DBModulePriorityHigh, // 兼容原有拼写。
    DBModulePriorityWhenUse = 3,
};

NS_ASSUME_NONNULL_BEGIN

@interface DBModuleConfig : NSObject <NSCopying>

/// 优先传入类引用，使静态链接时能够保留模块实现。
@property (nonatomic, assign, nullable) Class moduleClass;
/// 未设置 moduleClass 时，用类名解析模块类。
@property (nonatomic, copy, nullable) NSString *className;
@property (nonatomic, copy, nullable) NSString *identifier;
@property (nonatomic, copy, nullable) NSString *idenfiter; // 兼容原有属性名。
@property (nonatomic, copy, nullable) NSString *des;
@property (nonatomic, assign) DBModulePriority priority;
/// 必需消息会先触发模块装载，再投递触发装载的这条消息。
@property (nonatomic, copy) NSArray<NSString *> *messages;
/// 可选消息只投递给已装载的模块。
@property (nonatomic, copy) NSArray<NSString *> *optionalMessages;
/// 模块适用的场景标识。为空时适用所有场景。
@property (nonatomic, copy) NSSet<NSString *> *sceneIdentifiers;

@end

NS_ASSUME_NONNULL_END
