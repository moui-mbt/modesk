///|
using @views { badge, button, card, center, column, divider, row, text }

///|
fn status_line(label : String, value : String) -> @moui.View[Msg] {
  row(
    [
      text(label, width=160.0).title(),
      text(value, width=600.0, wrap=true).caption(),
    ],
    spacing=10.0,
    align=Center,
  )
}

///|
fn history_rows(model : Model) -> Array[@moui.View[Msg]] {
  let rows : Array[@moui.View[Msg]] = []
  let count = if model.history.length() < HISTORY_VIEW_ROWS {
    model.history.length()
  } else {
    HISTORY_VIEW_ROWS
  }
  for index in 0..<count {
    let entry = model.history[index]
    rows.push(
      button(
        "Copy back #" +
        (index + 1).to_string() +
        " · " +
        preview_text(entry, 74),
        on_click=ClipboardWriteRequested(entry),
        width=760.0,
        label_align=TextStart,
        ellipsis=true,
      ),
    )
  }
  rows
}

///|
fn event_rows(model : Model) -> Array[@moui.View[Msg]] {
  let rows : Array[@moui.View[Msg]] = []
  let count = if model.event_log.length() < EVENT_VIEW_ROWS {
    model.event_log.length()
  } else {
    EVENT_VIEW_ROWS
  }
  for index in 0..<count {
    let event = model.event_log[index]
    rows.push(text("• " + event, width=760.0, wrap=true).caption())
  }
  rows
}

///|
const HISTORY_VIEW_ROWS : Int32 = 3

///|
const EVENT_VIEW_ROWS : Int32 = 5

///|
pub fn view(
  model : Model,
  controls : @services.WindowControlSource,
) -> @moui.View[Msg] {
  let visibility_label = if model.visible {
    "Window intent: visible"
  } else {
    "Window intent: hidden/minimized"
  }
  let history_content = match history_rows(model) {
    [] => column(
      [
        text(
          "No clipboard entries yet. Copy text in another app; clipboard change events (or the timer poll) capture it into JSON history.",
          width=680.0,
          wrap=true,
        ).caption(),
      ],
    )
    rows => column(rows, spacing=4.0)
  }
  let event_content = match event_rows(model) {
    [] => column(
      [text("No desktop-service events observed yet.", width=680.0).caption()],
    )
    rows => column(rows, spacing=3.0)
  }
  center(
    card(
      column(
        [
          row(
            [
              text("MoDesk").title(),
              badge(visibility_label),
              badge(
                "Ctrl+Shift+D · tray Open/Quit · clipboard JSON",
              ),
            ],
            spacing=10.0,
            align=Center,
          ),
          text(
            "Desktop-services evidence probe · MoUI 0.11.3 · poll " +
            model.poll_ms.to_int().to_string() +
            " ms · history limit " +
            model.history_limit.to_string(),
            width=740.0,
          ).caption(),
          divider(),
          status_line("Tray", model.tray_status),
          status_line("Global shortcut", model.shortcut_status),
          status_line("Clipboard", model.clipboard_status),
          status_line("Notifications", model.notification_status),
          status_line("History file", model.persistence_status),
          status_line(
            "Event sources",
            "tray=" +
            model.tray_events_available.to_string() +
            " shortcut=" +
            model.shortcut_events_available.to_string() +
            " notification=" +
            model.notification_events_available.to_string() +
            " timer=" +
            model.timer_available.to_string() +
            " clipboard_events=" +
            model.clipboard_events_available.to_string(),
          ),
          text(
            "Window control caps: minimize=" +
            controls.can_minimize().to_string() +
            " maximize=" +
            controls.can_maximize().to_string() +
            " fullscreen=" +
            controls.can_toggle_fullscreen().to_string() +
            " · show/unminimize=" +
            controls.can_show().to_string() +
            " · intent: " +
            model.window_status,
            width=800.0,
            wrap=true,
          ).caption(),
          text("History path: " + model.history_path, width=800.0).mono(),
          row(
            [
              text("Clipboard history").title(),
              text(
                "newest 3 · model limit " +
                model.history_limit.to_string(),
              ).caption(),
              button(
                "Poll clipboard now",
                on_click=PollClipboard,
                width=170.0,
              ),
            ],
            justify=Between,
            align=Center,
          ),
          history_content,
          row(
            [
              text("Recent desktop-service events").title(),
              text("newest 5 · model max 14").caption(),
            ],
            justify=Between,
            align=Center,
          ),
          event_content,
        ],
        spacing=5.0,
      ),
      width=840.0,
      height=640.0,
      padding=18.0,
      fill=true,
    ),
  )
}
