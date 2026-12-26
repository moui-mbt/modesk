/// MoDesk desktop-services spike: tray, global shortcut, clipboard history,
/// clipboard notifications, and explicit host capability diagnostics.

///|
pub const TRAY_ITEM_ID : String = "modesk-tray"

///|
pub const SHORTCUT_ID : String = "modesk-toggle"

///|
pub const NOTIFICATION_ACTION_OPEN : String = "open"

///|
pub struct Config {
  history_path : String
  poll_ms : Double
  history_limit : Int32
  tray_diagnostic : Bool
}

///|
pub fn Config::new(
  history_path~ : String = "modesk-clipboard-history.json",
  poll_ms~ : Double = 500.0,
  history_limit~ : Int32 = HISTORY_DEFAULT_LIMIT,
  tray_diagnostic~ : Bool = false,
) -> Config {
  let interval = if poll_ms < 100.0 {
    100.0
  } else if poll_ms > 5000.0 {
    5000.0
  } else {
    poll_ms
  }
  {
    history_path,
    poll_ms: interval,
    history_limit: clamp_history_limit(history_limit),
    tray_diagnostic,
  }
}

///|
pub(all) struct Model {
  visible : Bool
  window_status : String
  tray_status : String
  shortcut_status : String
  clipboard_status : String
  notification_status : String
  persistence_status : String
  history : Array[String]
  event_log : Array[String]
  sequence : Int32
  clipboard_capture_version : Int32
  clipboard_poll_request_id : Int32
  clipboard_poll_in_flight_id : Int32
  clipboard_poll_in_flight_version : Int32
  last_clipboard_text : String
  clipboard_read_in_flight : Bool
  last_clipboard_error : String
  history_loaded : Bool
  history_path : String
  poll_ms : Double
  history_limit : Int32
  tray_events_available : Bool
  shortcut_events_available : Bool
  notification_events_available : Bool
  timer_available : Bool
  clipboard_events_available : Bool
}

///|
pub(all) enum Msg {
  PollClipboard
  TraySetCompleted(@services.ServiceTaskResult[Unit])
  TrayDiagnosticRetry
  TrayDiagnosticSetCompleted(@services.ServiceTaskResult[Unit])
  ShortcutRegisterCompleted(
    @services.ServiceTaskResult[@services.GlobalShortcutRegistrationOutcome],
  )
  HistoryLoaded(@services.ServiceTaskResult[String])
  ClipboardReadCompleted(Int32, @services.ServiceTaskResult[String])
  HistoryPersistCompleted(@services.ServiceTaskResult[Unit])
  ClipboardWriteRequested(String)
  ClipboardWriteCompleted(String, @services.ServiceTaskResult[Unit])
  NotificationCompleted(
    String,
    @services.NotificationRequest,
    Bool,
    @services.ServiceTaskResult[Unit],
  )
  TrayEventReceived(@services.TrayEvent)
  GlobalShortcutEventReceived(@services.GlobalShortcutEvent)
  NotificationEventReceived(@services.NotificationEvent)
  ClipboardChanged(@services.ClipboardChangeEvent)
}

///|
pub fn Model::new(config~ : Config = Config::new()) -> Model {
  {
    visible: true,
    window_status: "Visible",
    tray_status: "Pending tray.set",
    shortcut_status: "Pending global-shortcut.register",
    clipboard_status: "Waiting for first clipboard poll",
    notification_status: "Idle",
    persistence_status: "Waiting for history load",
    history: [],
    event_log: [],
    sequence: 0,
    clipboard_capture_version: 0,
    clipboard_poll_request_id: 0,
    clipboard_poll_in_flight_id: 0,
    clipboard_poll_in_flight_version: 0,
    last_clipboard_text: "",
    clipboard_read_in_flight: false,
    last_clipboard_error: "",
    history_loaded: false,
    history_path: config.history_path,
    poll_ms: config.poll_ms,
    history_limit: config.history_limit,
    tray_events_available: false,
    shortcut_events_available: false,
    notification_events_available: false,
    timer_available: false,
    clipboard_events_available: false,
  }
}

///|
fn push_event(events : Array[String], line : String) -> Array[String] {
  let next : Array[String] = [line]
  for event in events {
    if next.length() < 14 {
      next.push(event)
    }
  }
  next
}

///|
fn note_event(model : Model, line : String) -> Model {
  { ..model, event_log: push_event(model.event_log, line), }
}

///|
fn trace_marker(marker : String, detail : String) -> Unit {
  println(marker + " " + detail)
}

///|
fn tray_event_kind(kind : @services.TrayEventKind) -> String {
  match kind {
    Activated => "Activated"
    SecondaryActivated => "SecondaryActivated"
    MenuOpened => "MenuOpened"
    Action => "Action"
  }
}

