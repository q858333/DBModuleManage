//
//  DBMessage.h
//  CustomNotification
//
//  Created by dengbinOld on 2020/4/8.
//  Copyright © 2020 DengBin. All rights reserved.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface DBMessage : NSObject
/// 消息附带的业务数据，可以为空。
@property (nonatomic, strong, nullable) id data;
/// 订阅和分发时匹配的消息名称。
@property (nonatomic, copy)NSString  *messageName;

@end

NS_ASSUME_NONNULL_END
