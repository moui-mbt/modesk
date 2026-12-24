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
fn config_from_env() -> @app.Config {
  let home = @env.get_env_var("HOME").unwrap_or("/tmp")
  let history_path = @env.get_env_var("MODESK_HISTORY_PATH").unwrap_or(
    home + "/.modesk-clipboard-history.json",
  )
  let poll_ms = env_double("MODESK_CLIPBOARD_POLL_MS").unwrap_or(500.0)
  let history_limit = env_int("MODESK_HISTORY_LIMIT").unwrap_or(16)
  @app.Config::new(
    history_path=history_path,
    poll_ms=poll_ms,
    history_limit=history_limit,
  )
}

///|
fn main {
  let identity = @services.AppIdentity::new(
    logical_id="modesk",
    macos_bundle_id=Some("dev.moui.modesk"),
    windows_aumid=Some("dev.moui.modesk"),
    linux_desktop_id=Some("dev.moui.modesk"),
  )
  let controls = @services.WindowControlSource::new()
  let environment = @platform_host.app_environment(
    desktop_capabilities=@platform_host.linux_desktop_capability_matrix(
      identity=Some(identity),
    ),
    identity=Some(identity),
  )
  let runtime = @runtime.new_program_with_dimensions(
    program=@app.program(
      environment~,
      config=config_from_env(),
      controls~,
      quit=() => {
        @env.exit(0)
      },
    ),
    width=1000.0,
    height=740.0,
  )
  @apphost.run_app("MoDesk", runtime)
    .render_all(@render_skia.from_env(platform=@render_skia.NativeGpuPlatform::Linux))
    .backend(
      @platform_host.entry(
        options=@platform_host.LinuxHostAppOptions::new(
          window_controls=Some(controls),
        ),
      ),
    )
    .run()
}
