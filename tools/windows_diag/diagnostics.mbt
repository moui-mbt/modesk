///|
extern "C" fn diag_monotonic_ms() -> Double = "modesk_windows_diag_monotonic_ms"

///|
extern "C" fn diag_context_bytes() -> Bytes = "modesk_windows_diag_context"

///|
/// Returns Win32 `GetTickCount64` milliseconds on Windows. The non-Windows
/// compile stub returns 0.0 and explicitly reports that Windows runtime facts
/// were not observed.
pub fn monotonic_ms() -> Double {
  diag_monotonic_ms()
}

///|
/// Snapshot of process, thread, interactive-session, shell, and current-process
/// window facts. The Windows implementation uses Win32 APIs; the non-Windows
/// stub explicitly reports that Windows runtime facts were not observed.
pub fn runtime_context() -> String {
  let bytes = diag_context_bytes()
  if bytes.length() == 0 {
    return "context=unavailable"
  }
  @utf8.decode(bytes[:], ignore_bom=false) catch {
    _ => "context=invalid-utf8"
  }
}
