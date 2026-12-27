///|
using @app {
  type Config,
  type Model,
  type Msg,
  update_program,
}

///|
fn subscription_source(
  subscription : @moui.Subscription[Msg],
  key : String,
) -> @core.SubscriptionRuntimeSource[Msg]? {
  for source in subscription.runtime_sources() {
    if source.key() == key {
      return Some(source)
    }
  }
  None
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
fn apply_effect_with_services(
  model : Model,
  effect : @moui.Effect[Msg],
  services : @services.AppServices,
  controls : @services.WindowControlSource,
  quit : () -> Unit,
) -> Model {
  let mut current = model
  for msg in collect_effect_messages(effect) {
    let (next, followup) = update_program(
      current,
      msg,
      services,
      controls,
      quit,
    )
    current = apply_effect_with_services(
      next,
      followup,
      services,
      controls,
      quit,
    )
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
  dispatch_with_services(model, msg, fake.services(), controls, quit)
}

///|
fn dispatch_with_services(
  model : Model,
  msg : Msg,
  services : @services.AppServices,
  controls : @services.WindowControlSource,
  quit : () -> Unit,
) -> Model {
  let (next, effect) = update_program(
    model,
    msg,
    services,
    controls,
    quit,
  )
  apply_effect_with_services(next, effect, services, controls, quit)
}

///|
test "config clamps poll interval and history limit" {
  let config = Config::new(poll_ms=10.0, history_limit=0)
  assert_eq(config.poll_ms, 100.0)
  assert_eq(config.history_limit, 1)
  assert_false(config.tray_diagnostic)
  let upper = Config::new(poll_ms=9999.0, history_limit=999)
  assert_eq(upper.poll_ms, 5000.0)
  assert_eq(upper.history_limit, 64)
  assert_true(Config::new(tray_diagnostic=true).tray_diagnostic)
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
test "notification action rejection retries with an actionless toast request" {
  let fake = @services.FakeAppServices::new()
  fake.set_text_file("history.json", "missing")
  let notification_calls : Array[String] = []
  let notifications = @services.NotificationServices::new(
    notify=request => {
      if request.actions.length() > 0 {
        notification_calls.push("with-actions")
        @services.ServiceTask::fail(
          key="fake:notification:actionful",
          error=@services.ServiceError::unavailable(
            "Windows toast action buttons are not supported; send without actions",
          ),
        )
      } else {
        notification_calls.push("without-actions")
        @services.ServiceTask::succeed(
          key="fake:notification:actionless",
          value=(),
        )
      }
    },
  )
  let platform = @services.PlatformServices::new(notifications=notifications)
  let services = @services.AppServices::new(
    files=fake.services().files(),
    clipboard=fake.services().clipboard(),
    platform=platform,
  )
  let controls = @services.WindowControlSource::new()
  let event = @services.ClipboardChangeEvent::new(
    kind=@services.ClipboardChangeKind::Text,
    text=Some("fallback-token"),
  )
  let model = dispatch_with_services(
    Model::new(
      config=Config::new(
        history_path="history.json",
        poll_ms=500.0,
        history_limit=2,
      ),
    ),
    ClipboardChanged(event),
    services,
    controls,
    () => (),
  )
  assert_eq(model.notification_status, "Delivered without action buttons: modesk-clipboard-1")
  assert_eq(notification_calls, ["with-actions", "without-actions"])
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
test "tray Open requests visibility while Quit queues the host quit intent" {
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
  assert_eq(quit_count.val, 0)
  assert_true(quit_model.event_log[0].contains("queued for host drain"))
  let quit_intent = fake.services().platform().quit_intent()
  assert_true(quit_intent.handler_installed())
  assert_true(quit_intent.drain())
  assert_eq(quit_count.val, 0)
  assert_eq(fake.calls(), ["quit:drain"])
  assert_false(quit_intent.drain())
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
  let pending = {
    ..Model::new(config=config),
    clipboard_read_in_flight: true,
    clipboard_poll_in_flight_id: 1,
    clipboard_poll_in_flight_version: 0,
  }
  let (model, none) = update_program(
    pending,
    ClipboardReadCompleted(
      1,
      @services.ServiceTaskResult::Failure(
        @services.ServiceError::unavailable("X11 clipboard absent"),
      ),
    ),
    fake.services(),
    controls,
    () => (),
  )
  assert_eq(model.clipboard_status, "Unavailable: unavailable: X11 clipboard absent")
  assert_false(model.clipboard_read_in_flight)
  assert_eq(model.clipboard_poll_in_flight_id, 0)
  assert_true(collect_effect_messages(none).is_empty())
}

///|
test "clipboard events disable timer polling while unavailable events start fallback" {
  let timer_starts = Ref(0)
  let timer_dispatch : Ref[((@core.Frame) -> Unit)?] = Ref(None)
  let timer = @services.TimerSource::new(start=(_interval_ms, dispatch) => {
    timer_starts.val = timer_starts.val + 1
    timer_dispatch.val = Some(dispatch)
    Some(() => ())
  })

  let fake = @services.FakeAppServices::new()
  let controls = @services.WindowControlSource::new()
  let available_environment = @services.AppEnvironment::new(
    services=fake.services(),
    timer=Some(timer),
  )
  let available_program = @app.program(
    environment=available_environment,
    config=Config::new(poll_ms=250.0),
    controls=controls,
  )
  let (available_model, _available_init) = available_program.runtime_init()
  assert_true(available_model.clipboard_events_available)
  let available_subscriptions = available_program.runtime_subscriptions(
    available_model,
  )
  let clipboard_source = match subscription_source(
      available_subscriptions,
      "modesk:clipboard-change-events",
    ) {
    Some(source) => source
    None => fail("expected clipboard-change subscription")
  }
  let poll_source = match subscription_source(
      available_subscriptions,
      "modesk:clipboard-poll",
    ) {
    Some(source) => source
    None => fail("expected clipboard-poll fallback subscription")
  }
  let delivered : Array[Msg] = []
  let clipboard_cleanup = clipboard_source.start(message => delivered.push(message))
  assert_true(clipboard_cleanup is Some(_))
  assert_eq(
    fake.services().platform().clipboard_events().active_handler_count(),
    1,
  )
  let poll_cleanup = poll_source.start(message => delivered.push(message))
  assert_true(poll_cleanup is None)
  assert_eq(timer_starts.val, 0)
  match timer_dispatch.val {
    None => ()
    Some(_) => fail("timer must not start while clipboard events are subscribed")
  }
  let event = @services.ClipboardChangeEvent::new(
    kind=@services.ClipboardChangeKind::Text,
    text=Some("event-token"),
  )
  assert_eq(
    fake.services().platform().clipboard_events().publish(event),
    1,
  )
  assert_eq(delivered.length(), 1)
  match delivered[0] {
    ClipboardChanged(received) => assert_eq(received.text, Some("event-token"))
    _ => fail("expected ClipboardChanged message")
  }
  match clipboard_cleanup {
    Some(cleanup) => cleanup()
    None => fail("expected clipboard event cleanup")
  }
  assert_eq(
    fake.services().platform().clipboard_events().active_handler_count(),
    0,
  )

  timer_starts.val = 0
  timer_dispatch.val = None
  let unavailable_events = @services.ClipboardChangeEventSource::unavailable(
    reason="fake clipboard listener unavailable",
  )
  let unavailable_platform = @services.PlatformServices::new(
    clipboard_events=unavailable_events,
    quit_intent=@services.QuitIntentSource::unavailable(),
  )
  let unavailable_services = @services.AppServices::new(
    platform=unavailable_platform,
  )
  let unavailable_environment = @services.AppEnvironment::new(
    services=unavailable_services,
    timer=Some(timer),
  )
  let unavailable_program = @app.program(
    environment=unavailable_environment,
    config=Config::new(poll_ms=250.0),
    controls=controls,
  )
  let (unavailable_model, _unavailable_init) = unavailable_program.runtime_init()
  assert_false(unavailable_model.clipboard_events_available)
  let unavailable_subscriptions = unavailable_program.runtime_subscriptions(
    unavailable_model,
  )
  let unavailable_clipboard = match subscription_source(
      unavailable_subscriptions,
      "modesk:clipboard-change-events",
    ) {
    Some(source) => source
    None => fail("expected unavailable clipboard subscription descriptor")
  }
  let unavailable_poll = match subscription_source(
      unavailable_subscriptions,
      "modesk:clipboard-poll",
    ) {
    Some(source) => source
    None => fail("expected unavailable-host poll fallback")
  }
  let unavailable_delivered : Array[Msg] = []
  assert_true(
    unavailable_clipboard.start(msg => unavailable_delivered.push(msg)) is None,
  )
  assert_eq(unavailable_events.active_handler_count(), 0)
  let fallback_cleanup = unavailable_poll.start(msg => unavailable_delivered.push(msg))
  assert_true(fallback_cleanup is Some(_))
  assert_eq(timer_starts.val, 1)
  match timer_dispatch.val {
    Some(tick) => tick(@core.Frame::new(time_ms=250.0, delta_ms=250.0))
    None => fail("expected fallback timer dispatch")
  }
  assert_eq(unavailable_delivered.length(), 1)
  match unavailable_delivered[0] {
    PollClipboard => ()
    _ => fail("expected fallback timer to dispatch PollClipboard")
  }
  match fallback_cleanup {
    Some(cleanup) => cleanup()
    None => fail("expected fallback timer cleanup")
  }
}

///|
test "stale clipboard poll completion cannot overwrite a newer event capture" {
  let fake = @services.FakeAppServices::new()
  fake.set_text_file("history.json", "missing")
  ignore(fake.services().clipboard().write_text("stale-token").start(_ => ()))
  let controls = @services.WindowControlSource::new()
  controls.set_capabilities(@services.WindowControlCapabilities::all())
  let config = Config::new(
    history_path="history.json",
    poll_ms=250.0,
    history_limit=4,
  )
  let (polling, poll_effect) = update_program(
    Model::new(config=config),
    PollClipboard,
    fake.services(),
    controls,
    () => (),
  )
  assert_true(polling.clipboard_read_in_flight)
  assert_eq(polling.clipboard_poll_in_flight_id, 1)
  assert_eq(polling.clipboard_poll_in_flight_version, 0)
  let poll_completions = collect_effect_messages(poll_effect)
  assert_eq(poll_completions.length(), 1)
  assert_true(poll_completions[0] is ClipboardReadCompleted(1, Success(_)))

  let event = @services.ClipboardChangeEvent::new(
    kind=@services.ClipboardChangeKind::Text,
    text=Some("fresh-token"),
  )
  let (fresh, _fresh_effect) = update_program(
    polling,
    ClipboardChanged(event),
    fake.services(),
    controls,
    () => (),
  )
  assert_eq(fresh.history, ["fresh-token"])
  assert_eq(fresh.sequence, 1)
  assert_eq(fresh.clipboard_capture_version, 1)
  assert_false(fresh.clipboard_read_in_flight)
  assert_eq(fresh.clipboard_poll_in_flight_id, 0)

  let (after_stale, stale_effect) = update_program(
    fresh,
    poll_completions[0],
    fake.services(),
    controls,
    () => (),
  )
  assert_eq(after_stale.history, ["fresh-token"])
  assert_eq(after_stale.sequence, 1)
  assert_eq(after_stale.last_clipboard_text, "fresh-token")
  assert_eq(after_stale.clipboard_status, fresh.clipboard_status)
  assert_eq(after_stale.clipboard_capture_version, 1)
  assert_eq(after_stale.clipboard_poll_in_flight_id, 0)
  assert_true(collect_effect_messages(stale_effect).is_empty())
}

///|
test "tray quit falls back to injected callback when no host handler is installed" {
  let quit_count = Ref(0)
  let quit = () => {
    quit_count.val = quit_count.val + 1
  }
  let controls = @services.WindowControlSource::unavailable()
  let unavailable_services = @services.AppServices::new(
    platform=@services.PlatformServices::new(
      quit_intent=@services.QuitIntentSource::unavailable(),
    ),
  )
  let quit_event = @services.TrayEvent::new(
    id=@app.TRAY_ITEM_ID,
    kind=Action,
    action_id=Some("quit"),
  )
  let (unavailable_model, unavailable_effect) = update_program(
    Model::new(config=Config::new()),
    TrayEventReceived(quit_event),
    unavailable_services,
    controls,
    quit,
  )
  assert_eq(quit_count.val, 0)
  assert_true(unavailable_model.event_log[0].contains("injected quit callback"))
  assert_true(collect_effect_messages(unavailable_effect).is_empty())
  assert_eq(quit_count.val, 1)

  quit_count.val = 0
  let source = @services.QuitIntentSource::new()
  let pending_services = @services.AppServices::new(
    platform=@services.PlatformServices::new(quit_intent=source),
  )
  let (pending_model, pending_effect) = update_program(
    Model::new(config=Config::new()),
    TrayEventReceived(quit_event),
    pending_services,
    controls,
    quit,
  )
  assert_eq(quit_count.val, 0)
  assert_true(pending_model.event_log[0].contains("injected quit callback"))
  assert_true(collect_effect_messages(pending_effect).is_empty())
  assert_eq(quit_count.val, 1)
  assert_false(source.drain())
}

///|
test "composition program wires quit intent and window control queue intents" {
  let fake = @services.FakeAppServices::new()
  fake.set_text_file("history.json", "missing")
  let controls = @services.WindowControlSource::new()
  controls.set_capabilities(@services.WindowControlCapabilities::all())
  let callback_count = Ref(0)
  let environment = @services.AppEnvironment::new(services=fake.services())
  let composed = @app.program(
    environment=environment,
    config=Config::new(history_path="history.json"),
    controls=controls,
    quit=() => {
      callback_count.val = callback_count.val + 1
    },
  )
  let (initial, _initial_effects) = composed.runtime_init()
  assert_true(initial.visible)
  assert_eq(initial.window_status, "Visible")
  assert_true(fake.services().platform().quit_intent().handler_installed())

  let quit_event = @services.TrayEvent::new(
    id=@app.TRAY_ITEM_ID,
    kind=Action,
    action_id=Some("quit"),
  )
  let (quit_model, quit_effect) = composed.runtime_update(
    initial,
    TrayEventReceived(quit_event),
  )
  assert_eq(callback_count.val, 0)
  assert_true(quit_model.event_log[0].contains("queued for host drain"))
  assert_true(collect_effect_messages(quit_effect).is_empty())
  let calls_before_drain = fake.calls()
  assert_true(fake.services().platform().quit_intent().drain())
  assert_eq(callback_count.val, 0)
  let calls_after_drain = fake.calls()
  assert_eq(calls_after_drain.length(), calls_before_drain.length() + 1)
  assert_eq(
    calls_after_drain[calls_after_drain.length() - 1],
    "quit:drain",
  )

  let open_event = @services.TrayEvent::new(
    id=@app.TRAY_ITEM_ID,
    kind=Activated,
  )
  let hidden = {
    ..initial,
    visible: false,
    window_status: "Hidden",
  }
  let (shown, shown_effect) = composed.runtime_update(
    hidden,
    TrayEventReceived(open_event),
  )
  assert_true(shown.visible)
  assert_true(shown.window_status.contains("Show intent: show queued"))
  assert_eq(controls.drain(), [@services.WindowControlRequest::Show])
  assert_true(collect_effect_messages(shown_effect).is_empty())

  let shortcut_event = @services.GlobalShortcutEvent::new(id=@app.SHORTCUT_ID)
  let (minimized, minimize_effect) = composed.runtime_update(
    shown,
    GlobalShortcutEventReceived(shortcut_event),
  )
  assert_false(minimized.visible)
  assert_true(minimized.window_status.contains("Hide intent: minimize queued"))
  assert_eq(controls.drain(), [@services.WindowControlRequest::Minimize])
  assert_true(collect_effect_messages(minimize_effect).is_empty())
  let (restored, restore_effect) = composed.runtime_update(
    minimized,
    GlobalShortcutEventReceived(shortcut_event),
  )
  assert_true(restored.visible)
  assert_true(restored.window_status.contains("Show intent: show queued"))
  assert_eq(controls.drain(), [@services.WindowControlRequest::Show])
  assert_true(collect_effect_messages(restore_effect).is_empty())
}

///|
test "tray diagnostics add no subscription or retry unless opted in" {
  let fake = @services.FakeAppServices::new()
  fake.set_text_file("history.json", "missing")
  let controls = @services.WindowControlSource::new()
  let environment = @services.AppEnvironment::new(services=fake.services())
  let composed = @app.program(
    environment~,
    config=Config::new(history_path="history.json"),
    controls~,
  )
  let (initial, initial_effect) = composed.runtime_init()
  let subscriptions = composed.runtime_subscriptions(initial)
  assert_true(
    subscription_source(subscriptions, "modesk:tray-diagnostic-retry") is None,
  )
  let messages = collect_effect_messages(initial_effect)
  assert_false(
    messages.any(message => {
      match message {
        TrayDiagnosticRetry | TrayDiagnosticSetCompleted(_) => true
        _ => false
      }
    }),
  )
  assert_true(
    messages.any(message => {
      match message {
        TraySetCompleted(_) => true
        _ => false
      }
    }),
  )
  let enabled_without_coordinator = @app.program(
    environment~,
    config=Config::new(history_path="history.json", tray_diagnostic=true),
    controls~,
  )
  let (enabled_initial, _) = enabled_without_coordinator.runtime_init()
  let enabled_subscriptions = enabled_without_coordinator.runtime_subscriptions(
    enabled_initial,
  )
  assert_true(
    subscription_source(enabled_subscriptions, "modesk:tray-diagnostic-retry")
    is None,
  )
}

///|
test "tray diagnostics trigger fires once after subscription starts" {
  let fake = @services.FakeAppServices::new()
  let controls = @services.WindowControlSource::new()
  let diagnostics = @app.TrayDiagnostics::new(
    clock=Some(() => 1000.0),
    context="fake;process=1;thread=2;session=1",
    retry_delay_ms=0,
  )
  let environment = @services.AppEnvironment::new(services=fake.services())
  let composed = @app.program(
    environment~,
    config=Config::new(tray_diagnostic=true),
    controls~,
    tray_diagnostics=Some(diagnostics),
  )
  let (initial, _initial_effect) = composed.runtime_init()
  let subscriptions = composed.runtime_subscriptions(initial)
  let diagnostic_source = match
    subscription_source(subscriptions, "modesk:tray-diagnostic-retry") {
    Some(source) => source
    None => fail("expected tray diagnostic subscription")
  }
  assert_false(diagnostics.fire())
  let delivered : Array[Msg] = []
  let cleanup = diagnostic_source.start(message => delivered.push(message))
  assert_true(cleanup is Some(_))
  assert_true(diagnostics.fire())
  assert_false(diagnostics.fire())
  assert_eq(delivered.length(), 1)
  match delivered[0] {
    TrayDiagnosticRetry => ()
    _ => fail("expected one delayed tray retry message")
  }
  match cleanup {
    Some(cancel) => cancel()
    None => fail("expected diagnostic subscription cleanup")
  }
  assert_false(diagnostics.fire())
}

///|
test "tray diagnostics wait configured delay after first presented frame" {
  let fake = @services.FakeAppServices::new()
  let controls = @services.WindowControlSource::new()
  let now = Ref(1000.0)
  let diagnostics = @app.TrayDiagnostics::new(
    clock=Some(() => now.val),
    context="fake;process=1;thread=2;session=1",
    retry_delay_ms=1200,
  )
  let environment = @services.AppEnvironment::new(services=fake.services())
  let composed = @app.program(
    environment~,
    config=Config::new(tray_diagnostic=true),
    controls~,
    tray_diagnostics=Some(diagnostics),
  )
  let (initial, _initial_effect) = composed.runtime_init()
  let subscriptions = composed.runtime_subscriptions(initial)
  let diagnostic_source = match
    subscription_source(subscriptions, "modesk:tray-diagnostic-retry") {
    Some(source) => source
    None => fail("expected tray diagnostic subscription")
  }
  let delivered : Array[Msg] = []
  ignore(diagnostic_source.start(message => delivered.push(message)))
  assert_false(diagnostics.fire())
  now.val = 2199.0
  assert_false(diagnostics.fire())
  assert_true(delivered.is_empty())
  now.val = 2200.0
  assert_true(diagnostics.fire())
  assert_false(diagnostics.fire())
  assert_eq(delivered.length(), 1)
  match delivered[0] {
    TrayDiagnosticRetry => ()
    _ => fail("expected one delayed tray retry message")
  }
}

///|
test "diagnostic delayed retry preserves early failure then succeeds once" {
  let fake = @services.FakeAppServices::new()
  let controls = @services.WindowControlSource::new()
  let diagnostics = @app.TrayDiagnostics::new(
    clock=Some(() => 1000.0),
    context="fake;process=1;thread=2;session=1",
    retry_delay_ms=0,
  )
  let failure : @services.ServiceTaskResult[Unit] = Failure(
    @services.ServiceError::new(
      code="platform-error",
      message="Windows tray item could not be created",
    ),
  )
  let (early, early_effect) = update_program(
    Model::new(config=Config::new(tray_diagnostic=true)),
    TraySetCompleted(failure),
    fake.services(),
    controls,
    () => (),
    tray_diagnostics=Some(diagnostics),
  )
  assert_eq(
    early.tray_status,
    "Unavailable: platform-error: Windows tray item could not be created",
  )
  assert_true(early.event_log[0].contains("tray.set unavailable"))
  assert_true(collect_effect_messages(early_effect).is_empty())

  let (queued, retry_effect) = update_program(
    early,
    TrayDiagnosticRetry,
    fake.services(),
    controls,
    () => (),
    tray_diagnostics=Some(diagnostics),
  )
  assert_true(queued.event_log[0].contains("trigger=first-frame-presented"))
  let retry_messages = collect_effect_messages(retry_effect)
  assert_eq(retry_messages.length(), 1)
  match retry_messages[0] {
    TrayDiagnosticSetCompleted(Success(_)) => ()
    _ => fail("expected delayed tray effect to complete successfully")
  }

  let (duplicate, duplicate_effect) = update_program(
    queued,
    TrayDiagnosticRetry,
    fake.services(),
    controls,
    () => (),
    tray_diagnostics=Some(diagnostics),
  )
  assert_true(collect_effect_messages(duplicate_effect).is_empty())
  assert_true(duplicate.event_log[0].contains("trigger=first-frame-presented"))

  let (completed, completed_effect) = update_program(
    duplicate,
    TrayDiagnosticSetCompleted(Success(())),
    fake.services(),
    controls,
    () => (),
    tray_diagnostics=Some(diagnostics),
  )
  assert_eq(
    completed.tray_status,
    "Configured after first-frame diagnostic retry: Open / Quit",
  )
  assert_true(
    completed.event_log[0].contains("diagnostic delayed tray.set succeeded"),
  )
  assert_true(
    completed.event_log.any(line => line.contains("tray.set unavailable")),
  )
  assert_true(collect_effect_messages(completed_effect).is_empty())
}

///|
test "diagnostic delayed failure preserves working early tray configuration" {
  let fake = @services.FakeAppServices::new()
  let controls = @services.WindowControlSource::new()
  let diagnostics = @app.TrayDiagnostics::new(
    clock=Some(() => 1000.0),
    context="fake;process=1;thread=2;session=1",
    retry_delay_ms=0,
  )
  let (configured, _early_effect) = update_program(
    Model::new(config=Config::new(tray_diagnostic=true)),
    TraySetCompleted(Success(())),
    fake.services(),
    controls,
    () => (),
    tray_diagnostics=Some(diagnostics),
  )
  assert_eq(configured.tray_status, "Configured: Open / Quit")
  let late_failure : @services.ServiceTaskResult[Unit] = Failure(
    @services.ServiceError::new(
      code="platform-error",
      message="Windows tray item could not be created",
    ),
  )
  let (after_retry, after_effect) = update_program(
    configured,
    TrayDiagnosticSetCompleted(late_failure),
    fake.services(),
    controls,
    () => (),
    tray_diagnostics=Some(diagnostics),
  )
  assert_eq(after_retry.tray_status, "Configured: Open / Quit")
  assert_true(
    after_retry.event_log[0].contains("diagnostic delayed tray.set unavailable"),
  )
  assert_true(collect_effect_messages(after_effect).is_empty())
}