///|
fn notification_event_kind(kind : @services.NotificationEventKind) -> String {
  match kind {
    Opened => "Opened"
    Action => "Action"
    Dismissed => "Dismissed"
  }
}

///|
fn[T] option_is_some(value : T?) -> Bool {
  match value {
    Some(_) => true
    None => false
  }
}

///|
fn request_window_show(
  controls : @services.WindowControlSource,
  reason : String,
) -> String {
  match controls.show() {
    @services.WindowControlShowOutcome::Queued => {
      trace_marker(
        "MODESK_TRACE window_show",
        "reason=" + reason + " show_queued=true can_show=" + controls.can_show().to_string(),
      )
      "Show intent: show queued"
    }
    @services.WindowControlShowOutcome::Unavailable => {
      trace_marker(
        "MODESK_LIMIT",
        "window_show reason=" +
        reason +
        " can_show=" +
        controls.can_show().to_string() +
        " minimize_cap=" +
        controls.can_minimize().to_string() +
        " detail=WindowControlSource show() returned Unavailable; host lacks show capability",
      )
      "Show intent unavailable (host lacks show/unminimize)"
    }
  }
}

///|
fn hide_window(
  model : Model,
  controls : @services.WindowControlSource,
  reason : String,
) -> Model {
  let can_minimize = controls.can_minimize()
  if can_minimize {
    controls.minimize()
  }
  trace_marker(
    "MODESK_TRACE window_hide",
    "reason=" +
    reason +
    " minimize_queued=" +
    can_minimize.to_string(),
  )
  let status = if can_minimize {
    "Hide intent: minimize queued"
  } else {
    "Hide unavailable: host lacks minimize capability"
  }
  { ..model, visible: false, window_status: status }
}

///|
fn show_window(
  model : Model,
  controls : @services.WindowControlSource,
  reason : String,
) -> Model {
  let status = request_window_show(controls, reason)
  let combined = { ..model, visible: true, window_status: status, }
  note_event(
    combined,
    reason + " -> visible intent requested (show queued or unavailable)",
  )
}

///|
fn tray_item() -> @services.TrayItem {
  @services.TrayItem::new(
    id=TRAY_ITEM_ID,
    label="MoDesk",
    tooltip="MoDesk desktop-services spike",
    actions=[
      @services.TrayAction::new(id="open", label="Open"),
      @services.TrayAction::new(id="quit", label="Quit"),
    ],
  )
}

///|
fn global_shortcut() -> @services.GlobalShortcut {
  @services.GlobalShortcut::new(
    id=SHORTCUT_ID,
    shortcut=@core.KeyboardShortcut::new(
      key="d",
      modifiers=@core.KeyModifiers::new(control=true, shift=true),
    ),
  )
}

///|
fn tray_set_effect(
  services : @services.AppServices,
  item : @services.TrayItem,
) -> @moui.Effect[Msg] {
  services
  .platform()
  .tray()
  .set(item)
  .effect(map=result => TraySetCompleted(result))
}

///|
fn diagnostic_tray_set_effect(
  services : @services.AppServices,
  item : @services.TrayItem,
) -> @moui.Effect[Msg] {
  services
  .platform()
  .tray()
  .set(item)
  .effect(map=result => TrayDiagnosticSetCompleted(result))
}

///|
fn shortcut_register_effect(
  services : @services.AppServices,
  shortcut : @services.GlobalShortcut,
) -> @moui.Effect[Msg] {
  services
  .platform()
  .global_shortcuts()
  .register(shortcut)
  .effect(map=result => ShortcutRegisterCompleted(result))
}

///|
fn history_load_effect(
  services : @services.AppServices,
  config : Config,
) -> @moui.Effect[Msg] {
  services
  .files()
  .read_text(config.history_path)
  .effect(map=result => HistoryLoaded(result))
}

///|
fn initial_effects(
  services : @services.AppServices,
  config : Config,
  tray_diagnostics : TrayDiagnostics?,
) -> @moui.Effect[Msg] {
  match tray_diagnostics {
    Some(diagnostics) =>
      trace_marker(
        "MODESK_DIAG tray_set_queued",
        tray_diagnostic_fields(
          diagnostics,
          trigger="runtime-init",
          attempt="early",
        ),
      )
    None => ()
  }
  @moui.Effect::batch([
    tray_set_effect(services, tray_item()),
    shortcut_register_effect(services, global_shortcut()),
    history_load_effect(services, config),
  ])
}

