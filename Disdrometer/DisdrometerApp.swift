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
    // MenuBarExtra gives us the little menu bar icon + dropdown for free.
    // This is the only "visible" UI surface in the whole app.
    MenuBarExtra {
      MenuBarView(controller: appDelegate.rainController)
    } label: {
      MenuBarIcon(controller: appDelegate.rainController)
    }
    .menuBarExtraStyle(.window)
  }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
  let rainController = RainController()

  func applicationDidFinishLaunching(_ notification: Notification) {
    // Belt-and-suspenders in case Info.plist LSUIElement isn't set yet
    // while you're iterating in Xcode.
    NSApp.setActivationPolicy(.accessory)

    // Shows rain only if it was left on, and watches for screen and
    // system changes from here on.
    rainController.start()
  }

  func applicationWillTerminate(_ notification: Notification) {
    rainController.shutdown()
  }
}
