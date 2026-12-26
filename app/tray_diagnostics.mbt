///|
priv enum TrayDiagnosticEarlyOutcome {
  EarlyPending
  EarlySuccess
  EarlyFailure
  EarlyCancelled
}

///|
/// Opt-in coordination object shared by the app program and the Windows host.
/// The runtime subscription installs the dispatch callback; the host invokes
/// `fire()` once after the first presented frame to request one delayed
/// `tray_set` retry through the normal effect path.
pub struct TrayDiagnostics {
  priv clock_value : (() -> Double)?
  priv context_value : String
  priv context_provider : (() -> String)?
  priv start_ms : Double?
  priv retry_delay_ms : Int32
  priv mut first_frame_ms : Double?
  priv mut dispatch_value : ((Msg) -> Unit)?
  priv mut dispatch_token : Int32
  priv mut fired_value : Bool
  priv mut retry_claim_value : Bool
  priv mut early_outcome : TrayDiagnosticEarlyOutcome
}

///|
pub fn TrayDiagnostics::new(
  clock~ : (() -> Double)? = None,
  context~ : String = "unspecified",
  context_provider~ : (() -> String)? = None,
  retry_delay_ms~ : Int32 = 1200,
) -> TrayDiagnostics {
  let start_ms = match clock {
    Some(read_clock) => Some(read_clock())
    None => None
  }
  let delay_ms = if retry_delay_ms < 0 {
    0
  } else if retry_delay_ms > 10000 {
    10000
  } else {
    retry_delay_ms
  }
  {
    clock_value: clock,
    context_value: context,
    context_provider,
    start_ms,
    retry_delay_ms: delay_ms,
    first_frame_ms: None,
    dispatch_value: None,
    dispatch_token: 0,
    fired_value: false,
    retry_claim_value: false,
    early_outcome: EarlyPending,
  }
}

///|
fn TrayDiagnostics::install(
  self : TrayDiagnostics,
  dispatch : (Msg) -> Unit,
) -> (() -> Unit)? {
  self.dispatch_token = self.dispatch_token + 1
  let token = self.dispatch_token
  self.dispatch_value = Some(dispatch)
  Some(() => if self.dispatch_token == token { self.dispatch_value = None })
}

///|
/// Call once per presented frame. The first call records the first-frame
/// timestamp; after `retry_delay_ms` has elapsed, the first available dispatch
/// queues at most one delayed retry. Calls before the runtime subscription
/// starts or after its cleanup cannot queue duplicates.
pub fn TrayDiagnostics::fire(self : TrayDiagnostics) -> Bool {
  if self.fired_value {
    return false
  }
  match self.clock_value {
    Some(read_clock) => {
      let now_ms = read_clock()
      let first_frame_ms = match self.first_frame_ms {
        Some(value) => value
        None => {
          self.first_frame_ms = Some(now_ms)
          now_ms
        }
      }
      if now_ms - first_frame_ms < self.retry_delay_ms.to_double() {
        return false
      }
    }
    None => ()
  }
  match self.dispatch_value {
    Some(dispatch) => {
      self.fired_value = true
      dispatch(TrayDiagnosticRetry)
      true
    }
    None => false
  }
}

///|
fn TrayDiagnostics::claim_retry(self : TrayDiagnostics) -> Bool {
  if self.retry_claim_value {
    false
  } else {
    self.retry_claim_value = true
    true
  }
}

///|
fn TrayDiagnostics::record_early(
  self : TrayDiagnostics,
  outcome : TrayDiagnosticEarlyOutcome,
) -> Unit {
  self.early_outcome = outcome
}

///|
fn TrayDiagnostics::early_succeeded(self : TrayDiagnostics) -> Bool {
  match self.early_outcome {
    EarlySuccess => true
    EarlyPending | EarlyFailure | EarlyCancelled => false
  }
}

///|
fn tray_diagnostic_fields(
  diagnostics : TrayDiagnostics,
  trigger~ : String,
  attempt~ : String,
) -> String {
  let raw_context = match diagnostics.context_provider {
    Some(read_context) => read_context()
    None => diagnostics.context_value
  }
  let context = if raw_context.trim().to_owned() == "" {
    "unspecified"
  } else {
    raw_context
  }
  match diagnostics.clock_value {
    Some(read_clock) => {
      let now_ms = read_clock()
      let timestamp = now_ms.to_int().to_string()
      let elapsed = match diagnostics.start_ms {
        Some(start_ms) => (now_ms - start_ms).to_int().to_string()
        None => "unavailable"
      }
      "attempt=" +
      attempt +
      " trigger=" +
      trigger +
      " timestamp_ms=" +
      timestamp +
      " elapsed_ms=" +
      elapsed +
      " context=" +
      context
    }
    None =>
      "attempt=" +
      attempt +
      " trigger=" +
      trigger +
      " timestamp_ms=unavailable elapsed_ms=unavailable context=" +
      context
  }
}

///|
fn trace_tray_diagnostic(
  diagnostics : TrayDiagnostics,
  trigger~ : String,
  attempt~ : String,
  outcome~ : String,
  code~ : String,
  message~ : String,
) -> Unit {
  trace_marker(
    "MODESK_DIAG tray_set",
    tray_diagnostic_fields(diagnostics, trigger~, attempt~) +
    " outcome=" +
    outcome +
    " code=" +
    code +
    " message=" +
    message,
  )
}

