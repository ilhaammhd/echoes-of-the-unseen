#!/usr/bin/env node
/**
 * ECHOES OF THE UNSEEN — Authoritative Friends-Only Multiplayer Server
 * Zero external npm dependencies (uses pure Node.js built-in http & crypto RFC 6455 WebSocket).
 *
 * Security & Milestone 3 Guarantees:
 * - Private 6-char invite-code rooms only (no public room scraping endpoint).
 * - Server-authoritative roles, hidden objectives, clues, anchor progress, voting, and outcomes.
 * - Client-submitted role/outcome fields are strictly ignored.
 * - Ephemeral reconnect tokens + automatic host migration on disconnect.
 * - Automated chat rate-limiting, profanity filtering, and player abuse reporting.
 */

const http = require("node:http");
const crypto = require("node:crypto");

const PORT = Number(process.env.PORT || 8787);
const INVITE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const VALID_TARGETS = new Set(["phone", "mirror", "door", "journal", "clock", "radio", "photograph"]);
const BANNED_WORDS = ["slur1", "slur2", "kill yourself", "kys", "hatecrime", "fuck", "shit", "bitch", "asshole"];

const rooms = new Map(); // inviteCode -> RoomState
const tokenRegistry = new Map(); // reconnectToken -> { peerId, inviteCode }
const moderationReports = [];

function generateInviteCode() {
  for (let attempt = 0; attempt < 50; attempt++) {
    let code = "";
    for (let i = 0; i < 6; i++) {
      code += INVITE_CHARS[crypto.randomInt(0, INVITE_CHARS.length)];
    }
    if (!rooms.has(code)) return code;
  }
  return "RM" + crypto.randomInt(1000, 9999);
}

function sanitizeAlias(raw) {
  const cleaned = String(raw || "Sleeper").replace(/[^\w\s\-]/g, "").trim().slice(0, 18);
  return cleaned || "Sleeper";
}

