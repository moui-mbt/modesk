///|
using @app {
  type Config,
  type Model,
  type Msg,
  update_program,
}

///|
fn collect_effect_messages(effect : @moui.Effect[Msg]) -> Array[Msg] {
  let messages : Array[Msg] = []
  effect.runtime_visit(
    msg => messages.push(msg),
    run => run(msg => messages.push(msg)),
    (_descriptor, run) => run(msg => messages.push(msg)),
    (_descriptor, start) => ignore(start(msg => messages.push(msg))),
  )
  messages
}

///|
fn apply_effect(
  model : Model,
  effect : @moui.Effect[Msg],
  fake : @services.FakeAppServices,
  controls : @services.WindowControlSource,
  quit : () -> Unit,
) -> Model {
  let mut current = model
  for msg in collect_effect_messages(effect) {
    let (next, followup) = update_program(
      current,
      msg,
      fake.services(),
      controls,
      quit,
    )
    current = apply_effect(next, followup, fake, controls, quit)
  }
  current
}

///|
fn dispatch(
  model : Model,
  msg : Msg,
  fake : @services.FakeAppServices,
  controls : @services.WindowControlSource,
  quit : () -> Unit,
) -> Model {
  let (next, effect) = update_program(
    model,
    msg,
    fake.services(),
    controls,
    quit,
  )
  apply_effect(next, effect, fake, controls, quit)
}

///|
test "config clamps poll interval and history limit" {
  let config = Config::new(poll_ms=10.0, history_limit=0)
  assert_eq(config.poll_ms, 100.0)
  assert_eq(config.history_limit, 1)
  let upper = Config::new(poll_ms=9999.0, history_limit=999)
  assert_eq(upper.poll_ms, 5000.0)
  assert_eq(upper.history_limit, 64)
}

///|
test "clipboard change persists bounded JSON history and sends notification" {
  let fake = @services.FakeAppServices::new()
  fake.set_text_file("history.json", "missing")
  ignore(fake.services().clipboard().write_text("alpha").start(_ => ()))
  let controls = @services.WindowControlSource::new()
  controls.set_capabilities(@services.WindowControlCapabilities::all())
  let config = Config::new(
    history_path="history.json",
    poll_ms=500.0,
    history_limit=2,
  )
  let model = dispatch(
    Model::new(config=config),
    PollClipboard,
    fake,
    controls,
    () => (),
  )
  assert_eq(model.history, ["alpha"])
  assert_eq(model.sequence, 1)
  assert_eq(model.clipboard_status, "Changed: captured clipboard text")
  assert_eq(model.notification_status, "Delivered: modesk-clipboard-1")
  assert_true(fake.notification("modesk-clipboard-1") is Some(_))
  let read_result : Ref[@services.ServiceTaskResult[String]?] = Ref(None)
  ignore(
    fake.services().files().read_text("history.json").start(result => {
      read_result.val = Some(result)
    }),
  )
  match read_result.val {
    Some(Success(text)) =>
      match @app.decode_history(text) {
        Some(snapshot) => assert_eq(snapshot.entries, ["alpha"])
        None => fail("expected persisted history JSON to decode")
      }
    _ => fail("expected persisted history file to be readable")
  }
}

///|
test "clipboard change event captures text without a timer poll" {
  let fake = @services.FakeAppServices::new()
  fake.set_text_file("history.json", "missing")
  let controls = @services.WindowControlSource::new()
  controls.set_capabilities(@services.WindowControlCapabilities::all())
  let config = Config::new(
    history_path="history.json",
    poll_ms=500.0,
    history_limit=2,
  )
  let event = @services.ClipboardChangeEvent::new(
    kind=@services.ClipboardChangeKind::Text,
    text=Some("event-token"),
  )
  let model = dispatch(
    Model::new(config=config),
    ClipboardChanged(event),
    fake,
    controls,
    () => (),
  )
  assert_eq(model.history, ["event-token"])
  assert_eq(model.sequence, 1)
  assert_eq(model.clipboard_status, "Changed: captured clipboard text")
  assert_eq(model.notification_status, "Delivered: modesk-clipboard-1")
  let duplicate = dispatch(
    model,
    ClipboardChanged(event),
    fake,
    controls,
    () => (),
  )
  assert_eq(duplicate.history, ["event-token"])
  assert_eq(duplicate.sequence, 1)
}

///|
test "clipboard history click writes text back and updates the model" {
  let fake = @services.FakeAppServices::new()
  let controls = @services.WindowControlSource::new()
  let model = {
    ..Model::new(config=Config::new(history_path="history.json", history_limit=4)),
    history: ["alpha", "beta"],
    last_clipboard_text: "alpha",
  }
  let updated = dispatch(
    model,
    ClipboardWriteRequested("beta"),
    fake,
    controls,
    () => (),
  )
  assert_eq(fake.clipboard_text(), "beta")
  assert_eq(updated.clipboard_status, "History item written back to clipboard")
  assert_eq(updated.last_clipboard_text, "beta")
  assert_eq(updated.history, ["alpha", "beta"])
}

///|
test "tray Open requests visibility while Quit runs the quit effect" {
  let fake = @services.FakeAppServices::new()
  let controls = @services.WindowControlSource::new()
  controls.set_capabilities(@services.WindowControlCapabilities::all())
  let quit_count = Ref(0)
  let quit = () => {
    quit_count.val = quit_count.val + 1
  }
  let base = {
    ..Model::new(config=Config::new()),
    visible: false,
    window_status: "Hidden",
  }
  let opened = dispatch(
    base,
    TrayEventReceived(
      @services.TrayEvent::new(id=@app.TRAY_ITEM_ID, kind=Activated),
    ),
    fake,
    controls,
    quit,
  )
  assert_true(opened.visible)
  assert_true(opened.window_status.contains("Show intent: show queued"))
  assert_eq(controls.drain(), [@services.WindowControlRequest::Show])
  let quit_event = @services.TrayEvent::new(
    id=@app.TRAY_ITEM_ID,
    kind=Action,
    action_id=Some("quit"),
  )
  let quit_model = dispatch(base, TrayEventReceived(quit_event), fake, controls, quit)
  assert_eq(quit_count.val, 1)
  assert_true(quit_model.event_log[0].contains("Quit action invoked"))
}

