import DBModuleManage
import XCTest

private final class Recorder {
    var events: [String] = []
}

private final class RecordingModule: DBModule {
    private var recorder: Recorder? { moduleManage?.context as? Recorder }

    override func run() { recorder?.events.append("run \(identifier!)") }
    override func environmentDidLoad() { recorder?.events.append("ready \(identifier!)") }
    override func onDestroy() { recorder?.events.append("destroy \(identifier!)") }

    override func onReceive(_ message: DBMessage) {
        recorder?.events.append("\(message.messageName) \(identifier!)")
        if message.messageName == "outer", identifier == "first" {
            moduleManage?.messageBusManager.postMessage(withMessageName: "inner")
        }
    }
}

final class ModuleRuntimeTests: XCTestCase {
    func testPrioritiesScenesAndLifecycle() {
        let recorder = Recorder()
        let manager = DBModuleManager(sceneIdentifier: "video", context: recorder)
        manager.registerModule(config("low", .low))
        manager.registerModule(config("normal", .normal))
        manager.registerModule(config("high", .high))
        manager.registerModule(config("voice", .high, scenes: ["voice"]))
        manager.registerModule(config("high", .low))
        manager.installModule()
        manager.installModule()
        manager.notifyEnvironmentReady()
        manager.notifyEnvironmentReady()
        XCTAssertNil(manager.module(withIdentifier: "voice"))
        manager.uninstallModule()
        manager.uninstallModule()

        XCTAssertEqual(recorder.events, [
            "run high", "run normal", "run low",
            "ready high", "ready normal", "ready low",
            "destroy low", "destroy normal", "destroy high"
        ])
    }

    func testRequiredMessageLoadsModuleAndDeliversFirstEvent() {
        let recorder = Recorder()
        let manager = DBModuleManager(sceneIdentifier: nil, context: recorder)
        manager.registerModule(config("lazy", .whenUse, required: ["show"], optional: ["hide"]))
        manager.installModule()
        manager.notifyEnvironmentReady()

        manager.messageBusManager.postMessage(withMessageName: "hide")
        XCTAssertNil(manager.installedModule(withIdentifier: "lazy"))
        manager.messageBusManager.postMessage(withMessageName: "show")
        manager.messageBusManager.postMessage(withMessageName: "hide")
        XCTAssertTrue(manager.installedModule(withIdentifier: "lazy") === manager.module(withIdentifier: "lazy"))
        XCTAssertEqual(recorder.events, ["run lazy", "ready lazy", "show lazy", "hide lazy"])

        manager.uninstallModule()
        manager.messageBusManager.postMessage(withMessageName: "show")
        XCTAssertEqual(recorder.events.last, "destroy lazy")
    }

    func testNestedPostFinishesCurrentDeliveryFirst() {
        let recorder = Recorder()
        let manager = DBModuleManager(sceneIdentifier: nil, context: recorder)
        manager.registerModule(config("first", .high, required: ["outer", "inner"]))
        manager.registerModule(config("second", .high, required: ["outer", "inner"]))
        manager.installModule()
        manager.messageBusManager.postMessage(withMessageName: "outer")

        XCTAssertEqual(recorder.events, [
            "run first", "run second", "outer first", "outer second", "inner first", "inner second"
        ])
    }

    func testUninstallDiscardsPendingModulesAndScheduledBatches() {
        let recorder = Recorder()
        let manager = DBModuleManager(sceneIdentifier: nil, context: recorder)
        manager.loadBatchDelay = 0.01
        manager.registerModule(config("high", .high))
        manager.registerModule(config("normal", .normal, required: ["open"]))
        manager.registerModule(config("lazy", .whenUse, required: ["open"]))
        manager.installModule()
        manager.uninstallModule()

        manager.registerModule(config("next", .whenUse))
        manager.installModule()
        manager.messageBusManager.postMessage(withMessageName: "open")
        XCTAssertNotNil(manager.module(withIdentifier: "next"))
        XCTAssertNil(manager.module(withIdentifier: "normal"))
        XCTAssertNil(manager.module(withIdentifier: "lazy"))

        let delayedBatch = expectation(description: "The old batch has reached its scheduled deadline")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            XCTAssertEqual(recorder.events, ["run high", "destroy high", "run next"])
            delayedBatch.fulfill()
        }
        wait(for: [delayedBatch], timeout: 2)
    }

    func testBackgroundPostDoesNotCrossAnUninstall() {
        let recorder = Recorder()
        let manager = DBModuleManager(sceneIdentifier: nil, context: recorder)
        manager.registerModule(config("old", .whenUse, required: ["open"]))
        let bus = manager.messageBusManager
        let posted = DispatchSemaphore(value: 0)
        DispatchQueue.global().async {
            bus.postMessage(withMessageName: "open")
            posted.signal()
        }
        XCTAssertEqual(posted.wait(timeout: .now() + 2), .success)
        manager.uninstallModule()
        manager.registerModule(config("new", .whenUse, required: ["open"]))

        let checked = expectation(description: "The main queue has processed the old message")
        DispatchQueue.main.async {
            XCTAssertNil(manager.installedModule(withIdentifier: "new"))
            XCTAssertTrue(recorder.events.isEmpty)
            bus.postMessage(withMessageName: "open")
            XCTAssertEqual(recorder.events, ["run new", "open new"])
            checked.fulfill()
        }
        wait(for: [checked], timeout: 2)
    }

    private func config(
        _ identifier: String,
        _ priority: DBModulePriority,
        scenes: Set<String> = [],
        required: [String] = [],
        optional: [String] = []
    ) -> DBModuleConfig {
        let config = DBModuleConfig()
        config.identifier = identifier
        config.moduleClass = RecordingModule.self
        config.priority = priority
        config.sceneIdentifiers = scenes
        config.messages = required
        config.optionalMessages = optional
        return config
    }
}
