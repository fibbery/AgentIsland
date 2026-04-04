// When built as part of AgentIslandLib, this file is excluded via conditional compilation.
// The @main entry point lives in AgentIslandApp/AgentIslandApp.swift instead.
#if !AGENTISLAND_LIB
import SwiftUI

@main
struct AgentIslandApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
#endif
