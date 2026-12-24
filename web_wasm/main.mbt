///|
#export_name("_start")
pub fn start() -> Unit {
  let runtime = @runtime.new_program_with_dimensions(
    program=@app.program(
      environment=@web.app_environment(),
      config=@app.Config::new(history_path="modesk-clipboard-history.json"),
    ),
    width=1000.0,
    height=700.0,
  )
  @apphost.run_app("MoDesk", runtime)
    .render_all(@webgpu_adapter.from_env())
    .backend(@web.entry())
    .run()
}

///|
#export_name("web_dispatch_event")
pub fn web_dispatch_event(
  kind : Int,
  raw_id : Int,
  arg0 : Int,
  arg1 : Int,
  argd : Double,
  text_id : Int,
) -> Unit {
  @web.web_dispatch_event(kind, raw_id, arg0, arg1, argd, text_id)
}

///|
#export_name("web_dispatch_pointer_input")
pub fn web_dispatch_pointer_input(
  raw_id : Int,
  kind : Int,
  x_px : Double,
  y_px : Double,
  delta_x_px : Double,
  delta_y_px : Double,
  button : Int,
  modifiers : Int,
  pointer_id : Int,
  pressure : Double,
) -> Int {
  @web.web_dispatch_pointer_input(
    raw_id,
    kind,
    x_px,
    y_px,
    delta_x_px,
    delta_y_px,
    button,
    modifiers,
    pointer_id,
    pressure,
  )
}

///|
#export_name("web_dispatch_route")
pub fn web_dispatch_route(source_code : Int, text_id : Int) -> Unit {
  @web.web_dispatch_route(source_code, text_id)
}

///|
#export_name("web_dispatch_semantics_action")
pub fn web_dispatch_semantics_action(
  raw_id : Int,
  node_id_text_id : Int,
  generation_text_id : Int,
  action_code : Int,
  value_id : Int,
  direction_code : Int,
) -> Unit {
  @web.web_dispatch_semantics_action(
    raw_id,
    node_id_text_id,
    generation_text_id,
    action_code,
    value_id,
    direction_code,
  )
}

///|
#export_name("web_complete_async_clipboard_read")
pub fn web_complete_async_clipboard_read(
  request_id : Int,
  ok : Bool,
  text_id : Int,
) -> Unit {
  @web.web_complete_async_clipboard_read(request_id, ok, text_id)
}

///|
#export_name("web_complete_async_file_dialog")
pub fn web_complete_async_file_dialog(
  request_id : Int,
  ok : Bool,
  text_id : Int,
) -> Unit {
  @web.web_complete_async_file_dialog(request_id, ok, text_id)
}
