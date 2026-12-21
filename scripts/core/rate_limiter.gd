class_name RateLimiter
extends RefCounted
## Sliding-window rate limiter keyed by an arbitrary value (usually a peer id).
## Used by the host to reject floods of client requests (chat, accusations, interactions).

var _max_events: int
var _window_ms: int
var _history: Dictionary = {} # key -> Array of int timestamps (ms)

func _init(max_events: int, window_sec: float) -> void:
	_max_events = maxi(1, max_events)
	_window_ms = maxi(1, int(window_sec * 1000.0))

## Returns true and records the event if `key` is still under its limit.
## `now_ms` can be injected for deterministic tests.
func allow(key: Variant, now_ms: int = -1) -> bool:
	var now := now_ms if now_ms >= 0 else Time.get_ticks_msec()
	var stamps: Array = _history.get(key, [])
	var fresh: Array = []
	for stamp in stamps:
		if now - int(stamp) < _window_ms:
			fresh.append(stamp)
	if fresh.size() >= _max_events:
		_history[key] = fresh
		return false
	fresh.append(now)
	_history[key] = fresh
	return true

func forget(key: Variant) -> void:
	_history.erase(key)

func clear() -> void:
	_history.clear()
