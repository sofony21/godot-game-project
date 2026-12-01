extends Node

signal connection_changed(is_connected: bool)

const DEAD_ZONE := 0.2

var _axis_x := 0.0
var _a_held := false
var _start_held := false
var _jump_just_pressed := false
var _start_just_pressed := false
var _was_connected := false
var _suppress_until_neutral := false
var _browser_events: Array[bool] = []
var _browser_window: JavaScriptObject
var _connected_callback: JavaScriptObject
var _disconnected_callback: JavaScriptObject

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("web"):
		_browser_window = JavaScriptBridge.get_interface("window")
		_connected_callback = JavaScriptBridge.create_callback(_on_browser_gamepad_connected)
		_disconnected_callback = JavaScriptBridge.create_callback(_on_browser_gamepad_disconnected)
		_browser_window.addEventListener("gamepadconnected", _connected_callback)
		_browser_window.addEventListener("gamepaddisconnected", _disconnected_callback)

func _process(_delta: float) -> void:
	_jump_just_pressed = false
	_start_just_pressed = false
	var state := _poll_browser_gamepad() if OS.has_feature("web") else _poll_native_gamepad()
	var focused := bool(state.get("focused", true))
	var connected := bool(state.get("connected", false))
	if not focused:
		_release_all_inputs(true)
		_update_connection_state(connected)
		return
	if not connected:
		if _was_connected:
			_release_all_inputs(true)
		else:
			_axis_x = 0.0
			_a_held = false
			_start_held = false
		_update_connection_state(false)
		return
	_update_connection_state(true)
	var axes: Array = state.get("axes", [])
	var buttons: Array = state.get("buttons", [])
	var raw_axis := float(axes[0]) if axes.size() > 0 else 0.0
	var a_down := _button_down(buttons, 0)
	var start_down := _button_down(buttons, 9)
	var dpad_left := _button_down(buttons, 14)
	var dpad_right := _button_down(buttons, 15)
	var neutral := absf(raw_axis) < DEAD_ZONE and not a_down and not start_down and not dpad_left and not dpad_right
	if _suppress_until_neutral:
		if neutral:
			_suppress_until_neutral = false
		else:
			_axis_x = 0.0
			_a_held = false
			_start_held = false
			_jump_just_pressed = false
			_start_just_pressed = false
		return
	var previous_a := _a_held
	var previous_start := _start_held
	if absf(raw_axis) < DEAD_ZONE:
		raw_axis = 0.0
	var dpad_axis := float(int(dpad_right) - int(dpad_left))
	_axis_x = clampf(raw_axis + dpad_axis, -1.0, 1.0)
	_a_held = a_down
	_start_held = start_down
	_jump_just_pressed = a_down and not previous_a
	_start_just_pressed = start_down and not previous_start

func get_axis_x() -> float:
	return _axis_x

func is_jump_held() -> bool:
	return _a_held

func take_jump_press() -> bool:
	var pressed := _jump_just_pressed
	_jump_just_pressed = false
	return pressed

func take_start_press() -> bool:
	var pressed := _start_just_pressed
	_start_just_pressed = false
	return pressed

func suppress_until_neutral() -> void:
	_release_all_inputs(true)

func _button_down(buttons: Array, button_index: int) -> bool:
	return button_index < buttons.size() and bool(buttons[button_index])

func _poll_browser_gamepad() -> Dictionary:
	var script := """
	(() => {
	  const focused = !document.hidden && (!document.hasFocus || document.hasFocus());
	  const pads = navigator.getGamepads ? navigator.getGamepads() : [];
	  let pad = null;
	  for (let i = 0; i < pads.length; i++) {
	    if (pads[i] && pads[i].connected) { pad = pads[i]; break; }
	  }
	  if (!pad) return JSON.stringify({focused, connected:false, axes:[], buttons:[]});
	  return JSON.stringify({
	    focused,
	    connected:true,
	    axes:Array.from(pad.axes || []),
	    buttons:Array.from(pad.buttons || [], b => !!(b.pressed || b.value > 0.5))
	  });
	})()
	"""
	var raw_result: Variant = JavaScriptBridge.eval(script)
	var parsed: Variant = JSON.parse_string(str(raw_result))
	if parsed is Dictionary:
		return parsed as Dictionary
	return {"focused": true, "connected": false, "axes": [], "buttons": []}

func _poll_native_gamepad() -> Dictionary:
	var focused := true
	if DisplayServer.get_name() != "headless":
		focused = DisplayServer.window_is_focused()
	var joypads := Input.get_connected_joypads()
	if joypads.is_empty():
		return {"focused": focused, "connected": false, "axes": [], "buttons": []}
	var device_id: int = joypads[0]
	var axes := [Input.get_joy_axis(device_id, JOY_AXIS_LEFT_X)]
	var buttons: Array[bool] = []
	buttons.resize(16)
	buttons[0] = Input.is_joy_button_pressed(device_id, JOY_BUTTON_A)
	buttons[9] = Input.is_joy_button_pressed(device_id, JOY_BUTTON_START)
	buttons[12] = Input.is_joy_button_pressed(device_id, JOY_BUTTON_DPAD_UP)
	buttons[13] = Input.is_joy_button_pressed(device_id, JOY_BUTTON_DPAD_DOWN)
	buttons[14] = Input.is_joy_button_pressed(device_id, JOY_BUTTON_DPAD_LEFT)
	buttons[15] = Input.is_joy_button_pressed(device_id, JOY_BUTTON_DPAD_RIGHT)
	return {"focused": focused, "connected": true, "axes": axes, "buttons": buttons}

func _update_connection_state(connected: bool) -> void:
	if connected == _was_connected:
		if _browser_events.is_empty():
			return
		for event_state in _browser_events:
			connection_changed.emit(event_state)
		_browser_events.clear()
		return
	_was_connected = connected
	if _browser_events.is_empty():
		connection_changed.emit(connected)
	else:
		for event_state in _browser_events:
			connection_changed.emit(event_state)
		_browser_events.clear()
	if not connected:
		_release_all_inputs(true)

func _release_all_inputs(suppress_until_neutral: bool) -> void:
	_axis_x = 0.0
	_a_held = false
	_start_held = false
	_jump_just_pressed = false
	_start_just_pressed = false
	_suppress_until_neutral = suppress_until_neutral

func _on_browser_gamepad_connected(_arguments: Array) -> void:
	_browser_events.append(true)

func _on_browser_gamepad_disconnected(_arguments: Array) -> void:
	_browser_events.append(false)
