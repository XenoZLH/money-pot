import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers

class MainFlutterWindow: NSWindow {
  init() {
    super.init(
      contentRect: NSRect(x: 0, y: 0, width: 1280, height: 720),
      styleMask: [.titled, .closable, .miniaturizable, .resizable],
      backing: .buffered,
      defer: false
    )
    isReleasedWhenClosed = false

    let controller = FlutterViewController()
    let windowFrame = frame
    contentViewController = controller
    setFrame(windowFrame, display: true)
    center()
    RegisterGeneratedPlugins(registry: controller)
    let dialogs = FlutterMethodChannel(
      name: "money_pot/files", binaryMessenger: controller.engine.binaryMessenger)
    dialogs.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      self.chooseLedgerFile(method: call.method, result: result)
    }
  }

  private func chooseLedgerFile(method: String, result: @escaping FlutterResult) {
    let panel: NSSavePanel
    switch method {
    case "openJson":
      let open = NSOpenPanel()
      open.canChooseFiles = true
      open.canChooseDirectories = false
      open.allowsMultipleSelection = false
      open.allowedContentTypes = [.json]
      panel = open
    case "saveJson", "saveCsv":
      let isCsv = method == "saveCsv"
      let save = NSSavePanel()
      save.allowedContentTypes = [isCsv ? .commaSeparatedText : .json]
      save.canCreateDirectories = true
      let date = DateFormatter()
      date.locale = Locale(identifier: "en_US_POSIX")
      date.dateFormat = "yyyy-MM-dd"
      let prefix = isCsv ? "balances" : "money-pot"
      let fileExtension = isCsv ? "csv" : "json"
      save.nameFieldStringValue = "\(prefix)-\(date.string(from: Date())).\(fileExtension)"
      panel = save
    default:
      result(FlutterMethodNotImplemented)
      return
    }

    panel.beginSheetModal(for: self) { response in
      result(response == .OK ? panel.url?.path : nil)
    }
  }
}
