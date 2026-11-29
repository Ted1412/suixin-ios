import SwiftData
import SwiftUI

@main
struct SuiXinApp: App {
    @State private var container = Self.openStore()

    var body: some Scene {
        WindowGroup {
            if let container {
                IdeaHomeView()
                    .modelContainer(container)
                    .tint(.primary)
            } else {
                ContentUnavailableView {
                    Label("暂时无法打开记录", systemImage: "externaldrive.badge.exclamationmark")
                } description: {
                    Text("请重试。已有记录保留在本机。")
                } actions: {
                    Button("重试") { container = Self.openStore() }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
    }

    private static func openStore() -> ModelContainer? {
        var configuration = ModelConfiguration(cloudKitDatabase: .none)
        #if DEBUG
        if let value = ProcessInfo.processInfo.environment["SUIXIN_UI_TEST_STORE"],
           let id = UUID(uuidString: value) {
            let url = FileManager.default.temporaryDirectory.appending(path: "\(id).store")
            configuration = ModelConfiguration(url: url, cloudKitDatabase: .none)
        }
        #endif
        let container = try? ModelContainer(for: Idea.self, configurations: configuration)
        container?.mainContext.autosaveEnabled = false
        return container
    }
}
