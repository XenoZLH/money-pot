import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private var window: MainFlutterWindow?

  static func main() {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.regular)
    withExtendedLifetime(delegate) {
      app.run()
    }
  }

  override func applicationDidFinishLaunching(_ notification: Notification) {
    let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
      ?? "Money Pot"
    let applicationMenu = NSMenu(title: appName)
    applicationMenu.addItem(
      withTitle: "Quit \(appName)", action: #selector(NSApplication.terminate(_:)),
      keyEquivalent: "q")
    let editMenu = NSMenu(title: "Edit")
    editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
    editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
    editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
    editMenu.addItem(
      withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
    let menuBar = NSMenu()
    for menu in [applicationMenu, editMenu] {
      let item = NSMenuItem()
      item.submenu = menu
      menuBar.addItem(item)
    }
    NSApp.mainMenu = menuBar

    let mainWindow = MainFlutterWindow()
    mainWindow.title = appName
    window = mainWindow
    mainFlutterWindow = mainWindow
    mainWindow.makeKeyAndOrderFront(nil)
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