///|
fn tray_set_completed(
  model : Model,
  result : @services.ServiceTaskResult[Unit],
  diagnostics : TrayDiagnostics?,
) -> (Model, @moui.Effect[Msg]) {
  match result {
    Success(_) => {
      let updated = note_event(
        { ..model, tray_status: "Configured: Open / Quit", },
        "tray.set succeeded: Open / Quit",
      )
      trace_marker("MODESK_RESULT tray_set", "outcome=Success")
      match diagnostics {
        Some(value) => {
          value.record_early(EarlySuccess)
          trace_tray_diagnostic(
            value,
            trigger="runtime-init",
            attempt="early",
            outcome="Success",
            code="-",
            message="-",
          )
        }
        None => ()
      }
      (updated, @moui.Effect::none())
    }
    Failure(error) => {
      let updated = note_event(
        {
          ..model,
          tray_status: "Unavailable: " + error.code + ": " + error.message,
        },
        "tray.set unavailable: " + error.code + " - " + error.message,
      )
      trace_marker(
        "MODESK_RESULT tray_set",
        "outcome=Failure code=" + error.code + " message=" + error.message,
      )
      match diagnostics {
        Some(value) => {
          value.record_early(EarlyFailure)
          trace_tray_diagnostic(
            value,
            trigger="runtime-init",
            attempt="early",
            outcome="Failure",
            code=error.code,
            message=error.message,
          )
        }
        None => ()
      }
      (updated, @moui.Effect::none())
    }
    Cancelled => {
      let updated = note_event(
        { ..model, tray_status: "Cancelled", },
        "tray.set cancelled",
      )
      trace_marker("MODESK_RESULT tray_set", "outcome=Cancelled")
      match diagnostics {
        Some(value) => {
          value.record_early(EarlyCancelled)
          trace_tray_diagnostic(
            value,
            trigger="runtime-init",
            attempt="early",
            outcome="Cancelled",
            code="-",
            message="-",
          )
        }
        None => ()
      }
      (updated, @moui.Effect::none())
    }
  }
}

///|
fn tray_diagnostic_retry(
  model : Model,
  services : @services.AppServices,
  diagnostics : TrayDiagnostics?,
) -> (Model, @moui.Effect[Msg]) {
  match diagnostics {
    Some(value) if value.claim_retry() => {
      let trigger = "first-frame-presented+" +
        value.retry_delay_ms.to_string() +
        "ms"
      trace_marker(
        "MODESK_DIAG tray_set_queued",
        tray_diagnostic_fields(value, trigger~, attempt="delayed"),
      )
      let updated = note_event(
        model,
        "diagnostic delayed tray retry queued: trigger=" + trigger,
      )
      (updated, diagnostic_tray_set_effect(services, tray_item()))
    }
    _ => (model, @moui.Effect::none())
  }
}

///|
fn tray_diagnostic_set_completed(
  model : Model,
  result : @services.ServiceTaskResult[Unit],
  diagnostics : TrayDiagnostics?,
) -> (Model, @moui.Effect[Msg]) {
  match diagnostics {
    None => (model, @moui.Effect::none())
    Some(value) =>
      match result {
        Success(_) => {
          let status = if value.early_succeeded() {
            "Configured: Open / Quit"
          } else {
            "Configured after first-frame diagnostic retry: Open / Quit"
          }
          let updated = note_event(
            { ..model, tray_status: status, },
            "diagnostic delayed tray.set succeeded after first presented frame",
          )
          trace_marker("MODESK_RESULT tray_set_delayed", "outcome=Success")
          trace_tray_diagnostic(
            value,
            trigger="first-frame-presented+" +
              value.retry_delay_ms.to_string() +
              "ms",
            attempt="delayed",
            outcome="Success",
            code="-",
            message="-",
          )
          (updated, @moui.Effect::none())
        }
        Failure(error) => {
          let status = if value.early_succeeded() {
            "Configured: Open / Quit"
          } else {
            "Unavailable after first-frame diagnostic retry: " +
            error.code +
            ": " +
            error.message
          }
          let updated = note_event(
            { ..model, tray_status: status, },
            "diagnostic delayed tray.set unavailable: " +
            error.code +
            " - " +
            error.message,
          )
          trace_marker(
            "MODESK_RESULT tray_set_delayed",
            "outcome=Failure code=" + error.code + " message=" + error.message,
          )
          trace_tray_diagnostic(
            value,
            trigger="first-frame-presented+" +
              value.retry_delay_ms.to_string() +
              "ms",
            attempt="delayed",
            outcome="Failure",
            code=error.code,
            message=error.message,
          )
          (updated, @moui.Effect::none())
        }
        Cancelled => {
          let status = if value.early_succeeded() {
            "Configured: Open / Quit"
          } else {
            "Cancelled after first-frame diagnostic retry"
          }
          let updated = note_event(
            { ..model, tray_status: status, },
            "diagnostic delayed tray.set cancelled after first presented frame",
          )
          trace_marker("MODESK_RESULT tray_set_delayed", "outcome=Cancelled")
          trace_tray_diagnostic(
            value,
            trigger="first-frame-presented+" +
              value.retry_delay_ms.to_string() +
              "ms",
            attempt="delayed",
            outcome="Cancelled",
            code="-",
            message="-",
          )
          (updated, @moui.Effect::none())
        }
      }
  }
}