///|
pub fn program(
  environment~ : @services.AppEnvironment = @services.AppEnvironment::new(),
  config~ : Config = Config::new(),
  controls~ : @services.WindowControlSource = @services.WindowControlSource::unavailable(),
  quit~ : () -> Unit = () => (),
  tray_diagnostics~ : TrayDiagnostics? = None,
) -> @moui.Program[Model, Msg] {
  let diagnostics = if config.tray_diagnostic { tray_diagnostics } else { None }
  let services = environment.services()
  let timer = environment.timer()
  let platform = services.platform()
  let initial = {
    ..Model::new(config=config),
    tray_events_available: option_is_some(platform.tray_events()),
    shortcut_events_available: option_is_some(platform.global_shortcut_events()),
    notification_events_available: option_is_some(platform.notification_events()),
    timer_available: option_is_some(timer),
    clipboard_events_available: platform.clipboard_events().availability() ==
      @services.ClipboardChangeAvailability::Available,
  }
  @moui.Program::new_with_environment(
    init=() => {
      println(
        "MODESK_TRACE init tray=MoDesk actions=Open,Quit shortcut=Ctrl+Shift+D history_path=" +
        config.history_path +
        " poll_ms=" +
        config.poll_ms.to_int().to_string() +
        " history_limit=" +
        config.history_limit.to_string() +
        " tray_events=" +
        initial.tray_events_available.to_string() +
        " shortcut_events=" +
        initial.shortcut_events_available.to_string() +
        " notification_events=" +
        initial.notification_events_available.to_string() +
        " timer=" +
        initial.timer_available.to_string() +
        " clipboard_events=" +
        initial.clipboard_events_available.to_string(),
      )
      (initial, initial_effects(services, config, diagnostics))
    },
    update=(model, msg) => {
      update_program(
        model,
        msg,
        services,
        controls,
        quit,
        tray_diagnostics=diagnostics,
      )
    },
    view=(model, _environment) => view(model, controls),
    subscriptions=model => {
      subscriptions(model, timer, platform, config, diagnostics)
    },
  )
}

///|
fn subscriptions(
  model : Model,
  timer : @services.TimerSource?,
  platform : @services.PlatformServices,
  config : Config,
  tray_diagnostics : TrayDiagnostics?,
) -> @moui.Subscription[Msg] {
  let _ = model
  let items : Array[@moui.Subscription[Msg]] = []
  match platform.tray_events() {
    Some(source) =>
      items.push(
        source.subscription(
          map=event => TrayEventReceived(event),
          key="modesk:tray-events",
          label="MoDesk tray events",
        ),
      )
    None => ()
  }
  match platform.global_shortcut_events() {
    Some(source) =>
      items.push(
        source.subscription(
          map=event => GlobalShortcutEventReceived(event),
          key="modesk:global-shortcut-events",
          label="MoDesk global shortcut events",
        ),
      )
    None => ()
  }
  match platform.notification_events() {
    Some(source) =>
      items.push(
        source.subscription(
          map=event => NotificationEventReceived(event),
          key="modesk:notification-events",
          label="MoDesk notification events",
        ),
      )
    None => ()
  }
  match tray_diagnostics {
    Some(diagnostics) =>
      items.push(
        @moui.Subscription::run(
          key="modesk:tray-diagnostic-retry",
          kind="diagnostic",
          label="MoDesk one-shot tray retry after first presented frame",
          start=dispatch => diagnostics.install(dispatch),
        ),
      )
    None => ()
  }
  let clipboard_events = platform.clipboard_events()
  items.push(
    clipboard_events.subscription(
      map=event => ClipboardChanged(event),
      key="modesk:clipboard-change-events",
      label="MoDesk clipboard change events",
    ),
  )
  match timer {
    Some(source) =>
      items.push(
        @moui.Subscription::timer(
          key="modesk:clipboard-poll",
          label="MoDesk clipboard polling fallback",
          start=dispatch => {
            if clipboard_events.active_handler_count() > 0 {
              None
            } else {
              source
              .subscription(
                interval_ms=config.poll_ms,
                map=_frame => PollClipboard,
                key="modesk:clipboard-poll-source",
                label="MoDesk clipboard polling fallback source",
              )
              .runtime_sources()[0]
              .start(dispatch)
            }
          },
        ),
      )
    None => ()
  }
  if items.is_empty() {
    @moui.Subscription::none()
  } else {
    @moui.Subscription::batch(items)
  }
}

