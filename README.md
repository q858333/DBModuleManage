# DBModuleManage

DBModuleManage 是一个 Objective-C 模块运行时，可供 iOS 和 macOS 项目使用。它提供按场景注册、分优先级装载、事件触发懒加载和模块生命周期。核心只依赖 Foundation，仓库中的 iOS 示例展示如何把模块接入页面。

## 集成

每个 target 选择一种方式引入 DBModuleManage。

### Swift Package Manager

1. 在 Xcode 中打开使用方项目，选择 **File → Add Package Dependencies… → Add Local…**。
2. 选择 DBModuleManage 仓库根目录，其中包含 [Package.swift](Package.swift)。
3. 将 `DBModuleManage` 产品添加到需要使用的 target。

使用远程 Swift Package 时，可在仓库发布版本标签后，通过同一菜单输入仓库 URL 并选择版本。

### CocoaPods（本地 Pod）

在使用方项目的 `Podfile` 中，将依赖添加到对应的 target。下面假设使用方项目和 DBModuleManage 仓库位于同一父目录。

```ruby
target 'YourApp' do
  pod 'DBModuleManage', :path => '../DBModuleManage', :modular_headers => true
end
```

将 `YourApp` 换成实际的 target 名称。`:path` 支持绝对路径，也支持相对于 `Podfile` 的路径，指向包含 [DBModuleManage.podspec](DBModuleManage.podspec) 的目录。

在 `Podfile` 所在目录运行 `pod install`。如果项目用 Bundler 管理 CocoaPods，则运行 `bundle exec pod install`。安装后打开使用方项目的 `.xcworkspace`。

### 导入模块

两种方式使用相同的模块名。

- Objective-C 使用 `@import DBModuleManage;`
- Swift 使用 `import DBModuleManage`

## 页面接入

```objc
@import DBModuleManage;

@interface CommentsModule : DBModule
@end

@implementation CommentsModule

- (void)onReceiveMessage:(DBMessage *)message {
    // 根据 message.data 更新评论面板。
}

- (void)onDestroy {
    // 移除本模块创建的视图，取消本模块发起的请求。
}

@end

// 为每个页面或业务会话持有一个管理器。
DBModuleManager *manager = [[DBModuleManager alloc] initWithSceneIdentifier:@"video"
                                                                  context:nil];
DBModuleConfig *comments = [[DBModuleConfig alloc] init];
comments.identifier = @"comments";
comments.moduleClass = CommentsModule.class;
comments.priority = DBModulePriorityWhenUse;
comments.sceneIdentifiers = [NSSet setWithArray:@[@"video", @"audio"]];
comments.messages = @[@"comments.open"];
comments.optionalMessages = @[@"comments.close"];

[manager registerModule:comments];
[manager installModule];

// 等待宿主视图和共享数据就绪。
[manager notifyEnvironmentReady];

// 必需消息先装载模块，再把本条消息交给模块。
[manager.messageBusManager postMessageWithMessageName:@"comments.open" data:nil];

// 页面退出或会话结束。
[manager uninstallModule];
```

- `run` 在模块实例成功装载时执行一次。`environmentDidLoad` 在宿主调用 `notifyEnvironmentReady` 后执行一次，之后装载的模块也会收到该回调。需要宿主环境的操作应等到此回调，或由宿主在就绪后发送相应业务事件。
- 高、普通、低优先级按顺序预装载，同批按注册顺序执行。`loadBatchDelay` 可在安装前设置，用于延后后续批次。按需模块由必需消息或 `moduleWithIdentifier:` 装载。`installedModuleWithIdentifier:` 只查询已装载的实例。可选消息只投递给已装载的订阅者。
- 管理器 API 在主线程调用。管理器拥有独立总线，后台发来的消息会异步投递到主线程。宿主负责持有管理器，结束时调用 `uninstallModule`，这会移除订阅、按逆安装顺序销毁模块和丢弃待加载配置。复用管理器时需要重新注册。
- `context` 可传入共享数据或服务。iOS 宿主也可通过弱引用 `viewController` 向模块提供页面。媒体播放、推流、IM 和小窗由宿主接入，可通过自己的事件和模块实现对接。

## 验证

在 macOS 上从仓库根目录执行 `swift test`。iOS 示例可在 Xcode 打开 `DBModuleManage/DBModuleManage.xcodeproj`，运行后点击示例页面的红色按钮触发懒加载。
