// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DBModuleManage",
    platforms: [.iOS(.v13), .macOS(.v10_15)],
    products: [
        .library(name: "DBModuleManage", targets: ["DBModuleManage"])
    ],
    targets: [
        .target(
            name: "DBModuleManage",
            path: "DBModuleManage/DBModuleManage",
            exclude: [
                "AppDelegate.h", "AppDelegate.m", "Assets.xcassets", "Base.lproj",
                "Info.plist", "main.m", "SceneDelegate.h", "SceneDelegate.m",
                "TestVC.h", "TestVC.m", "ViewController.h", "ViewController.m",
                "Module/DBTestModule.h", "Module/DBTestModule.m",
                "Module/DBUIModule.h", "Module/DBUIModule.m"
            ],
            sources: ["DBModule.m", "MessageBus", "Module/ModuleManager"],
            publicHeadersPath: "include"
        ),
        .testTarget(name: "DBModuleManageCoreTests", dependencies: ["DBModuleManage"])
    ]
)