///|
pub fn update_program(
  model : Model,
  msg : Msg,
  services : @services.AppServices,
  controls : @services.WindowControlSource,
  quit : () -> Unit,
  tray_diagnostics~ : TrayDiagnostics? = None,
) -> (Model, @moui.Effect[Msg]) {
  match msg {
    PollClipboard => poll_clipboard(model, services)
    TraySetCompleted(result) =>
      tray_set_completed(model, result, tray_diagnostics)
    TrayDiagnosticRetry =>
      tray_diagnostic_retry(model, services, tray_diagnostics)
    TrayDiagnosticSetCompleted(result) =>
      tray_diagnostic_set_completed(model, result, tray_diagnostics)
    ShortcutRegisterCompleted(result) =>
      match result {
        Success(outcome) =>
          match outcome {
            Registered => {
              let updated = note_event(
                {
                  ..model,
                  shortcut_status: "Registered: Ctrl+Shift+D",
                },
                "global shortcut registered: Ctrl+Shift+D",
              )
              trace_marker(
                "MODESK_RESULT shortcut_register",
                "outcome=Registered shortcut=Ctrl+Shift+D",
              )
              (updated, @moui.Effect::none())
            }
            Conflict => {
              let updated = note_event(
                {
                  ..model,
                  shortcut_status: "Conflict: Ctrl+Shift+D already owned",
                },
                "global shortcut conflict: Ctrl+Shift+D",
              )
              trace_marker(
                "MODESK_RESULT shortcut_register",
                "outcome=Conflict shortcut=Ctrl+Shift+D",
              )
              (updated, @moui.Effect::none())
            }
            Rejected(reason) => {
              let updated = note_event(
                {
                  ..model,
                  shortcut_status: "Rejected: " + reason,
                },
                "global shortcut rejected: " + reason,
              )
              trace_marker(
                "MODESK_RESULT shortcut_register",
                "outcome=Rejected reason=" + reason,
              )
              (updated, @moui.Effect::none())
            }
          }
        Failure(error) => {
          let updated = note_event(
            {
              ..model,
              shortcut_status: "Unavailable: " + error.code + ": " + error.message,
            },
            "global shortcut unavailable: " + error.code + " - " + error.message,
          )
          trace_marker(
            "MODESK_RESULT shortcut_register",
            "outcome=Failure code=" + error.code + " message=" + error.message,
          )
          (updated, @moui.Effect::none())
        }
        Cancelled => {
          let updated = note_event(
            {
              ..model,
              shortcut_status: "Cancelled",
            },
            "global shortcut registration cancelled",
          )
          trace_marker(
            "MODESK_RESULT shortcut_register",
            "outcome=Cancelled",
          )
          (updated, @moui.Effect::none())
        }
      }
    HistoryLoaded(result) =>
      match result {
        Success(text) =>
          match decode_history(text) {
            Some(snapshot) => {
              let history = history_merge(
                model.history,
                snapshot.entries,
                model.history_limit,
              )
              let updated = note_event(
                {
                  ..model,
                  history,
                  history_loaded: true,
                  persistence_status: "Loaded " +
                    history.length().to_string() +
                    " item(s)",
                },
                "history restored: " +
                history.length().to_string() +
                " item(s)",
              )
              trace_marker(
                "MODESK_RESULT history_load",
                "outcome=Success items=" +
                history.length().to_string() +
                " path=" +
                model.history_path,
              )
              (updated, @moui.Effect::none())
            }
            None => {
              let updated = note_event(
                {
                  ..model,
                  history_loaded: true,
                  persistence_status: "Unavailable: invalid or unsupported history JSON",
                },
                "history file invalid or unsupported; started empty",
              )
              trace_marker(
                "MODESK_UNAVAILABLE history_decode",
                "reason=invalid-or-unsupported-json path=" + model.history_path,
              )
              (updated, @moui.Effect::none())
            }
          }
        Failure(error) => {
          let fresh = error.code == "not-found"
          let status = if fresh {
            "Fresh start: no existing history file"
          } else {
            "Unavailable: " + error.code + ": " + error.message
          }
          let updated = note_event(
            {
              ..model,
              history_loaded: true,
              persistence_status: status,
            },
            if fresh {
              "history file absent; starting with empty history"
            } else {
              "history read unavailable: " +
              error.code +
              " - " +
              error.message
            },
          )
          trace_marker(
            "MODESK_RESULT history_load",
            "outcome=" +
            (if fresh { "Fresh" } else { "Failure" }) +
            " code=" +
            error.code +
            " message=" +
            error.message,
          )
          (updated, @moui.Effect::none())
        }
        Cancelled => {
          let updated = note_event(
            {
              ..model,
              history_loaded: true,
              persistence_status: "Cancelled: history read did not complete",
            },
            "history read cancelled",
          )
          trace_marker("MODESK_RESULT history_load", "outcome=Cancelled")
          (updated, @moui.Effect::none())
        }
      }
    ClipboardReadCompleted(request_id, result) =>
      clipboard_read_completed(model, request_id, result, services)
    HistoryPersistCompleted(result) =>
      match result {
        Success(_) => {
          let updated = note_event(
            {
              ..model,
              persistence_status: "Persisted JSON (" +
                model.history.length().to_string() +
                " item(s))",
            },
            "history persisted to " + model.history_path,
          )
          trace_marker(
            "MODESK_RESULT history_persist",
            "outcome=Success items=" +
            model.history.length().to_string() +
            " path=" +
            model.history_path,
          )
          (updated, @moui.Effect::none())
        }
        Failure(error) => {
          let updated = note_event(
            {
              ..model,
              persistence_status: "Unavailable: " +
                error.code +
                ": " +
                error.message,
            },
            "history persistence unavailable: " +
            error.code +
            " - " +
            error.message,
          )
          trace_marker(
            "MODESK_RESULT history_persist",
            "outcome=Failure code=" +
            error.code +
            " message=" +
            error.message,
          )
          (updated, @moui.Effect::none())
        }
        Cancelled => {
          let updated = note_event(
            { ..model, persistence_status: "Cancelled" },
            "history persistence cancelled",
          )
          trace_marker("MODESK_RESULT history_persist", "outcome=Cancelled")
          (updated, @moui.Effect::none())
        }
      }
    ClipboardWriteRequested(text) => {
      let updated = note_event(
        {
          ..model,
          clipboard_status: "Writing history item back to clipboard",
        },
        "history item clicked: " + preview_text(text, 60),
      )
      trace_marker(
        "MODESK_TRACE clipboard_write",
        "source=history item_chars=" + text.to_array().length().to_string(),
      )
      let effect = services
        .clipboard()
        .write_text(text)
        .effect(map=result => ClipboardWriteCompleted(text, result))
      (updated, effect)
    }
    ClipboardWriteCompleted(text, result) =>
      match result {
        Success(_) => {
          let updated = note_event(
            {
              ..model,
              clipboard_status: "History item written back to clipboard",
              last_clipboard_text: text,
              last_clipboard_error: "",
            },
            "clipboard writeback succeeded: " + preview_text(text, 60),
          )
          trace_marker(
            "MODESK_RESULT clipboard_write",
            "outcome=Success item_chars=" +
            text.to_array().length().to_string(),
          )
          (updated, @moui.Effect::none())
        }
        Failure(error) => {
          let updated = note_event(
            {
              ..model,
              clipboard_status: "Unavailable: " +
                error.code +
                ": " +
                error.message,
            },
            "clipboard writeback unavailable: " +
            error.code +
            " - " +
            error.message,
          )
          trace_marker(
            "MODESK_RESULT clipboard_write",
            "outcome=Failure code=" +
            error.code +
            " message=" +
            error.message,
          )
          (updated, @moui.Effect::none())
        }
        Cancelled => {
          let updated = note_event(
            { ..model, clipboard_status: "Writeback cancelled" },
            "clipboard writeback cancelled",
          )
          trace_marker("MODESK_RESULT clipboard_write", "outcome=Cancelled")
          (updated, @moui.Effect::none())
        }
      }
    NotificationCompleted(id, request, actionless, result) =>
      match result {
        Success(_) => {
          let status = if actionless {
            "Delivered without action buttons: " + id
          } else {
            "Delivered: " + id
          }
          let updated = note_event(
            { ..model, notification_status: status },
            if actionless {
              "notification delivered without action buttons: " + id
            } else {
              "notification delivered: " + id
            },
          )
          if actionless {
            trace_marker(
              "MODESK_RESULT notification_fallback",
              "outcome=Success id=" + id + " actions=none",
            )
          } else {
            trace_marker(
              "MODESK_RESULT notification_send",
              "outcome=Success id=" + id,
            )
          }
          (updated, @moui.Effect::none())
        }
        Failure(error) => {
          if !actionless &&
            error.code == "unavailable" &&
            error.message ==
              "Windows toast action buttons are not supported; send without actions" {
            trace_marker(
              "MODESK_RESULT notification_send",
              "outcome=Failure id=" +
                id +
                " code=" +
                error.code +
                " message=" +
                error.message,
            )
            trace_marker(
              "MODESK_TRACE notification_action_fallback",
              "id=" + id + " actions=none reason=Windows-action-buttons-unsupported",
            )
            let fallback_request = @services.NotificationRequest::new(
              id=request.id,
              title=request.title,
              body=request.body,
              actions=[],
            )
            let fallback_effect = services
              .platform()
              .notifications()
              .notify(fallback_request)
              .effect(map=result => NotificationCompleted(
                id,
                fallback_request,
                true,
                result,
              ))
            let updated = note_event(
              {
                ..model,
                notification_status: "Retrying without action buttons: " + id,
              },
              "notification action buttons unavailable; retrying without actions: " +
                id,
            )
            (updated, fallback_effect)
          } else {
            let status = if actionless {
              "Unavailable (without action buttons): " +
                error.code +
                ": " +
                error.message
            } else {
              "Unavailable: " + error.code + ": " + error.message
            }
            let updated = note_event(
              { ..model, notification_status: status },
              if actionless {
                "notification without action buttons unavailable: " +
                  error.code +
                  " - " +
                  error.message
              } else {
                "notification unavailable: " +
                  error.code +
                  " - " +
                  error.message
              },
            )
            if actionless {
              trace_marker(
                "MODESK_RESULT notification_fallback",
                "outcome=Failure id=" +
                  id +
                  " code=" +
                  error.code +
                  " message=" +
                  error.message,
              )
            } else {
              trace_marker(
                "MODESK_RESULT notification_send",
                "outcome=Failure id=" +
                  id +
                  " code=" +
                  error.code +
                  " message=" +
                  error.message,
              )
            }
            (updated, @moui.Effect::none())
          }
        }
        Cancelled => {
          let updated = note_event(
            {
              ..model,
              notification_status: if actionless {
                "Cancelled without action buttons: " + id
              } else {
                "Cancelled: " + id
              },
            },
            if actionless {
              "notification send without action buttons cancelled: " + id
            } else {
              "notification send cancelled: " + id
            },
          )
          if actionless {
            trace_marker(
              "MODESK_RESULT notification_fallback",
              "outcome=Cancelled id=" + id + " actions=none",
            )
          } else {
            trace_marker(
              "MODESK_RESULT notification_send",
              "outcome=Cancelled id=" + id,
            )
          }
          (updated, @moui.Effect::none())
        }
      }
    TrayEventReceived(event) =>
      tray_event_received(
        model,
        event,
        controls,
        services.platform().quit_intent(),
        quit,
      )
    GlobalShortcutEventReceived(event) =>
      global_shortcut_event_received(model, event, controls)
    NotificationEventReceived(event) =>
      notification_event_received(model, event, controls)
    ClipboardChanged(event) => clipboard_changed(model, event, services)
  }
}

