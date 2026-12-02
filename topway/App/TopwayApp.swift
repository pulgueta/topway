//
//  topwayApp.swift
//  topway
//
//  Created by Andrés Rodríguez on 1/15/26.
//

import SwiftUI
import UserNotifications

@main
@MainActor
struct TopwayApp: App {
    @State private var appState = AppState()
    /// `true` after the welcome window showed one time.
    @AppStorage(WelcomeView.shownKey) private var isWelcomeShown = false
    /// The notification center keeps a weak reference, so the app keeps this one.
    private let notificationPresenter = NotificationPresenter()
    #if DIRECT_DISTRIBUTION
        /// Only the direct build has updates. With an update key, the updater starts at launch,
        /// so Sparkle checks on its schedule also while the Settings window is closed.
        @State private var appUpdater = AppUpdater()
    #endif

    init() {
        UNUserNotificationCenter.current().delegate = notificationPresenter
    }

    var body: some Scene {
        MenuBarExtra {
            MainView()
                .environment(appState)
        } label: {
            // The label shows at launch, so the refresh does not wait for the popover.
            MenuBarLabel(health: appState.health)
                .task {
                    await appState.initializeAutoRefresh()
                }
        }
        .menuBarExtraStyle(.window)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Refresh Projects") {
                    Task { await appState.loadProjects() }
                }
                .keyboardShortcut("r", modifiers: .command)
                // A rejected token fails again on each refresh. The error screen offers only
                // Sign in again, and the projects header hides its Refresh button.
                .disabled(!appState.isConfigured || appState.isTokenRejected || appState.isLoading)

                OpenWindowButton(title: "Open Window")
                    .keyboardShortcut("0", modifiers: .command)
            }
        }

        // Topway has no Dock icon and no other window at launch. At the first launch,
        // this window tells the user what Topway does and where the menu bar icon is.
        Window("Welcome to Topway", id: "welcome") {
            WelcomeView()
        }
        .defaultLaunchBehavior(isWelcomeShown ? .suppressed : .presented)
        .restorationBehavior(.disabled)
        .windowResizability(.contentSize)
        // The stone ground fills the window, so the window has no title bar. The user can
        // move the window with a drag on its background.
        .windowStyle(.hiddenTitleBar)
        .windowBackgroundDragBehavior(.enabled)

        // A standard window with a sidebar, for more space than the menu bar window. It opens
        // only from the menu bar window or with ⌘0, never at launch. Topway keeps no Dock icon.
        Window("Topway", id: TopwayWindow.id) {
            TopwayWindow()
                .environment(appState)
        }
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        .defaultSize(width: Layout.topwayWindowWidth, height: Layout.topwayWindowHeight)
        .windowResizability(.contentMinSize)

        // Native preferences window (⌘, is added automatically).
        Settings {
            SettingsView()
                .environment(appState)
                #if DIRECT_DISTRIBUTION
                    .environment(appUpdater)
                #endif
        }
    }
}
