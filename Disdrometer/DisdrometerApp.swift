//
//  DisdrometerApp.swift
//  Disdrometer
//
//  Entry point for the menu-bar-only rain overlay app. The app deliberately
//  uses an accessory activation policy so it stays out of the Dock and exists
//  as a small menu-bar agent.
//
//  Created by Dylan Fraser on 6/17/26.
//

import SwiftUI

@main
struct DisdrometerApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

  var body: some Scene {
    Settings { EmptyView() }
  }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
  let rainController = RainController()
  private var statusMenu: StatusMenu?

  func applicationDidFinishLaunching(_ notification: Notification) {
    // Belt-and-suspenders in case Info.plist LSUIElement isn't set yet
    // while you're iterating in Xcode.
    NSApp.setActivationPolicy(.accessory)

    // Shows rain only if it was left on, and watches for screen and
    // system changes from here on.
    statusMenu = StatusMenu(controller: rainController)
    rainController.start()
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    statusMenu?.show()
    return true
  }

  func applicationWillTerminate(_ notification: Notification) {
    rainController.shutdown()
  }
}
