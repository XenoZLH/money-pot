#include "ledger_dialog.h"

#include <commdlg.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <array>
#include <string>

#include "utils.h"

void RegisterLedgerDialog(flutter::BinaryMessenger* messenger, HWND owner) {
  flutter::MethodChannel<flutter::EncodableValue> channel(
      messenger, "money_pot/files", &flutter::StandardMethodCodec::GetInstance());
  channel.SetMethodCallHandler([owner](const auto& call, auto result) {
    const auto& method = call.method_name();
    const bool open = method == "openJson";
    const bool csv = method == "saveCsv";
    if (!open && !csv && method != "saveJson") {
      result->NotImplemented();
      return;
    }

    std::array<wchar_t, 32768> path{};
    if (!open) {
      SYSTEMTIME now{};
      GetLocalTime(&now);
      swprintf_s(path.data(), path.size(), L"%s-%04d-%02d-%02d.%s",
                 csv ? L"balances" : L"money-pot", now.wYear, now.wMonth,
                 now.wDay, csv ? L"csv" : L"json");
    }
    OPENFILENAMEW dialog{};
    dialog.lStructSize = sizeof(dialog);
    dialog.hwndOwner = owner;
    dialog.lpstrFilter = csv ? L"CSV (*.csv)\0*.csv\0" : L"JSON (*.json)\0*.json\0";
    dialog.lpstrDefExt = csv ? L"csv" : L"json";
    dialog.lpstrFile = path.data();
    dialog.nMaxFile = static_cast<DWORD>(path.size());
    dialog.Flags = OFN_EXPLORER | OFN_NOCHANGEDIR | OFN_PATHMUSTEXIST |
                   (open ? OFN_FILEMUSTEXIST : OFN_OVERWRITEPROMPT);
    if (open ? GetOpenFileNameW(&dialog) : GetSaveFileNameW(&dialog)) {
      result->Success(flutter::EncodableValue(Utf8FromUtf16(path.data())));
    } else if (CommDlgExtendedError() == 0) {
      result->Success();
    } else {
      result->Error("dialog_error", "Windows file dialog failed");
    }
  });
}
