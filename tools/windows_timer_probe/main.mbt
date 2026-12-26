///|
// Reproduce the pinned MoUI 0.11.3 Windows timer FFI declaration and symbol
// without touching MoUI. The public path exercises `windows_timer_source()`;
// the raw path also exposes the returned handle/nonzero state.
#borrow(call_closure)
#owned(tick)
extern "C" fn raw_timer_start(
  call_closure : FuncRef[(() -> Unit) -> Unit],
  interval_ms : Double,
  tick : () -> Unit,
) -> UInt64 = "moui_windows_timer_start"

///|
extern "C" fn raw_timer_cancel(handle : UInt64) -> Unit = "moui_windows_timer_cancel"

///|
extern "C" fn timer_probe_is_windows() -> Int32 = "modesk_timer_probe_is_windows"

///|
extern "C" fn mark_public_tick() -> Unit = "modesk_timer_probe_mark_public_tick"

///|
extern "C" fn mark_raw_tick() -> Unit = "modesk_timer_probe_mark_raw_tick"

///|
extern "C" fn public_ticks() -> Int32 = "modesk_timer_probe_public_ticks"

///|
extern "C" fn raw_ticks() -> Int32 = "modesk_timer_probe_raw_ticks"

///|
extern "C" fn reset_public_ticks() -> Unit = "modesk_timer_probe_reset_public_ticks"

///|
extern "C" fn reset_raw_ticks() -> Unit = "modesk_timer_probe_reset_raw_ticks"

///|
fn probe_int_env(
  name : String,
  fallback~ : Int32,
  minimum~ : Int32,
  maximum~ : Int32,
) -> Int32 {
  let parsed : Int32? = match @env.get_env_var(name) {
    Some(value) => Some(@strconv.parse_int(value)) catch { _ => None }
    None => None
  }
  let value = parsed.unwrap_or(fallback)
  if value < minimum {
    minimum
  } else if value > maximum {
    maximum
  } else {
    value
  }
}

///|
fn probe_mode() -> String {
  match @env.get_env_var("MODESK_TIMER_PROBE_MODE").unwrap_or("both") {
    "raw" => "raw"
    "public" => "public"
    _ => "both"
  }
}

///|
async fn run_raw(interval_ms : Int32, delay_ms : Int32) -> Unit {
  reset_raw_ticks()
  let started_ms = @windows_diag.monotonic_ms()
  let handle = raw_timer_start(
    fn(callback) { callback() },
    interval_ms.to_double(),
    () => mark_raw_tick(),
  )
  let start_elapsed_ms = @windows_diag.monotonic_ms() - started_ms
  println(
    "MODESK_WINDOWS_TIMER_PROBE path=raw;start_handle_nonzero=" +
    (handle != 0).to_string() +
    ";start_handle_value=" +
    handle.to_string() +
    ";start_elapsed_ms=" +
    start_elapsed_ms.to_int().to_string(),
  )
  @async.sleep(delay_ms)
  let ticks = raw_ticks()
  let elapsed_ms = @windows_diag.monotonic_ms() - started_ms
  let cancel_called = if handle == 0 || ticks > 0 {
    raw_timer_cancel(handle)
    true
  } else {
    false
  }
  println(
    "MODESK_WINDOWS_TIMER_PROBE path=raw;result_ticks=" +
    ticks.to_string() +
    ";elapsed_ms=" +
    elapsed_ms.to_int().to_string() +
    ";cancel_called=" +
    cancel_called.to_string() +
    ";cancel_reason=" +
    (if handle == 0 {
      "null-handle"
    } else if ticks > 0 {
      "timer-observed"
    } else {
      "nonzero-handle-zero-ticks-skipped-dereference"
    }),
  )
}

///|
async fn run_public(interval_ms : Int32, delay_ms : Int32) -> Unit {
  reset_public_ticks()
  let started_ms = @windows_diag.monotonic_ms()
  let source = @platform_host.windows_timer_source()
  let subscription = source.subscription(interval_ms=interval_ms.to_double(), map=_frame => {
    mark_public_tick()
  })
  let runtime_sources = subscription.runtime_sources()
  if runtime_sources.length() == 0 {
    println(
      "MODESK_WINDOWS_TIMER_PROBE path=public;result=no-runtime-source;ticks=0;cancel_returned_some=false",
    )
    return
  }
  let cleanup = runtime_sources[0].start(_ => ())
  let cleanup_returned = cleanup is Some(_)
  @async.sleep(delay_ms)
  let ticks = public_ticks()
  let elapsed_ms = @windows_diag.monotonic_ms() - started_ms
  match cleanup {
    Some(cancel) => cancel()
    None => ()
  }
  @async.sleep(500)
  let post_cancel_ticks = public_ticks()
  println(
    "MODESK_WINDOWS_TIMER_PROBE path=public;cleanup_returned_some=" +
    cleanup_returned.to_string() +
    ";result_ticks=" +
    ticks.to_string() +
    ";elapsed_ms=" +
    elapsed_ms.to_int().to_string() +
    ";post_cancel_ticks=" +
    post_cancel_ticks.to_string(),
  )
}

///|
async fn main {
  let delay_ms = probe_int_env(
    "MODESK_TIMER_PROBE_DELAY_MS",
    fallback=3000,
    minimum=0,
    maximum=10000,
  )
  let interval_ms = probe_int_env(
    "MODESK_TIMER_PROBE_INTERVAL_MS",
    fallback=250,
    minimum=10,
    maximum=10000,
  )
  let mode = probe_mode()
  if timer_probe_is_windows() == 0 {
    println(
      "MODESK_WINDOWS_TIMER_PROBE version=1 platform=non-windows-native-build;windows_runtime_observed=false;mode=" +
      mode +
      ";delay_ms=" +
      delay_ms.to_string() +
      ";interval_ms=" +
      interval_ms.to_string() +
      ";reason=compile-stub-does-not-run-moui-windows-timer",
    )
    return
  }
  println(
    "MODESK_WINDOWS_TIMER_PROBE version=1 platform=windows;mode=" +
    mode +
    ";delay_ms=" +
    delay_ms.to_string() +
    ";interval_ms=" +
    interval_ms.to_string() +
    ";context=" +
    @windows_diag.runtime_context(),
  )
  if mode == "raw" || mode == "both" {
    run_raw(interval_ms, delay_ms)
  }
  if mode == "public" || mode == "both" {
    run_public(interval_ms, delay_ms)
  }
}