///|
fn poll_clipboard(
  model : Model,
  services : @services.AppServices,
) -> (Model, @moui.Effect[Msg]) {
  if model.clipboard_read_in_flight || model.clipboard_poll_in_flight_id != 0 {
    return (model, @moui.Effect::none())
  }
  let request_id = model.clipboard_poll_request_id + 1
  let observed_version = model.clipboard_capture_version
  let updated = {
    ..model,
    clipboard_read_in_flight: true,
    clipboard_poll_request_id: request_id,
    clipboard_poll_in_flight_id: request_id,
    clipboard_poll_in_flight_version: observed_version,
  }
  let effect = services
    .clipboard()
    .read_text()
    .effect(map=result => ClipboardReadCompleted(request_id, result))
  (updated, effect)
}

///|
fn clipboard_changed(
  model : Model,
  event : @services.ClipboardChangeEvent,
  services : @services.AppServices,
) -> (Model, @moui.Effect[Msg]) {
  // Only text events carry a capturable payload; image/other formats have no
  // text snapshot, so fall back to a fresh read to observe the current state.
  match event.kind {
    @services.ClipboardChangeKind::Text => {
      match event.text {
        Some(text) => {
          // A delivered event is newer than any poll already in flight. Bump
          // the capture generation and clear the active poll so stale read
          // completions cannot replace this event snapshot.
          let invalidated = clear_clipboard_poll(model)
          let versioned = {
            ..invalidated,
            clipboard_capture_version: model.clipboard_capture_version + 1,
          }
          clipboard_text_captured(versioned, text, services, bump_version=false)
        }
        None => poll_clipboard(model, services)
      }
    }
    _ => poll_clipboard(model, services)
  }
}

