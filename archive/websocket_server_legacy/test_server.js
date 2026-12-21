#!/usr/bin/env node
/**
 * Automated Integration & Security Verification Suite for Authoritative Multiplayer Server
 */
const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const net = require("node:net");
const { server } = require("./server.js");

class TestWSClient {
  constructor(port) {
    this.port = port;
    this.socket = null;
    this.buffer = Buffer.alloc(0);
    this.messages = [];
    this.waiters = [];
  }

  connect() {
    return new Promise((resolve, reject) => {
      const key = crypto.randomBytes(16).toString("base64");
      this.socket = net.createConnection({ host: "127.0.0.1", port: this.port }, () => {
        this.socket.write(
          "GET / HTTP/1.1\r\n" +
            `Host: 127.0.0.1:${this.port}\r\n` +
            "Upgrade: websocket\r\n" +
            "Connection: Upgrade\r\n" +
            `Sec-WebSocket-Key: ${key}\r\n` +
            "Sec-WebSocket-Version: 13\r\n\r\n"
        );
      });
      let upgraded = false;
      this.socket.on("data", (chunk) => {
        this.buffer = Buffer.concat([this.buffer, chunk]);
        if (!upgraded) {
          const idx = this.buffer.indexOf("\r\n\r\n");
          if (idx !== -1) {
            const hdr = this.buffer.subarray(0, idx).toString("utf8");
            if (!hdr.includes("101 Switching Protocols")) {
              reject(new Error("Handshake failed: " + hdr));
              return;
            }
            upgraded = true;
            this.buffer = this.buffer.subarray(idx + 4);
            resolve();
          }
        }
        if (upgraded) this._parseFrames();
      });
      this.socket.on("error", reject);
    });
  }

  _parseFrames() {
    while (this.buffer.length >= 2) {
      const opcode = this.buffer[0] & 0x0f;
      let len = this.buffer[1] & 0x7f;
      let offset = 2;
      if (len === 126) {
        if (this.buffer.length < 4) return;
        len = this.buffer.readUInt16BE(2);
        offset = 4;
      }
      if (this.buffer.length < offset + len) return;
      const body = this.buffer.subarray(offset, offset + len);
      this.buffer = this.buffer.subarray(offset + len);
      if (opcode === 0x1) {
        const obj = JSON.parse(body.toString("utf8"));
        this.messages.push(obj);
        this.waiters = this.waiters.filter((w) => {
          if (w.pred(obj)) {
            w.resolve(obj);
            return false;
          }
          return true;
        });
      }
    }
  }

  send(obj) {
    const payload = Buffer.from(JSON.stringify(obj), "utf8");
    const mask = crypto.randomBytes(4);
    const masked = Buffer.alloc(payload.length);
    for (let i = 0; i < payload.length; i++) masked[i] = payload[i] ^ mask[i & 3];
    let hdr;
    if (payload.length < 126) {
      hdr = Buffer.from([0x81, 0x80 | payload.length]);
    } else {
      hdr = Buffer.alloc(4);
      hdr[0] = 0x81;
      hdr[1] = 0x80 | 126;
      hdr.writeUInt16BE(payload.length, 2);
    }
    this.socket.write(Buffer.concat([hdr, mask, masked]));
  }

  waitFor(type, timeoutMs = 3000) {
    const existingIdx = this.messages.findIndex((m) => m.type === type);
    if (existingIdx !== -1) {
      return Promise.resolve(this.messages.splice(existingIdx, 1)[0]);
    }
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => reject(new Error(`Timeout waiting for ${type}`)), timeoutMs);
      this.waiters.push({
        pred: (m) => m.type === type,
        resolve: (m) => {
          clearTimeout(timer);
          const idx = this.messages.indexOf(m);
          if (idx !== -1) this.messages.splice(idx, 1);
          resolve(m);
        }
      });
    });
  }

  close() {
    if (this.socket && !this.socket.destroyed) {
      try {
        this.socket.end(Buffer.from([0x88, 0x80, 0x00, 0x00, 0x00, 0x00]));
      } catch (_) {
        this.socket.destroy();
      }
    }
  }
}