///|
test "tray set records successful and unavailable outcomes explicitly" {
  let fake = @services.FakeAppServices::new()
  let controls = @services.WindowControlSource::new()
  let config = Config::new()
  let (configured, none) = update_program(
    Model::new(config=config),
    TraySetCompleted(Success(())),
    fake.services(),
    controls,
    () => (),
  )
  assert_eq(configured.tray_status, "Configured: Open / Quit")
  assert_true(collect_effect_messages(none).is_empty())
  let failure : @services.ServiceTaskResult[Unit] = Failure(
    @services.ServiceError::new(code="unavailable", message="no tray host"),
  )
  let (degraded, none2) = update_program(
    { ..configured, tray_status: "Pending tray.set" },
    TraySetCompleted(failure),
    fake.services(),
    controls,
    () => (),
  )
  assert_eq(degraded.tray_status, "Unavailable: unavailable: no tray host")
  assert_true(collect_effect_messages(none2).is_empty())
}

///|
test "global shortcut minimizes when visible and reports show gap when hidden" {
  let fake = @services.FakeAppServices::new()
  let controls = @services.WindowControlSource::new()
  controls.set_capabilities(@services.WindowControlCapabilities::all())
  let config = Config::new()
  let event = @services.GlobalShortcutEvent::new(id=@app.SHORTCUT_ID)
  let (hidden, none) = update_program(
    Model::new(config=config),
    GlobalShortcutEventReceived(event),
    fake.services(),
    controls,
    () => (),
  )
  assert_true(collect_effect_messages(none).is_empty())
  assert_false(hidden.visible)
  assert_eq(controls.drain(), [@services.WindowControlRequest::Minimize])
  let (shown, none2) = update_program(
    hidden,
    GlobalShortcutEventReceived(event),
    fake.services(),
    controls,
    () => (),
  )
  assert_true(collect_effect_messages(none2).is_empty())
  assert_true(shown.visible)
  assert_true(shown.window_status.contains("Show intent: show queued"))
  assert_eq(controls.drain(), [@services.WindowControlRequest::Show])
}

///|
test "global shortcut registration failures never report success" {
  let fake = @services.FakeAppServices::new()
  let controls = @services.WindowControlSource::new()
  let config = Config::new()
  let failure : @services.ServiceTaskResult[@services.GlobalShortcutRegistrationOutcome] = Failure(
    @services.ServiceError::unavailable("portal GlobalShortcuts is absent"),
  )
  let (model, none) = update_program(
    Model::new(config=config),
    ShortcutRegisterCompleted(failure),
    fake.services(),
    controls,
    () => (),
  )
  assert_true(model.shortcut_status.contains("Unavailable: unavailable"))
  assert_true(collect_effect_messages(none).is_empty())
  let (rejected_model, none2) = update_program(
    model,
    ShortcutRegisterCompleted(Success(Rejected("key is not valid"))),
    fake.services(),
    controls,
    () => (),
  )
  assert_true(rejected_model.shortcut_status.contains("Rejected: key is not valid"))
  assert_true(collect_effect_messages(none2).is_empty())
}

///|
test "notification open action requests visibility and dismissed stays passive" {
  let fake = @services.FakeAppServices::new()
  let controls = @services.WindowControlSource::new()
  controls.set_capabilities(@services.WindowControlCapabilities::all())
  let config = Config::new()
  let base = {
    ..Model::new(config=config),
    visible: false,
    window_status: "Hidden",
  }
  let open_event = @services.NotificationEvent::new(
    id="modesk-clipboard-1",
    kind=Action,
    action_id=Some(@app.NOTIFICATION_ACTION_OPEN),
  )
  let (opened, none) = update_program(
    base,
    NotificationEventReceived(open_event),
    fake.services(),
    controls,
    () => (),
  )
  assert_true(opened.visible)
  assert_true(opened.window_status.contains("Show intent: show queued"))
  assert_eq(controls.drain(), [@services.WindowControlRequest::Show])
  assert_true(collect_effect_messages(none).is_empty())
  let dismissed_event = @services.NotificationEvent::new(
    id="modesk-clipboard-1",
    kind=Dismissed,
  )
  let (dismissed, none2) = update_program(
    base,
    NotificationEventReceived(dismissed_event),
    fake.services(),
    controls,
    () => (),
  )
  assert_false(dismissed.visible)
  assert_eq(dismissed.notification_status, "Dismissed")
  assert_true(collect_effect_messages(none2).is_empty())
}

///|
test "clipboard read failure records explicit unavailable state" {
  let fake = @services.FakeAppServices::new()
  let controls = @services.WindowControlSource::new()
  let config = Config::new()
  let (model, none) = update_program(
    Model::new(config=config),
    ClipboardReadCompleted(
      @services.ServiceTaskResult::Failure(
        @services.ServiceError::unavailable("X11 clipboard absent"),
      ),
    ),
    fake.services(),
    controls,
    () => (),
  )
  assert_eq(model.clipboard_status, "Unavailable: unavailable: X11 clipboard absent")
  assert_true(collect_effect_messages(none).is_empty())
}