///|
fn clear_clipboard_poll(model : Model) -> Model {
  {
    ..model,
    clipboard_read_in_flight: false,
    clipboard_poll_in_flight_id: 0,
    clipboard_poll_in_flight_version: 0,
  }
}

///|
fn clipboard_read_completed(
  model : Model,
  request_id : Int32,
  result : @services.ServiceTaskResult[String],
  services : @services.AppServices,
) -> (Model, @moui.Effect[Msg]) {
  let active_request_id = model.clipboard_poll_in_flight_id
  let observed_version = model.clipboard_poll_in_flight_version
  let applies = request_id != 0 &&
    request_id == active_request_id &&
    observed_version == model.clipboard_capture_version
  if !applies {
    trace_marker(
      "MODESK_TRACE clipboard_read",
      "outcome=IgnoredStale request_id=" +
      request_id.to_string() +
      " active_request_id=" +
      active_request_id.to_string() +
      " observed_version=" +
      observed_version.to_string() +
      " capture_version=" +
      model.clipboard_capture_version.to_string(),
    )
    if request_id != 0 && request_id == active_request_id {
      return (clear_clipboard_poll(model), @moui.Effect::none())
    }
    return (model, @moui.Effect::none())
  }
  let cleared = clear_clipboard_poll(model)
  match result {
    Success(text) => clipboard_text_captured(cleared, text, services)
    Failure(error) => clipboard_read_failed(cleared, error)
    Cancelled => clipboard_read_cancelled(cleared)
  }
}

