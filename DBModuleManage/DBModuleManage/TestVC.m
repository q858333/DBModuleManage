//
//  TestVC.m
//  DBModuleManage
//
//  Created by dengbinOld on 2020/6/3.
//  Copyright © 2020 dengsir. All rights reserved.
//

#import "TestVC.h"
#import "DBModuleManager.h"
#import "DBUIModule.h"
#import "DBTestModule.h"
#import "MessageBusManager.h"
@interface TestVC ()
@property (nonatomic, strong) DBModuleManager *moduleManage;
@end

@implementation TestVC

- (void)viewDidLoad {
    [super viewDidLoad];
    NSLog(@"%@,,,super:%@",self,[super class]);
    self.view.backgroundColor = [UIColor blackColor];
    self.moduleManage = [[DBModuleManager alloc] initWithSceneIdentifier:@"demo" context:nil];
    self.moduleManage.viewController = self;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];

    // 页面每次进入时重新注册。上一次退出时已清空模块和配置。
    DBModuleConfig *uiConfig = [[DBModuleConfig alloc] init];
    uiConfig.moduleClass = DBUIModule.class;
    uiConfig.identifier = @"DBModuleUI";
    uiConfig.priority = DBModulePriorityNormal;
    [self.moduleManage registerModule:uiConfig];

    // 测试模块等待按钮发出的必需消息，收到后才创建。
    DBModuleConfig *testConfig = [[DBModuleConfig alloc] init];
    testConfig.moduleClass = DBTestModule.class;
    testConfig.identifier = @"DBModuleTest";
    testConfig.priority = DBModulePriorityWhenUse;
    testConfig.messages = @[@"hhh"];
    [self.moduleManage registerModule:testConfig];

    [self.moduleManage installModule];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    // 页面显示后通知模块，依赖宿主视图的初始化可在此时执行。
    [self.moduleManage notifyEnvironmentReady];
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    [self.moduleManage uninstallModule];
}

/*
#pragma mark - Navigation

// In a storyboard-based application, you will often want to do a little preparation before navigation
- (void)prepareForSegue:(UIStoryboardSegue *)segue sender:(id)sender {
    // Get the new view controller using [segue destinationViewController].
    // Pass the selected object to the new view controller.
}
*/

@end
