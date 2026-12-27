///|
extern "C" fn tray_probe_run_native(delay_ms : Int32) -> Bytes = "modesk_windows_tray_probe_run"

///|
fn probe_delay_ms() -> Int32 {
  let parsed : Int32? = match @env.get_env_var("MODESK_TRAY_PROBE_DELAY_MS") {
    Some(value) => Some(@strconv.parse_int(value)) catch { _ => None }
    None => None
  }
  let delay = parsed.unwrap_or(1200)
  if delay < 0 {
    0
  } else if delay > 10000 {
    10000
  } else {
    delay
  }
}

///|
fn main {
  let delay_ms = probe_delay_ms()
  let bytes = tray_probe_run_native(delay_ms)
  let report = @utf8.decode_lossy(bytes[:], ignore_bom=false)
  if report.trim().to_owned() == "" {
    println(
      "MODESK_WINDOWS_TRAY_PROBE result=no-report bytes=" +
      bytes.length().to_string(),
    )
  } else {
    println(report)
  }
}
