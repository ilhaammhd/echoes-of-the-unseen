class_name NetBroadcast
extends RefCounted
## RPC fan-out helpers that only reach peers allowed to receive the message.
##
## Plain `rpc()` reaches EVERY connected ENet peer, including connections that never
## registered or are being rejected. All host broadcasts go through these helpers instead.

## Registered lobby/match members (autoload-level state such as phase, timer, lobby roster).
static func to_registered(node: Node, method: StringName, args: Array = [], include_self: bool = true) -> void:
	for pid in LobbyManager.get_registered_client_ids():
		node.callv("rpc_id", [pid, method] + args)
	if include_self:
		node.callv(method, args)

## Members whose game scene has finished loading (RPCs addressed to nodes inside main.tscn).
static func to_scene_ready(node: Node, method: StringName, args: Array = [], include_self: bool = true, exclude_peer: int = 0) -> void:
	for pid in LobbyManager.get_scene_ready_client_ids():
		if pid != exclude_peer:
			node.callv("rpc_id", [pid, method] + args)
	if include_self:
		node.callv(method, args)