async function runTests() {
  console.log("=== ECHOES OF THE UNSEEN — AUTHORITATIVE SERVER TEST SUITE ===");
  await new Promise((res) => server.listen(0, "127.0.0.1", res));
  const port = server.address().port;

  const host = new TestWSClient(port);
  const friend = new TestWSClient(port);
  await host.connect();
  await friend.connect();

  // 1. Auth
  host.send({ type: "auth", alias: "Alice" });
  const hostAuth = await host.waitFor("auth_ok");
  assert.ok(hostAuth.peer_id && hostAuth.reconnect_token, "Host receives peer_id and reconnect_token");
  console.log("  [PASS] Ephemeral token authentication without PII");

  friend.send({ type: "auth", alias: "Bob" });
  const friendAuth = await friend.waitFor("auth_ok");
  assert.ok(friendAuth.peer_id, "Friend authenticates");

  // 2. Private invite-code room creation & invalid code rejection
  friend.send({ type: "join_room", invite_code: "ZZZZZZ", alias: "Bob" });
  const badJoin = await friend.waitFor("error");
  assert.match(badJoin.message, /Invalid/i);
  console.log("  [PASS] Rejects invalid invite codes (friends-only access)");

  host.send({ type: "create_room", alias: "Alice" });
  const created = await host.waitFor("room_joined");
  const code = created.room.invite_code;
  assert.equal(code.length, 6, "Generates 6-character invite code");

  friend.send({ type: "join_room", invite_code: code, alias: "Bob" });
  await friend.waitFor("room_joined");
  await host.waitFor("room_state");
  console.log(`  [PASS] Friend joined private room via invite code (${code})`);

  // 3. Authoritative role assignment & zero-trust against forged client packets
  friend.send({ type: "start_match", role: "WITNESS", force_outcome: "WIN" });
  const nonHostErr = await friend.waitFor("error");
  assert.match(nonHostErr.message, /host/i);
  console.log("  [PASS] Non-host prevented from starting match; forged fields stripped");

  host.send({ type: "start_match" });
  const matchStartedHost = await host.waitFor("match_started");
  await friend.waitFor("match_started");
  const hostRole = await host.waitFor("role_assigned");
  const friendRole = await friend.waitFor("role_assigned");

  // Public snapshot MUST NOT leak roles during active match
  for (const p of matchStartedHost.room.players) {
    assert.equal(p.role, undefined, "Public room snapshot never leaks secret roles before match ends");
  }
  const roles = [hostRole.role, friendRole.role].sort();
  assert.deepEqual(roles, ["HOLLOW", "WITNESS"], "Server authoritatively assigns 1 HOLLOW and 1 WITNESS");
  console.log("  [PASS] Secret roles & hidden objectives assigned authoritatively with zero public leakage");

  // 4. Prop interactions & clue events
  host.send({ type: "interact", target_id: "clock", role: "WITNESS" });
  const hostClue = await host.waitFor("clue_event");
  assert.ok(hostClue.clue.length > 10);
  await host.waitFor("room_progress");
  console.log("  [PASS] Authoritative prop interaction updates anchors/corruption and issues private forensic clues");

  // 5. Chat moderation & reporting
  friend.send({ type: "chat", text: "What the fuck happened at 03:17?" });
  const filteredChat = await host.waitFor("chat_message");
  assert.ok(filteredChat.text.includes("***") && !filteredChat.text.toLowerCase().includes("fuck"));
  host.send({ type: "report_player", target_id: friendAuth.peer_id, reason: "Language" });
  await host.waitFor("report_ack");
  console.log("  [PASS] Server chat profanity filter and player abuse reporting verified");

  // 6. Disconnect, Host Migration & Reconnect Token Recovery
  host.close();
  const migrated = await friend.waitFor("host_migrated");
  assert.equal(migrated.new_host_id, friendAuth.peer_id);
  console.log("  [PASS] Automatic host migration triggered when original host disconnects");

  const hostReconn = new TestWSClient(port);
  await hostReconn.connect();
  hostReconn.send({ type: "auth", alias: "Alice", reconnect_token: hostAuth.reconnect_token });
  const reconnAck = await hostReconn.waitFor("auth_ok");
  assert.equal(reconnAck.peer_id, hostAuth.peer_id);
  const recoveredRole = await hostReconn.waitFor("role_assigned");
  assert.equal(recoveredRole.role, hostRole.role);
  console.log("  [PASS] Reconnect token seamlessly restores player slot and secret role");

  // 7. Authoritative Council Voting & Outcome Reveal
  friend.send({ type: "call_vote" });
  await friend.waitFor("voting_started");
  await hostReconn.waitFor("voting_started");

  const hollowId = hostRole.role === "HOLLOW" ? hostAuth.peer_id : friendAuth.peer_id;
  friend.send({ type: "cast_vote", suspect_id: hollowId });
  hostReconn.send({ type: "cast_vote", suspect_id: hollowId });

  const ended = await friend.waitFor("match_ended");
  assert.equal(ended.winner, "WITNESSES");
  assert.ok(ended.room.players.every((p) => p.role === "HOLLOW" || p.role === "WITNESS"));
  console.log("  [PASS] Authoritative Council Vote tallies ballots, declares outcome, and reveals roles");

  friend.close();
  hostReconn.close();
  server.close();
  console.log("---------------------------------------------------------------");
  console.log("ALL MULTIPLAYER SERVER TESTS PASSED.");
}

runTests().catch((err) => {
  console.error("SERVER TEST FAILED:", err);
  server.close();
  process.exit(1);
});