///|
fn clipboard_text_captured(
  model : Model,
  text : String,
  services : @services.AppServices,
  bump_version~ : Bool = true,
) -> (Model, @moui.Effect[Msg]) {
  let cleared = clear_clipboard_poll(model)
  if text == model.last_clipboard_text {
    return (
      {
        ..cleared,
        clipboard_status: "Unchanged: clipboard text matches last capture",
        last_clipboard_error: "",
      },
      @moui.Effect::none(),
    )
  }
  let capture_version = if bump_version {
    model.clipboard_capture_version + 1
  } else {
    model.clipboard_capture_version
  }
  let next_sequence = model.sequence + 1
  let notification_id = "modesk-clipboard-" + next_sequence.to_string()
  let history = history_add(model.history, text, model.history_limit)
  let changed = text.trim().to_owned() != ""
  let updated = note_event(
    {
      ..cleared,
      clipboard_capture_version: capture_version,
      clipboard_status: if changed {
        "Changed: captured clipboard text"
      } else {
        "Changed: clipboard cleared"
      },
      notification_status: "Requested: " + notification_id,
      history,
      sequence: next_sequence,
      last_clipboard_text: text,
      last_clipboard_error: "",
    },
    if changed {
      "clipboard changed -> history #" +
      next_sequence.to_string() +
      ": " +
      preview_text(text, 60)
    } else {
      "clipboard cleared -> notification #" + next_sequence.to_string()
    },
  )
  trace_marker(
    "MODESK_EVENT clipboard_read",
    "changed=true sequence=" +
    next_sequence.to_string() +
    " item_chars=" +
    text.to_array().length().to_string() +
    " history_count=" +
    history.length().to_string(),
  )
  trace_marker(
    "MODESK_TRACE notification_request",
    "id=" + notification_id + " reason=clipboard-changed action=open",
  )
  let persist_effect = services
    .files()
    .write_text(model.history_path, encode_history(history))
    .effect(map=result => HistoryPersistCompleted(result))
  let notification = @services.NotificationRequest::new(
    id=notification_id,
    title="MoDesk clipboard changed",
    body=if changed {
      "Saved to history #" +
      next_sequence.to_string() +
      ": " +
      preview_text(text, 80)
    } else {
      "Clipboard cleared; history was not changed"
    },
    actions=[
      @services.NotificationAction::new(
        id=NOTIFICATION_ACTION_OPEN,
        label="Open MoDesk",
      ),
    ],
  )
  let notify_effect = services
  .platform()
  .notifications()
  .notify(notification)
  .effect(map=result => NotificationCompleted(
    notification_id,
    notification,
    false,
    result,
  ))
  (updated, @moui.Effect::batch([persist_effect, notify_effect]))
}

///|
fn clipboard_read_failed(
  model : Model,
  error : @services.ServiceError,
) -> (Model, @moui.Effect[Msg]) {
  let failure_key = error.code + ":" + error.message
  let changed_error = failure_key != model.last_clipboard_error
  let base = {
    ..model,
    clipboard_read_in_flight: false,
    clipboard_poll_in_flight_id: 0,
    clipboard_poll_in_flight_version: 0,
    clipboard_status: "Unavailable: " + error.code + ": " + error.message,
    last_clipboard_error: failure_key,
  }
  if changed_error {
    trace_marker(
      "MODESK_UNAVAILABLE clipboard_read",
      "code=" + error.code + " message=" + error.message,
    )
    (
      note_event(
        base,
        "clipboard read unavailable: " + error.code + " - " + error.message,
      ),
      @moui.Effect::none(),
    )
  } else {
    (base, @moui.Effect::none())
  }
}

///|
fn clipboard_read_cancelled(model : Model) -> (Model, @moui.Effect[Msg]) {
  let failure_key = "cancelled"
  let changed_error = failure_key != model.last_clipboard_error
  let base = {
    ..model,
    clipboard_read_in_flight: false,
    clipboard_poll_in_flight_id: 0,
    clipboard_poll_in_flight_version: 0,
    clipboard_status: "Cancelled",
    last_clipboard_error: failure_key,
  }
  if changed_error {
    trace_marker("MODESK_RESULT clipboard_read", "outcome=Cancelled")
    (note_event(base, "clipboard read cancelled"), @moui.Effect::none())
  } else {
    (base, @moui.Effect::none())
  }
}

