import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

@main
struct TrancaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel()

    var body: some Scene {
        Window("Tranca", id: "main") {
            RootView()
                .id(model.onboarded ? model.lang.rawValue : "onboarding")
                .trancaLocale(model.lang)
                .environment(model)
                .frame(minWidth: 940, minHeight: 660)
                .preferredColorScheme(.dark)
                .onAppear { model.start() }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1040, height: 760)
        .windowResizability(.contentMinSize)

        MenuBarExtra {
            MenuBarView()
                .id(model.lang)
                .trancaLocale(model.lang)
                .environment(model)
                .preferredColorScheme(.dark)
                .onAppear { model.start() }
        } label: {
            Image(nsImage: MenuIcon.image(model.menuMood))
                .accessibilityLabel(L.t(MenuIcon.labelKey(model.menuMood)))
        }
        .menuBarExtraStyle(.window)
    }
}