function filterChatText(raw) {
  let text = String(raw || "").replace(/[\r\n\t]+/g, " ").trim().slice(0, 220);
  let flagged = false;
  for (const word of BANNED_WORDS) {
    const re = new RegExp(word.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"), "gi");
    if (re.test(text)) {
      flagged = true;
      text = text.replace(re, "***");
    }
  }
  return { text, flagged };
}

// --- Minimal Production RFC 6455 WebSocket Framing ---
class WSConnection {
  constructor(socket) {
    this.socket = socket;
    this.buffer = Buffer.alloc(0);
    this.alive = true;
    this.peerId = "p_" + crypto.randomBytes(5).toString("hex");
    this.reconnectToken = crypto.randomUUID();
    this.inviteCode = null;
    this.alias = "Sleeper";
    this.chatTimestamps = [];

    socket.on("data", (chunk) => this._onData(chunk));
    socket.on("end", () => this.close());
    socket.on("close", () => this._onClose());
    socket.on("error", () => this._onClose());
  }

  send(obj) {
    if (!this.alive || this.socket.destroyed) return;
    const payload = Buffer.from(JSON.stringify(obj), "utf8");
    const len = payload.length;
    let header;
    if (len < 126) {
      header = Buffer.alloc(2);
      header[0] = 0x81;
      header[1] = len;
    } else if (len < 65536) {
      header = Buffer.alloc(4);
      header[0] = 0x81;
      header[1] = 126;
      header.writeUInt16BE(len, 2);
    } else {
      header = Buffer.alloc(10);
      header[0] = 0x81;
      header[1] = 127;
      header.writeBigUInt64BE(BigInt(len), 2);
    }
    try {
      this.socket.write(Buffer.concat([header, payload]));
    } catch (_) {}
  }

  _onData(chunk) {
    this.buffer = Buffer.concat([this.buffer, chunk]);
    while (this.buffer.length >= 2) {
      const first = this.buffer[0];
      const second = this.buffer[1];
      const opcode = first & 0x0f;
      const masked = (second & 0x80) !== 0;
      let payloadLen = second & 0x7f;
      let offset = 2;

      if (payloadLen === 126) {
        if (this.buffer.length < 4) return;
        payloadLen = this.buffer.readUInt16BE(2);
        offset = 4;
      } else if (payloadLen === 127) {
        if (this.buffer.length < 10) return;
        const bigLen = this.buffer.readBigUInt64BE(2);
        if (bigLen > 1048576n) {
          this.close();
          return;
        }
        payloadLen = Number(bigLen);
        offset = 10;
      }

      const maskBytes = masked ? 4 : 0;
      if (this.buffer.length < offset + maskBytes + payloadLen) return;

      let payload = this.buffer.subarray(offset + maskBytes, offset + maskBytes + payloadLen);
      if (masked) {
        const mask = this.buffer.subarray(offset, offset + 4);
        const unmasked = Buffer.alloc(payloadLen);
        for (let i = 0; i < payloadLen; i++) {
          unmasked[i] = payload[i] ^ mask[i & 3];
        }
        payload = unmasked;
      }
      this.buffer = this.buffer.subarray(offset + maskBytes + payloadLen);

      if (opcode === 0x8) {
        this.close();
        return;
      } else if (opcode === 0x9) {
        // Ping -> Pong
        if (!this.socket.destroyed) {
          const pong = Buffer.from([0x8a, 0x00]);
          this.socket.write(pong);
        }
      } else if (opcode === 0x1) {
        try {
          const msg = JSON.parse(payload.toString("utf8"));
          handleClientMessage(this, msg);
        } catch (_) {
          this.send({ type: "error", message: "Malformed JSON packet." });
        }
      }
    }
  }

  close() {
    if (!this.alive) return;
    this.alive = false;
    try {
      this.socket.end(Buffer.from([0x88, 0x00]));
    } catch (_) {}
    handleDisconnect(this);
  }

  _onClose() {
    if (!this.alive) return;
    this.alive = false;
    handleDisconnect(this);
  }
}

// --- Room & Authoritative Match Logic ---
function createRoom(hostConn, alias) {
  const code = generateInviteCode();
  const room = {
    inviteCode: code,
    hostId: hostConn.peerId,
    phase: "LOBBY", // LOBBY | IN_MATCH | VOTING | ENDED
    players: new Map(),
    anchorsStabilized: 0,
    anchorsTarget: 6,
    corruption: 0,
    corruptionTarget: 5,
    lastTamperedTarget: null,
    lastTamperTime: 0,
    interactionCount: 0,
    votes: new Map(), // voterId -> targetPeerId | "skip"
    voteTimer: null,
    botTimer: null,
    createdAt: Date.now()
  };
  rooms.set(code, room);
  addPlayerToRoom(room, hostConn, alias, false);
  return room;
}

function addPlayerToRoom(room, conn, alias, isBot = false) {
  const peerId = isBot ? ("bot_" + crypto.randomBytes(3).toString("hex")) : conn.peerId;
  const palette = ["#d4a454", "#5aa897", "#c46b5e", "#7a89c2", "#b884b6", "#8ab068"];
  const color = palette[room.players.size % palette.length];
  const spawnAngle = (room.players.size * Math.PI * 0.45);
  const player = {
    peerId,
    alias: sanitizeAlias(alias),
    isBot,
    connected: true,
    conn: isBot ? null : conn,
    color,
    x: Math.sin(spawnAngle) * 1.6,
    y: 0.1,
    z: 2.6 + Math.cos(spawnAngle) * 0.8,
    yaw: 0.0,
    role: "UNASSIGNED", // Server-secret until match ends!
    secretObjective: "",
    objectiveCompleted: false,
    mutedByModeration: false,
    reportCount: 0,
    disconnectedAt: 0
  };
  room.players.set(peerId, player);
  if (!isBot && conn) {
    conn.inviteCode = room.inviteCode;
    conn.alias = player.alias;
    tokenRegistry.set(conn.reconnectToken, { peerId, inviteCode: room.inviteCode });
  }
  return player;
}

function publicRoomSnapshot(room, revealRoles = false) {
  const roster = [];
  for (const p of room.players.values()) {
    const entry = {
      peer_id: p.peerId,
      alias: p.alias,
      is_bot: p.isBot,
      connected: p.connected,
      is_host: p.peerId === room.hostId,
      color: p.color,
      x: p.x,
      y: p.y,
      z: p.z,
      yaw: p.yaw
    };
    if (revealRoles || room.phase === "ENDED") {
      entry.role = p.role;
      entry.secret_objective = p.secretObjective;
      entry.objective_completed = p.objectiveCompleted;
    }
    roster.push(entry);
  }
  return {
    invite_code: room.inviteCode,
    host_id: room.hostId,
    phase: room.phase,
    anchors_stabilized: room.anchorsStabilized,
    anchors_target: room.anchorsTarget,
    corruption: room.corruption,
    corruption_target: room.corruptionTarget,
    players: roster
  };
}

function broadcastRoom(room, packet) {
  for (const p of room.players.values()) {
    if (!p.isBot && p.connected && p.conn) {
      p.conn.send(packet);
    }
  }
}

function sendPrivateRole(player, room) {
  if (player.isBot || !player.connected || !player.conn) return;
  player.conn.send({
    type: "role_assigned",
    role: player.role,
    secret_objective: player.secretObjective,
    anchors_target: room.anchorsTarget,
    corruption_target: room.corruptionTarget
  });
}

function startMatch(room) {
  const ids = Array.from(room.players.keys());
  if (ids.length < 2) {
    return { ok: false, error: "Need at least 2 players (or add an AI Phantom seat) to start." };
  }
  room.phase = "IN_MATCH";
  room.anchorsStabilized = 0;
  room.anchorsTarget = Math.max(5, ids.length * 2);
  room.corruption = 0;
  room.corruptionTarget = 5;
  room.lastTamperedTarget = null;
  room.interactionCount = 0;
  room.votes.clear();

  // Authoritative secret role assignment using CSPRNG
  const hollowIndex = crypto.randomInt(0, ids.length);
  const witnessObjectives = [
    "Inspect the Wall Clock and Vacuum Tube Radio to cross-verify 03:17.",
    "Examine the Leather Journal and Tarnished Mirror for tampering traces.",
    "Answer the Rotary Telephone and inspect the Torn Photograph."
  ];

  ids.forEach((id, idx) => {
    const p = room.players.get(id);
    p.objectiveCompleted = false;
    p.visitedTargets = new Set();
    if (idx === hollowIndex) {
      p.role = "HOLLOW";
      p.secretObjective = "Sabotage Room 404 anchors by interacting with props in secret, and avoid ejection in the Council Vote.";
    } else {
      p.role = "WITNESS";
      p.secretObjective = witnessObjectives[idx % witnessObjectives.length];
    }
  });

  broadcastRoom(room, {
    type: "match_started",
    room: publicRoomSnapshot(room, false)
  });
  for (const p of room.players.values()) {
    sendPrivateRole(p, room);
  }

  // Start lightweight server bot behavior loop if room has AI Phantom seats
  if (room.botTimer) clearInterval(room.botTimer);
  room.botTimer = setInterval(() => tickBots(room), 3200);
  return { ok: true };
}

function tickBots(room) {
  if (!rooms.has(room.inviteCode)) {
    clearInterval(room.botTimer);
    return;
  }
  if (room.phase === "IN_MATCH") {
    const targets = Array.from(VALID_TARGETS).filter((t) => t !== "door");
    for (const p of room.players.values()) {
      if (!p.isBot) continue;
      // Move bot gently around the room
      const angle = Date.now() * 0.0007 + p.alias.length;
      p.x = Math.cos(angle) * 2.1;
      p.z = Math.sin(angle) * 1.9 - 0.5;
      p.yaw = angle + Math.PI * 0.5;
      broadcastRoom(room, {
        type: "peer_transform",
        peer_id: p.peerId,
        x: p.x,
        y: p.y,
        z: p.z,
        yaw: p.yaw
      });
      if (crypto.randomInt(0, 100) < 35) {
        const chosen = targets[crypto.randomInt(0, targets.length)];
        processAuthoritativeInteraction(room, p, chosen);
      }
    }
  } else if (room.phase === "VOTING") {
    const candidates = Array.from(room.players.keys());
    for (const p of room.players.values()) {
      if (!p.isBot || room.votes.has(p.peerId)) continue;
      const others = candidates.filter((id) => id !== p.peerId);
      const pick = others.length > 0 ? others[crypto.randomInt(0, others.length)] : "skip";
      castAuthoritativeVote(room, p, pick);
    }
  }
}

function processAuthoritativeInteraction(room, player, targetId) {
  if (room.phase !== "IN_MATCH") return;
  if (!VALID_TARGETS.has(targetId)) return;

  if (targetId === "door") {
    if (room.interactionCount < 2) {
      if (player.conn) {
        player.conn.send({
          type: "clue_event",
          target_id: "door",
          clue: "Investigate at least two objects in Room 404 before convening a Reckoning Vote at the threshold."
        });
      }
      return;
    }
    beginCouncilVote(room, player.alias);
    return;
  }

  room.interactionCount += 1;
  if (!player.visitedTargets) player.visitedTargets = new Set();
  player.visitedTargets.add(targetId);

  let privateClue = "";
  if (player.role === "HOLLOW") {
    // Hollow subtly corrupts anchors while feigning investigation
    room.corruption += 1;
    room.lastTamperedTarget = targetId;
    room.lastTamperTime = Date.now();
    if (room.corruption >= 2) player.objectiveCompleted = true;
    privateClue = `[HOLLOW SABOTAGE] You planted a false echo inside the ${targetId.toUpperCase()} (Corruption ${room.corruption}/${room.corruptionTarget}).`;
  } else {
    room.anchorsStabilized += 1;
    if (player.visitedTargets.size >= 2) player.objectiveCompleted = true;
    if (room.lastTamperedTarget && Date.now() - room.lastTamperTime < 22000) {
      privateClue = `[FORENSIC CLUE] Residual static warns that the ${room.lastTamperedTarget.toUpperCase()} was recently tampered with by The Hollow!`;
    } else {
      privateClue = `[ANCHOR STABILIZED] ${targetId.toUpperCase()} verified (${room.anchorsStabilized}/${room.anchorsTarget}). No fresh anomaly residue on this prop.`;
    }
  }

  if (player.conn && player.connected) {
    player.conn.send({
      type: "clue_event",
      target_id: targetId,
      clue: privateClue
    });
  }

  broadcastRoom(room, {
    type: "room_progress",
    actor_alias: player.alias,
    target_id: targetId,
    anchors_stabilized: room.anchorsStabilized,
    anchors_target: room.anchorsTarget,
    corruption: room.corruption,
    corruption_target: room.corruptionTarget
  });

  // Check authoritative non-voting win thresholds
  if (room.anchorsStabilized >= room.anchorsTarget) {
    concludeMatch(room, "WITNESSES", "All Room 404 memory anchors were stabilized before The Hollow could fracture reality.");
  } else if (room.corruption >= room.corruptionTarget) {
    concludeMatch(room, "HOLLOW", "The Hollow corrupted Room 404's anchors past the breaking point.");
  }
}

function beginCouncilVote(room, callerAlias) {
  if (room.phase !== "IN_MATCH") return;
  room.phase = "VOTING";
  room.votes.clear();
  broadcastRoom(room, {
    type: "voting_started",
    called_by: callerAlias,
    duration_sec: 45,
    room: publicRoomSnapshot(room, false)
  });
  if (room.voteTimer) clearTimeout(room.voteTimer);
  room.voteTimer = setTimeout(() => {
    if (room.phase === "VOTING") tallyVotes(room);
  }, 45000);
}

function castAuthoritativeVote(room, voter, suspectPeerId) {
  if (room.phase !== "VOTING") return;
  if (room.votes.has(voter.peerId)) return;
  const validSuspect = suspectPeerId === "skip" || room.players.has(suspectPeerId);
  if (!validSuspect) return;

  room.votes.set(voter.peerId, suspectPeerId);
  broadcastRoom(room, {
    type: "vote_cast_ack",
    voter_id: voter.peerId,
    voter_alias: voter.alias,
    votes_cast: room.votes.size,
    total_voters: room.players.size
  });

  const activeEligible = Array.from(room.players.values()).filter((p) => p.connected || p.isBot).length;
  if (room.votes.size >= activeEligible) {
    tallyVotes(room);
  }
}

function tallyVotes(room) {
  if (room.voteTimer) {
    clearTimeout(room.voteTimer);
    room.voteTimer = null;
  }
  const counts = new Map();
  for (const choice of room.votes.values()) {
    counts.set(choice, (counts.get(choice) || 0) + 1);
  }
  let topChoice = "skip";
  let topCount = 0;
  let tied = false;
  for (const [choice, cnt] of counts.entries()) {
    if (cnt > topCount) {
      topCount = cnt;
      topChoice = choice;
      tied = false;
    } else if (cnt === topCount) {
      tied = true;
    }
  }

  if (tied || topChoice === "skip" || !room.players.has(topChoice)) {
    room.phase = "IN_MATCH";
    broadcastRoom(room, {
      type: "vote_tied_continue",
      summary: "No consensus reached at the threshold. The investigation continues in Room 404.",
      room: publicRoomSnapshot(room, false)
    });
    return;
  }

  const ejected = room.players.get(topChoice);
  if (ejected.role === "HOLLOW") {
    concludeMatch(room, "WITNESSES", `${ejected.alias} was unmasked as THE HOLLOW. The memory loop collapses!`);
  } else {
    concludeMatch(room, "HOLLOW", `${ejected.alias} was an innocent Lucid Witness. THE HOLLOW claims Room 404!`);
  }
}

function concludeMatch(room, winningSide, summary) {
  room.phase = "ENDED";
  if (room.voteTimer) clearTimeout(room.voteTimer);
  if (room.botTimer) clearInterval(room.botTimer);
  broadcastRoom(room, {
    type: "match_ended",
    winner: winningSide,
    summary,
    room: publicRoomSnapshot(room, true)
  });
}

// --- Client Packet Router (Strict Zero-Trust Validation) ---
function handleClientMessage(conn, msg) {
  if (!msg || typeof msg !== "object") return;
  // Explicitly strip any client-forged authority keys
  delete msg.role;
  delete msg.winner;
  delete msg.force_outcome;

  switch (msg.type) {
    case "auth": {
      conn.alias = sanitizeAlias(msg.alias);
      if (msg.reconnect_token && tokenRegistry.has(msg.reconnect_token)) {
        const reg = tokenRegistry.get(msg.reconnect_token);
        const room = rooms.get(reg.inviteCode);
        if (room && room.players.has(reg.peerId)) {
          const existing = room.players.get(reg.peerId);
          conn.peerId = existing.peerId;
          conn.reconnectToken = msg.reconnect_token;
          conn.inviteCode = room.inviteCode;
          existing.conn = conn;
          existing.connected = true;
          existing.disconnectedAt = 0;
          conn.send({
            type: "auth_ok",
            peer_id: conn.peerId,
            reconnect_token: conn.reconnectToken,
            reconnected_room: publicRoomSnapshot(room, room.phase === "ENDED")
          });
          if (room.phase === "IN_MATCH" || room.phase === "VOTING") {
            sendPrivateRole(existing, room);
          }
          broadcastRoom(room, { type: "room_state", room: publicRoomSnapshot(room, false) });
          return;
        }
      }
      conn.send({
        type: "auth_ok",
        peer_id: conn.peerId,
        reconnect_token: conn.reconnectToken
      });
      break;
    }

    case "create_room": {
      leaveCurrentRoom(conn);
      const room = createRoom(conn, msg.alias || conn.alias);
      conn.send({
        type: "room_joined",
        peer_id: conn.peerId,
        reconnect_token: conn.reconnectToken,
        room: publicRoomSnapshot(room, false)
      });
      break;
    }

    case "join_room": {
      const code = String(msg.invite_code || "").trim().toUpperCase();
      const room = rooms.get(code);
      if (!room) {
        conn.send({ type: "error", message: "Invalid or expired 6-character invite code." });
        return;
      }
      if (room.phase !== "LOBBY") {
        conn.send({ type: "error", message: "Match already in progress for this private room." });
        return;
      }
      if (room.players.size >= 6) {
        conn.send({ type: "error", message: "Room 404 is full (max 6 sleepers)." });
        return;
      }
      leaveCurrentRoom(conn);
      addPlayerToRoom(room, conn, msg.alias || conn.alias, false);
      conn.send({
        type: "room_joined",
        peer_id: conn.peerId,
        reconnect_token: conn.reconnectToken,
        room: publicRoomSnapshot(room, false)
      });
      broadcastRoom(room, { type: "room_state", room: publicRoomSnapshot(room, false) });
      break;
    }

    case "add_bot": {
      const room = rooms.get(conn.inviteCode);
      if (!room || room.hostId !== conn.peerId || room.phase !== "LOBBY") return;
      if (room.players.size >= 6) return;
      const botNames = ["Echo-Iris", "Echo-Vane", "Echo-Sable", "Echo-Mercer", "Echo-Noel"];
      addPlayerToRoom(room, null, botNames[room.players.size % botNames.length], true);
      broadcastRoom(room, { type: "room_state", room: publicRoomSnapshot(room, false) });
      break;
    }

    case "leave_room": {
      leaveCurrentRoom(conn);
      conn.send({ type: "left_room" });
      break;
    }

    case "start_match": {
      const room = rooms.get(conn.inviteCode);
      if (!room) return;
      if (room.hostId !== conn.peerId) {
        conn.send({ type: "error", message: "Only the room host can start the session." });
        return;
      }
      const res = startMatch(room);
      if (!res.ok) conn.send({ type: "error", message: res.error });
      break;
    }

    case "rematch": {
      const room = rooms.get(conn.inviteCode);
      if (!room || room.hostId !== conn.peerId) return;
      room.phase = "LOBBY";
      broadcastRoom(room, { type: "room_state", room: publicRoomSnapshot(room, false) });
      break;
    }

    case "move": {
      const room = rooms.get(conn.inviteCode);
      if (!room) return;
      const p = room.players.get(conn.peerId);
      if (!p) return;
      p.x = Math.max(-4.6, Math.min(4.6, Number(msg.x) || 0));
      p.y = Math.max(-0.5, Math.min(2.5, Number(msg.y) || 0.1));
      p.z = Math.max(-4.6, Math.min(4.6, Number(msg.z) || 0));
      p.yaw = Number(msg.yaw) || 0;
      for (const peer of room.players.values()) {
        if (!peer.isBot && peer.connected && peer.conn && peer.peerId !== conn.peerId) {
          peer.conn.send({
            type: "peer_transform",
            peer_id: p.peerId,
            x: p.x,
            y: p.y,
            z: p.z,
            yaw: p.yaw
          });
        }
      }
      break;
    }

    case "interact": {
      const room = rooms.get(conn.inviteCode);
      if (!room) return;
      const p = room.players.get(conn.peerId);
      if (!p) return;
      processAuthoritativeInteraction(room, p, String(msg.target_id || ""));
      break;
    }

    case "call_vote": {
      const room = rooms.get(conn.inviteCode);
      if (!room) return;
      const p = room.players.get(conn.peerId);
      if (!p) return;
      beginCouncilVote(room, p.alias);
      break;
    }

    case "cast_vote": {
      const room = rooms.get(conn.inviteCode);
      if (!room) return;
      const p = room.players.get(conn.peerId);
      if (!p) return;
      castAuthoritativeVote(room, p, String(msg.suspect_id || "skip"));
      break;
    }

    case "chat": {
      const room = rooms.get(conn.inviteCode);
      if (!room) return;
      const p = room.players.get(conn.peerId);
      if (!p || p.mutedByModeration) {
        conn.send({ type: "error", message: "Chat temporarily muted by room moderation." });
        return;
      }
      const now = Date.now();
      conn.chatTimestamps = conn.chatTimestamps.filter((t) => now - t < 5000);
      if (conn.chatTimestamps.length >= 4) {
        conn.send({ type: "error", message: "Rate limit: please wait a moment before sending more messages." });
        return;
      }
      conn.chatTimestamps.push(now);
      const { text } = filterChatText(msg.text);
      if (!text) return;
      broadcastRoom(room, {
        type: "chat_message",
        sender_id: p.peerId,
        sender_alias: p.alias,
        text
      });
      break;
    }

    case "report_player": {
      const room = rooms.get(conn.inviteCode);
      if (!room) return;
      const targetId = String(msg.target_id || "");
      const reason = String(msg.reason || "Abusive behavior").slice(0, 140);
      const reported = room.players.get(targetId);
      if (!reported) return;
      reported.reportCount += 1;
      if (reported.reportCount >= 2) {
        reported.mutedByModeration = true;
      }
      moderationReports.push({
        timestamp: new Date().toISOString(),
        room: room.inviteCode,
        reporter: conn.peerId,
        reported: targetId,
        reason
      });
      conn.send({
        type: "report_ack",
        target_id: targetId,
        message: "Moderation report logged. Player chat muted if threshold exceeded."
      });
      break;
    }
  }
}

function handleDisconnect(conn) {
  if (!conn.inviteCode) return;
  const room = rooms.get(conn.inviteCode);
  if (!room) return;
  const p = room.players.get(conn.peerId);
  if (!p) return;
  p.connected = false;
  p.conn = null;
  p.disconnectedAt = Date.now();

  // Host migration policy: assign oldest connected human peer
  let nextHost = null;
  for (const cand of room.players.values()) {
    if (!cand.isBot && cand.connected) {
      nextHost = cand;
      break;
    }
  }

  if (!nextHost) {
    // Grace period of 30s for solo host reconnect before reaping room
    setTimeout(() => {
      const stillRoom = rooms.get(room.inviteCode);
      if (!stillRoom) return;
      const anyConnected = Array.from(stillRoom.players.values()).some((x) => !x.isBot && x.connected);
      if (!anyConnected) {
        if (stillRoom.botTimer) clearInterval(stillRoom.botTimer);
        if (stillRoom.voteTimer) clearTimeout(stillRoom.voteTimer);
        rooms.delete(stillRoom.inviteCode);
      }
    }, 30000).unref();
    return;
  }

  if (room.hostId === conn.peerId) {
    room.hostId = nextHost.peerId;
    broadcastRoom(room, {
      type: "host_migrated",
      new_host_id: nextHost.peerId,
      new_host_alias: nextHost.alias
    });
  }
  broadcastRoom(room, { type: "room_state", room: publicRoomSnapshot(room, false) });
}

function leaveCurrentRoom(conn) {
  if (!conn.inviteCode) return;
  const room = rooms.get(conn.inviteCode);
  conn.inviteCode = null;
  if (!room) return;
  room.players.delete(conn.peerId);
  tokenRegistry.delete(conn.reconnectToken);

  const humansLeft = Array.from(room.players.values()).filter((p) => !p.isBot && p.connected);
  if (humansLeft.length === 0) {
    if (room.botTimer) clearInterval(room.botTimer);
    if (room.voteTimer) clearTimeout(room.voteTimer);
    rooms.delete(room.inviteCode);
    return;
  }
  if (room.hostId === conn.peerId) {
    room.hostId = humansLeft[0].peerId;
    broadcastRoom(room, {
      type: "host_migrated",
      new_host_id: humansLeft[0].peerId,
      new_host_alias: humansLeft[0].alias
    });
  }
  broadcastRoom(room, { type: "room_state", room: publicRoomSnapshot(room, false) });
}

// --- HTTP Health Endpoint & WebSocket Upgrade ---
const server = http.createServer((req, res) => {
  if (req.url === "/health") {
    res.writeHead(200, { "Content-Type": "application/json" });
    res.end(JSON.stringify({ status: "ok", active_private_rooms: rooms.size }));
    return;
  }
  res.writeHead(200, { "Content-Type": "text/plain" });
  res.end("Echoes of the Unseen Authoritative Match Server");
});

server.on("upgrade", (req, socket) => {
  const key = req.headers["sec-websocket-key"];
  if (!key) {
    socket.destroy();
    return;
  }
  const accept = crypto
    .createHash("sha1")
    .update(key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11")
    .digest("base64");

  socket.write(
    "HTTP/1.1 101 Switching Protocols\r\n" +
      "Upgrade: websocket\r\n" +
      "Connection: Upgrade\r\n" +
      `Sec-WebSocket-Accept: ${accept}\r\n\r\n`
  );
  new WSConnection(socket);
});

if (require.main === module) {
  server.listen(PORT, "0.0.0.0", () => {
    console.log(`[ECHOES SERVER] Authoritative Friends-Only Server listening on ws://0.0.0.0:${PORT}`);
  });
}

module.exports = { server, rooms, moderationReports };