///|
fn tray_event_received(
  model : Model,
  event : @services.TrayEvent,
  controls : @services.WindowControlSource,
  quit_intent : @services.QuitIntentSource,
  quit : () -> Unit,
) -> (Model, @moui.Effect[Msg]) {
  let kind = tray_event_kind(event.kind)
  let action = match event.action_id {
    Some(id) => " action=" + id
    None => ""
  }
  trace_marker(
    "MODESK_EVENT tray",
    "id=" + event.id + " kind=" + kind + action,
  )
  match event.kind {
    Activated => {
      let updated = show_window(model, controls, "tray Activated")
      (updated, @moui.Effect::none())
    }
    Action =>
      match event.action_id {
        Some("open") => {
          let updated = show_window(model, controls, "tray Action open")
          (updated, @moui.Effect::none())
        }
        Some("quit") => {
          println("MODESK_TRACE tray_quit id=" + event.id + " action=quit")
          match quit_intent.request() {
            Queued => {
              trace_marker(
                "MODESK_RESULT tray_quit",
                "outcome=Queued id=" + event.id + " action=quit",
              )
              (
                note_event(model, "tray Quit action queued for host drain"),
                @moui.Effect::none(),
              )
            }
            Unavailable(reason) => {
              trace_marker(
                "MODESK_RESULT tray_quit",
                "outcome=Unavailable id=" +
                event.id +
                " action=quit reason=" +
                reason,
              )
              let updated = note_event(
                model,
                "tray Quit intent unavailable; invoking injected quit callback",
              )
              let effect = @moui.Effect::run(
                key="modesk:quit",
                run=_dispatch => quit(),
              )
              (updated, effect)
            }
          }
        }
        Some(other) => {
          trace_marker(
            "MODESK_UNAVAILABLE tray_action",
            "action=" + other + " reason=unsupported action id",
          )
          (
            note_event(model, "tray action ignored: " + other),
            @moui.Effect::none(),
          )
        }
        None => {
          trace_marker(
            "MODESK_UNAVAILABLE tray_action",
            "reason=Action event missing action id",
          )
          (
            note_event(model, "tray Action event ignored: missing action id"),
            @moui.Effect::none(),
          )
        }
      }
    SecondaryActivated => (
      note_event(model, "tray SecondaryActivated observed"),
      @moui.Effect::none(),
    )
    MenuOpened => (
      note_event(model, "tray MenuOpened observed"),
      @moui.Effect::none(),
    )
  }
}

///|
fn global_shortcut_event_received(
  model : Model,
  event : @services.GlobalShortcutEvent,
  controls : @services.WindowControlSource,
) -> (Model, @moui.Effect[Msg]) {
  trace_marker(
    "MODESK_EVENT global_shortcut",
    "id=" + event.id + " shortcut=Ctrl+Shift+D",
  )
  if event.id != SHORTCUT_ID {
    trace_marker(
      "MODESK_UNAVAILABLE shortcut_event",
      "id=" + event.id + " reason=unknown shortcut id",
    )
    return (
      note_event(model, "unexpected shortcut event ignored: " + event.id),
      @moui.Effect::none(),
    )
  }
  if model.visible {
    let updated = hide_window(model, controls, "global shortcut Ctrl+Shift+D")
    (
      note_event(
        updated,
        "Ctrl+Shift+D event -> hide intent requested (minimize)",
      ),
      @moui.Effect::none(),
    )
  } else {
    let updated = show_window(
      model,
      controls,
      "global shortcut Ctrl+Shift+D",
    )
    (
      note_event(updated, "Ctrl+Shift+D event -> show intent requested"),
      @moui.Effect::none(),
    )
  }
}

///|
fn notification_event_received(
  model : Model,
  event : @services.NotificationEvent,
  controls : @services.WindowControlSource,
) -> (Model, @moui.Effect[Msg]) {
  let kind = notification_event_kind(event.kind)
  let action = match event.action_id {
    Some(id) => " action=" + id
    None => ""
  }
  trace_marker(
    "MODESK_EVENT notification",
    "id=" + event.id + " kind=" + kind + action,
  )
  let should_show = match event.kind {
    Opened => true
    Action =>
      match event.action_id {
        Some("open") => true
        _ => false
      }
    Dismissed => false
  }
  let base = {
    ..model,
    notification_status: kind +
      (match event.action_id {
        Some(id) => " action=" + id
        None => ""
      }),
  }
  if should_show {
    let shown = show_window(
      base,
      controls,
      "notification " + kind + action,
    )
    (
      note_event(shown, "notification action opened MoDesk visibility intent"),
      @moui.Effect::none(),
    )
  } else {
    (
      note_event(base, "notification event observed: " + kind + action),
      @moui.Effect::none(),
    )
  }
}
