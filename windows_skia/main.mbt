///|
fn env_int(name : String) -> Int32? {
  match @env.get_env_var(name) {
    Some(value) => Some(@strconv.parse_int(value)) catch { _ => None }
    None => None
  }
}

///|
fn env_double(name : String) -> Double? {
  match @env.get_env_var(name) {
    Some(value) => Some(@strconv.parse_double(value)) catch { _ => None }
    None => None
  }
}

///|
fn tray_diagnostic_enabled() -> Bool {
  match @env.get_env_var("MODESK_TRAY_DIAGNOSTIC") {
    Some(value) => value == "1"
    None => false
  }
}

///|
fn config_from_env(tray_diagnostic : Bool) -> @app.Config {
  let history_path = @env.get_env_var("MODESK_HISTORY_PATH").unwrap_or(
    "modesk-clipboard-history.json",
  )
  let poll_ms = env_double("MODESK_CLIPBOARD_POLL_MS").unwrap_or(500.0)
  let history_limit = env_int("MODESK_HISTORY_LIMIT").unwrap_or(16)
  @app.Config::new(history_path~, poll_ms~, history_limit~, tray_diagnostic~)
}

///|
async fn main {
  let identity = @services.AppIdentity::new(
    logical_id="modesk",
    macos_bundle_id=Some("dev.moui.modesk"),
    windows_aumid=Some("dev.moui.modesk"),
    linux_desktop_id=Some("dev.moui.modesk"),
  )
  let controls = @services.WindowControlSource::new()
  // Share one ClipboardChangeEventSource between app_environment (which
  // installs the Win32 AddClipboardFormatListener) and the app program, so
  // clipboard-change subscriptions see the installed source instead of the
  // per-environment default. Both are built before the runtime exists, so
  // installation happens on the main thread before the event loop starts.
  let clipboard_events = @services.ClipboardChangeEventSource::new()
  // Share one hosted quit source between the app environment and Windows host
  // options. The host owns lifecycle exit; the app only records intent.
  let quit_intent = @services.QuitIntentSource::new()
  let tray_diagnostic = tray_diagnostic_enabled()
  let diagnostics = if tray_diagnostic {
    Some(
      @app.TrayDiagnostics::new(
        clock=Some(@windows_diag.monotonic_ms),
        context_provider=Some(@windows_diag.runtime_context),
      ),
    )
  } else {
    None
  }
  let environment = @platform_host.app_environment(
    desktop_capabilities=@platform_host.windows_desktop_capability_matrix(
      identity=Some(identity),
    ),
    clipboard_events=Some(clipboard_events),
    quit_intent=Some(quit_intent),
    identity=Some(identity),
  )
  let runtime = @runtime.new_program_with_dimensions(
    program=@app.program(
      environment~,
      config=config_from_env(tray_diagnostic),
      controls~,
      quit=() => {
        @env.exit(0)
      },
      tray_diagnostics=diagnostics,
    ),
    width=1000.0,
    height=800.0,
  )
  let first_frame_seen = Ref(false)
  let on_frame_presented = match diagnostics {
    Some(value) =>
      Some(() => {
        first_frame_seen.val = true
        ignore(value.fire())
      })
    None => None
  }
  let pump_tick = match diagnostics {
    Some(value) =>
      Some(async fn() {
        @async.sleep(0)
        if first_frame_seen.val {
          ignore(value.fire())
        }
        false
      })
    None => None
  }
  let builder = @apphost.run_app("MoDesk", runtime)
    .render_all(@render_skia.from_env(platform=@render_skia.NativeGpuPlatform::Windows))
    .backend(
      @platform_host.entry(
        options=@platform_host.WindowsHostAppOptions::new(
          window_controls=Some(controls),
          quit_intent=Some(quit_intent),
          on_frame_presented~,
          pump_tick~,
        ),
      ),
    )
  if tray_diagnostic {
    builder.run_async_pump(frame_interval_ms=8)
    println(
      "MODESK_DIAG host_run_returned timestamp_ms=" +
      @windows_diag.monotonic_ms().to_int().to_string() +
      " context=" +
      @windows_diag.runtime_context(),
    )
  } else {
    builder.run()
  }
}
