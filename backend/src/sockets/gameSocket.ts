import { Server } from "socket.io";
import { createAdapter } from "@socket.io/redis-adapter";
import { env, isOfflineDevMode } from "../config/env.js";
import { isRedisConnected, redisPub, redisSub } from "../db/redis.js";
import { chooseBotCard } from "../game/bot.js";
import { createMatch, dealFirstFive, dealRemainingCards, playCard, publicStateForSeat, selectPowerSuit, startNextTrick, assertUniqueCards } from "../game/engine.js";
import { legalCardsForSeat } from "../game/rules.js";
import { MatchMode, PlayerSeat, Suit } from "../game/types.js";
import { teamForSeat } from "../game/deck.js";
import { MatchModel } from "../models/Match.js";
import { ReplayModel } from "../models/Replay.js";
import { FriendModel } from "../models/Friend.js";
import { UserModel } from "../models/User.js";
import { matchmaking } from "../services/matchmakingService.js";
import { matchStore } from "../services/matchStore.js";
import { applyRankedResult } from "../services/rankingService.js";
import { authenticateSocket, AuthedSocket } from "./authSocket.js";
import { StatisticsModel } from "../models/Statistics.js";
import { checkAndAwardAchievements, ACHIEVEMENTS } from "../game/achievements.js";

// Track online users for friend status
const onlineUsers = new Set<string>();
const userSockets = new Map<string, Set<string>>();
const disconnectGraceTimers = new Map<string, NodeJS.Timeout>();
const rankedBotTimers = new Map<string, NodeJS.Timeout>();

function clearRankedBotTimer(userId: string) {
  const existing = rankedBotTimers.get(userId);
  if (existing) {
    clearTimeout(existing);
    rankedBotTimers.delete(userId);
  }
}

function triggerRankedBotMatch(io: Server, userId: string) {
  clearRankedBotTimer(userId);
  const seats = matchmaking.fillRankedWithBots(userId);
  if (seats) {
    console.log(`[RankedQueue] Starting ranked match with bots for ${userId}`);
    startMatch(io, seats, "ranked");
  }
}

function currentSeason() {
  const now = new Date();
  return `${now.getUTCFullYear()}-Q${Math.floor(now.getUTCMonth() / 3) + 1}`;
}

export function registerGameSockets(io: Server) {
  if (!isOfflineDevMode && isRedisConnected) {
    io.adapter(createAdapter(redisPub, redisSub));
  }
  io.use(authenticateSocket);

  io.on("connection", (socket: AuthedSocket) => {
    const userId = socket.user!.id;
    console.log(`[SOCKET] User connected: ${userId} (${socket.user?.username})`);
    if (!isOfflineDevMode) {
      UserModel.findById(userId).select("username").lean().then((u) => {
        if (u?.username && socket.user) {
          socket.user.username = u.username;
        }
      }).catch(() => {});
    }
    socket.join(`user:${userId}`);
    let sockets = userSockets.get(userId);
    if (!sockets) {
      sockets = new Set<string>();
      userSockets.set(userId, sockets);
    }
    sockets.add(socket.id);
    onlineUsers.add(userId);
    reconnectMatch(io, socket);
    broadcastFriendStatus(io, userId, "online");

    socket.on("queue:ranked", () => {
      console.log(`[SOCKET] queue:ranked from user ${userId} (${socket.user!.username})`);
      let party = matchmaking.getPartyForUser(userId);
      if (!party) {
        party = [{
          userId,
          username: socket.user!.username,
          socketId: socket.id,
          mmr: 0,
        }];
      }

      const group = matchmaking.enqueueRanked(party);
      for (const player of party) {
        io.to("user:" + player.userId).emit("queue:joined", { mode: "ranked" });
      }

      if (group) {
        clearRankedBotTimer(userId);
        startMatch(io, matchmaking.toSeats(group), "ranked");
      } else {
        clearRankedBotTimer(userId);
        const timer = setTimeout(() => {
          rankedBotTimers.delete(userId);
          triggerRankedBotMatch(io, userId);
        }, 10000); // 10s auto-fallback to bots if queue is quiet
        rankedBotTimers.set(userId, timer);
      }
    });

    socket.on("queue:startBots", () => {
      triggerRankedBotMatch(io, userId);
    });

    socket.on("queue:cancel", () => {
      clearRankedBotTimer(userId);
      const queuedGroup = matchmaking.getRankedQueueGroupForUser(userId) ?? [];
      const queuedIds = new Set<string>([userId, ...queuedGroup.map((player) => player.userId)]);

      matchmaking.removeFromQueue(userId);

      // The cancelling client resets its own state synchronously. Notify only
      // other party members so a late acknowledgement cannot cancel a brand-new
      // search started immediately after Play Again.
      for (const queuedUserId of queuedIds) {
        if (queuedUserId === userId) continue;
        io.to(`user:${queuedUserId}`).emit("queue:cancelled", { mode: "ranked" });
      }
      console.log(`[RankedQueue] Cancelled search for ${[...queuedIds].join(", ")}`);
    });

    // PR-B (F7): an invite is validated, recorded with a 60s expiry,
    // acknowledged to the inviter, and can be declined. Previously the
    // target id was trusted blindly, the inviter heard nothing back,
    // and there was no decline path at all.
    socket.on("party:invite", async ({ targetUserId }: { targetUserId: string }) => {
      try {
        if (typeof targetUserId !== "string" || !targetUserId.trim()) {
          throw new Error("Pick a friend to invite");
        }
        const targetId = targetUserId.trim();
        if (targetId === userId) throw new Error("You cannot invite yourself to a party");
        if (isOfflineDevMode) throw new Error("Party invites are unavailable in offline dev mode");
        const target = await UserModel.findById(targetId).select("_id username");
        if (!target) throw new Error("That player could not be found");
        const isFriend = await FriendModel.findOne({
          status: "accepted",
          $or: [
            { requesterId: userId, addresseeId: targetId },
            { requesterId: targetId, addresseeId: userId },
          ],
        }).select("_id");
        if (!isFriend) throw new Error("You can only invite friends to your party");
        if (matchmaking.getPartyForUser(targetId)) {
          throw new Error(`${target.username} is already in a party`);
        }
        let existingParty = matchmaking.getPartyForUser(userId);
        let partyId: string | null = null;
        if (!existingParty) {
          partyId = matchmaking.createParty({
            userId,
            username: socket.user!.username,
            socketId: socket.id,
            mmr: 0
          });
          socket.emit("party:updated", { party: matchmaking.getParty(partyId) });
        } else if (existingParty.length >= 2) {
          throw new Error("Your party is full");
        }
        // Get the partyId from userParty map
        const activePartyId = partyId ?? matchmaking.getPartyIdForUser(userId);
        if (!activePartyId) throw new Error("Could not create a party");
        const invite = matchmaking.createPartyInvite(
          userId,
          socket.user!.username,
          targetId,
          activePartyId,
        );
        const expiresInMs = Math.max(0, invite.expiresAt - Date.now());
        socket.emit("party:inviteSent", {
          targetUserId: targetId,
          targetUsername: target.username,
          partyId: activePartyId,
          expiresInMs,
        });
        io.to(`user:${targetId}`).emit("party:invited", {
          from: socket.user!.username,
          fromUserId: userId,
          partyId: activePartyId,
          expiresInMs,
        });
      } catch (err: any) {
        socket.emit("error", { message: err?.message ?? "Could not send the party invite" });
      }
    });

    socket.on("party:accept", ({ partyId }: { partyId: string }) => {
      try {
        if (typeof partyId !== "string" || !partyId) {
          throw new Error("This party invite is missing — ask your friend to send a new one");
        }
        // Throws when there is no live invite (expired, declined, or
        // withdrawn) so a stale invite can never join a party.
        matchmaking.acceptPartyInvite(partyId, userId);
        const party = matchmaking.joinParty(partyId, {
          userId,
          username: socket.user!.username,
          socketId: socket.id,
          mmr: 0
        });
        for (const p of party) {
          io.to(`user:${p.userId}`).emit("party:updated", { party });
        }
      } catch (err: any) {
        socket.emit("error", { message: err.message });
      }
    });

    socket.on("party:decline", ({ partyId }: { partyId: string }) => {
      // Declining never surfaces an error to the decliner — even a
      // stale or missing invite is just "nothing to decline".
      try {
        if (typeof partyId !== "string" || !partyId) return;
        const invite = matchmaking.declinePartyInvite(partyId, userId);
        if (invite) {
          io.to(`user:${invite.fromUserId}`).emit("party:declined", {
            by: socket.user!.username,
            byUserId: userId,
            partyId,
          });
        }
      } catch {
        // Ignore: the dialog is already closed on the decliner's side.
      }
    });

    socket.on("party:leave", () => {
      const partyId = matchmaking.leaveParty(userId);
      if (partyId) {
        const party = matchmaking.getParty(partyId);
        if (party) {
          for (const p of party) {
            io.to(`user:${p.userId}`).emit("party:updated", { party });
          }
        }
      }
      socket.emit("party:updated", { party: null });
    });

    socket.on("room:create", () => {
      try {
        const code = matchmaking.createPrivateRoom({
          userId,
          username: socket.user!.username,
          socketId: socket.id,
          mmr: 0,
        });
        socket.emit("room:created", { code });
        broadcastPrivateRoom(io, code);
      } catch (err: any) {
        socket.emit("error", { message: err?.message ?? "Could not create room" });
      }
    });

    socket.on("room:join", (data?: { code?: string }) => {
      try {
        const code = typeof data?.code === "string" ? data.code.trim().toUpperCase() : "";
        if (!code) throw new Error("Enter a room code");
        if (code.length !== 6) throw new Error("Room code must be 6 characters");

        const group = matchmaking.joinPrivateRoom(code, {
          userId,
          username: socket.user!.username,
          socketId: socket.id,
          mmr: 0,
        });
        socket.emit("room:joined", { code });
        if (group) {
          startMatch(io, matchmaking.toSeats(group), "private");
        } else {
          broadcastPrivateRoom(io, code);
        }
      } catch (err: any) {
        socket.emit("error", { message: err?.message ?? "Could not join room" });
      }
    });

    socket.on("room:startWithBots", (data?: { code?: string }) => {
      try {
        const code = typeof data?.code === "string" ? data.code.trim().toUpperCase() : "";
        if (!code) throw new Error("Create or join a room first");
        const group = matchmaking.startRoomWithBots(code, "hard", userId);
        if (group) startMatch(io, matchmaking.toSeats(group), "private");
      } catch (err: any) {
        socket.emit("error", { message: err?.message ?? "Could not start room" });
      }
    });

    socket.on("room:invite", async (data?: { targetUserId?: string; code?: string }) => {
      try {
        const targetUserId = typeof data?.targetUserId === "string" ? data.targetUserId.trim() : "";
        const code = typeof data?.code === "string" ? data.code.trim().toUpperCase() : "";
        if (!targetUserId) throw new Error("Pick a friend to invite");
        if (!code) throw new Error("Invalid room code");
        if (targetUserId === userId) throw new Error("You cannot invite yourself");

        const room = matchmaking.getPrivateRoom(code);
        if (!room) throw new Error("Room not found");
        if (!room.some(p => p.userId === userId)) {
          throw new Error("You are not in this room");
        }
        if (room.length >= 4) throw new Error("This room is already full");
        if (room.some(p => p.userId === targetUserId)) {
          throw new Error("Player is already in this room");
        }

        let targetUsername = "Player";
        if (!isOfflineDevMode) {
          const target = await UserModel.findById(targetUserId).select("_id username");
          if (!target) throw new Error("Player not found");
          targetUsername = target.username;
        }

        socket.emit("room:inviteSent", {
          targetUserId,
          targetUsername,
          code,
        });

        io.to(`user:${targetUserId}`).emit("room:invited", {
          from: socket.user!.username,
          fromUserId: userId,
          code,
        });
      } catch (err: any) {
        socket.emit("error", { message: err?.message ?? "Could not send room invite" });
      }
    });

    socket.on("room:leave", () => {
      try {
        const changed = matchmaking.removeFromPrivateRooms(userId);
        for (const changedRoom of changed) {
          broadcastPrivateRoom(io, changedRoom.code, changedRoom.players);
        }
        socket.emit("room:left");
      } catch (err: any) {
        socket.emit("error", { message: err?.message ?? "Could not leave room" });
      }
    });

    socket.on("bot:offline", async (data?: any) => {
      const difficulty: "easy" | "medium" | "hard" = (data && data.difficulty) ? data.difficulty : "medium";
      console.log(`[SOCKET] bot:offline received for user ${userId}, difficulty: ${difficulty}`);
      let playerName = socket.user?.username || "Player";
      if (!isOfflineDevMode) {
        try {
          const u = await UserModel.findById(userId).select("username").lean();
          if (u?.username) {
            playerName = u.username;
            if (socket.user) socket.user.username = u.username;
          }
        } catch (_) {}
      }
      socket.join(`user:${userId}`);
      // If user is already in a match, clean it up first
      const existing = matchStore.findByUser(userId);
      if (existing) {
        if (existing.mode === "offline") {
          matchStore.delete(existing.id);
        } else {
          const seat = existing.players.find((p) => p.userId === userId);
          if (seat) {
            seat.connected = false;
            seat.isBot = true;
            seat.botDifficulty = "medium";
            seat.userId = `bot-${seat.seat}-${Date.now()}`;
            matchStore.disassociateUser(userId);
            socket.leave(`match:${existing.id}`);
            matchStore.set(existing);
            broadcastState(io, existing.id);
            if (existing.phase === "playing" && existing.currentTurnSeat === seat.seat) {
              maybeBotTurn(io, existing.id);
            }
          }
        }
      }

      const seats: PlayerSeat[] = [
        { seat: 0, userId, username: playerName, connected: true, isBot: false },
        { seat: 1, userId: "bot-1", username: "Vector", connected: true, isBot: true, botDifficulty: difficulty },
        { seat: 2, userId: "bot-2", username: "Nova", connected: true, isBot: true, botDifficulty: difficulty },
        { seat: 3, userId: "bot-3", username: "Cipher", connected: true, isBot: true, botDifficulty: difficulty }
      ];
      startMatch(io, seats, "offline");
    });

    socket.on("match:leave", async () => {
      matchmaking.removeFromQueue(userId);
      const changed = matchmaking.removeFromPrivateRooms(userId);
      for (const changedRoom of changed) {
        broadcastPrivateRoom(io, changedRoom.code, changedRoom.players);
      }
      const state = matchStore.findByUser(userId);
      if (state) {
        // Leaving an offline match should end that local table entirely instead
        // of quietly handing the player seat to a bot.
        if (state.mode === "offline") {
          socket.leave("match:" + state.id);
          io.to("match:" + state.id).emit("match:abandoned", { userLeft: userId, ended: true });
          matchStore.delete(state.id);
          console.log("[GAME] Offline match " + state.id + " ended because " + userId + " left");
          return;
        }
        if (state.mode === "ranked" && state.phase !== "complete") {
          // Penalize quitting player
          const result = await applyRankedResult(userId, currentSeason(), 0, false);
          socket.emit("rank:updated", result);
        }
        const player = state.players.find(p => p.userId === userId);
        const leavingUsername = player?.username ?? "A player";
        if (player) {
          player.connected = false;
          player.isBot = true;
          player.botDifficulty = "medium";
          player.userId = `bot-${player.seat}-${Date.now()}`;
        }
        matchStore.disassociateUser(userId);
        socket.leave(`match:${state.id}`);
        matchStore.set(state);
        broadcastState(io, state.id);
        io.to(`match:${state.id}`).emit("match:announcement", {
          message: `${leavingUsername} left the game. Bot took over!`,
          userId,
          username: leavingUsername,
          reason: "left",
        });
        io.to(`match:${state.id}`).emit("match:playerBotReplaced", {
          userId,
          username: leavingUsername,
          reason: "left",
        });
        io.to(`match:${state.id}`).emit("match:abandoned", { userLeft: userId, username: leavingUsername });
        if (state.phase === "playing" && state.currentTurnSeat === player?.seat) {
          maybeBotTurn(io, state.id);
        }
      }
    });

    socket.on("power:select", ({ matchId, suit }: { matchId: string; suit: Suit }) => {
      try {
        const state = requireMatch(matchId);
        const seat = seatForUser(state.players, userId);
        const pendingGrace = disconnectGraceTimers.get(userId);
        if (pendingGrace) {
          clearTimeout(pendingGrace);
          disconnectGraceTimers.delete(userId);
        }
        if (state.players[seat]) {
          state.players[seat].timeoutCount = 0;
          state.players[seat].connected = true;
        }
        selectPowerSuit(state, seat, suit);
        dealRemainingCards(state);
        state.turnDeadline = Date.now() + env.TURN_TIMEOUT_MS;
        matchStore.set(state);
        broadcastState(io, state.id);
        maybeBotTurn(io, state.id);
        if (!state.players[state.currentTurnSeat].isBot) {
          scheduleTurnTimeout(io, state.id, state.currentTurnSeat, state.turnDeadline, state.turnGeneration);
        }
      } catch (err: any) {
        socket.emit("error", { message: err.message });
      }
    });

    socket.on("card:play", ({ matchId, cardId }: { matchId: string; cardId: string }) => {
      try {
        const state = requireMatch(matchId);
        const seat = seatForUser(state.players, userId);
        const pendingGrace = disconnectGraceTimers.get(userId);
        if (pendingGrace) {
          clearTimeout(pendingGrace);
          disconnectGraceTimers.delete(userId);
        }
        if (state.players[seat]) {
          state.players[seat].timeoutCount = 0;
          state.players[seat].connected = true;
        }
        const result = playCard(state, seat, cardId);
        
        // Always refresh deadline after any card play so clients show an accurate timer
        state.turnDeadline = Date.now() + env.TURN_TIMEOUT_MS;
        
        matchStore.set(state);
        broadcastState(io, state.id);
        void persistIfComplete(io, state);
        
        if (result.trickCompleted && !result.matchCompleted) {
          setTimeout(() => {
            const fresh = matchStore.get(matchId);
            if (fresh && fresh.phase === "trick-resolving") {
              startNextTrick(fresh);
              fresh.turnDeadline = Date.now() + env.TURN_TIMEOUT_MS;
              matchStore.set(fresh);
              broadcastState(io, matchId);
              maybeBotTurn(io, matchId);
              if (!fresh.players[fresh.currentTurnSeat].isBot) {
                scheduleTurnTimeout(io, matchId, fresh.currentTurnSeat, fresh.turnDeadline, fresh.turnGeneration);
              }
            }
          }, 2000);
        } else {
          maybeBotTurn(io, state.id);
          if (state.phase === "playing" && !state.players[state.currentTurnSeat].isBot) {
            scheduleTurnTimeout(io, state.id, state.currentTurnSeat, state.turnDeadline!, state.turnGeneration);
          }
        }
      } catch (err: any) {
        socket.emit("error", { message: err.message });
      }
    });

    socket.on("spectate:join", ({ matchId }: { matchId: string }) => {
      const state = requireMatch(matchId);
      socket.join(`match:${matchId}:spectators`);
      socket.emit("match:spectatorState", publicStateForSeat(state));
    });

    socket.on("friends:status", async () => {
      // Re-assert that this connected socket is online
      onlineUsers.add(userId);
      let sockets = userSockets.get(userId);
      if (!sockets) {
        sockets = new Set<string>();
        userSockets.set(userId, sockets);
      }
      sockets.add(socket.id);

      if (isOfflineDevMode) return socket.emit("friends:statusList", { statuses: [] });
      try {
        const friends = await FriendModel.find({
          status: "accepted",
          $or: [{ requesterId: userId }, { addresseeId: userId }]
        });
        const statuses = friends.map(f => {
          const otherId = f.requesterId.toString() === userId ? f.addresseeId.toString() : f.requesterId.toString();
          return { userId: otherId, online: onlineUsers.has(otherId) };
        });
        socket.emit("friends:statusList", { statuses });
      } catch (err) {
        console.error("Friends status error:", err);
      }
    });

    // ── Emotes ────────────────────────────────────────────────────────
    const lastEmoteTime = new Map<string, number>();
    socket.on("emote:send", ({ matchId, emote }: { matchId: string; emote: string }) => {
      const now = Date.now();
      const last = lastEmoteTime.get(userId) ?? 0;
      if (now - last < 3000) return; // Rate limit: 1 emote per 3 seconds
      lastEmoteTime.set(userId, now);
      
      const validEmotes = ["nice", "gg", "oops", "wow", "hurry", "angry"];
      if (!validEmotes.includes(emote)) return;
      
      const emoteState = matchStore.get(matchId);
      if (!emoteState) return;
      const emotePlayer = emoteState.players.find(p => p.userId === userId);
      if (!emotePlayer) return;
      
      io.to(`match:${matchId}`).emit("emote:received", {
        seat: emotePlayer.seat,
        username: emotePlayer.username,
        emote,
      });
    });

    socket.on("disconnect", () => {
      const sockets = userSockets.get(userId);
      let isLastSocket = true;
      if (sockets) {
        sockets.delete(socket.id);
        if (sockets.size > 0) {
          isLastSocket = false;
        } else {
          userSockets.delete(userId);
        }
      }

      // If the user already reconnected on a newer socket, do not tear down
      // their party, presence, or active match seat when the stale socket closes.
      if (!isLastSocket) return;

      clearRankedBotTimer(userId);
      onlineUsers.delete(userId);
      matchmaking.removeFromQueue(userId);
      for (const changedRoom of matchmaking.removeFromPrivateRooms(userId)) {
        broadcastPrivateRoom(io, changedRoom.code, changedRoom.players);
      }
      broadcastFriendStatus(io, userId, "offline");
      
      const partyId = matchmaking.leaveParty(userId);
      if (partyId) {
        const party = matchmaking.getParty(partyId);
        if (party) {
          for (const p of party) {
            io.to(`user:${p.userId}`).emit("party:updated", { party });
          }
        }
      }

      const state = matchStore.findByUser(userId);
      if (!state) return;
      const player = state.players.find((item) => item.userId === userId);
      if (!player) return;
      
      // Mark as disconnected but start grace period before converting to bot
      player.connected = false;
      matchStore.set(state);
      broadcastState(io, state.id);
      
      const existingGrace = disconnectGraceTimers.get(userId);
      if (existingGrace) {
        clearTimeout(existingGrace);
      }

      const graceTimer = setTimeout(() => {
        disconnectGraceTimers.delete(userId);
        const freshState = matchStore.get(state.id);
        if (!freshState || freshState.phase === "complete") return;
        const freshPlayer = freshState.players.find(p => p.userId === userId);
        if (!freshPlayer || freshPlayer.connected) return;

        // If the user has an active socket again, restore connected state instead of replacing
        const activeSockets = userSockets.get(userId);
        if (activeSockets && activeSockets.size > 0) {
          freshPlayer.connected = true;
          matchStore.set(freshState);
          broadcastState(io, freshState.id);
          return;
        }
        
        freshPlayer.isBot = true;
        freshPlayer.botDifficulty = "medium";
        freshPlayer.userId = `bot-${freshPlayer.seat}-${Date.now()}`;
        matchStore.disassociateUser(userId);
        matchStore.set(freshState);
        io.to(`match:${freshState.id}`).emit("match:announcement", {
          message: `${freshPlayer.username} left the game. Bot took over!`,
          userId,
          username: freshPlayer.username,
          reason: "disconnected",
        });
        io.to(`match:${freshState.id}`).emit("match:playerBotReplaced", {
          userId,
          username: freshPlayer.username,
          reason: "disconnected",
        });
        io.to(`user:${userId}`).emit("match:playerBotReplaced", {
          userId,
          username: freshPlayer.username,
          reason: "disconnected",
        });
        broadcastState(io, freshState.id);
        
        if (freshState.phase === "playing" && freshState.currentTurnSeat === freshPlayer.seat) {
          maybeBotTurn(io, freshState.id);
        }
      }, env.DISCONNECT_GRACE_MS);
      
      disconnectGraceTimers.set(userId, graceTimer);
    });
  });
}

function broadcastPrivateRoom(
  io: Server,
  code: string,
  knownPlayers?: Array<{ userId: string; username: string }>,
) {
  const players = knownPlayers ?? matchmaking.getPrivateRoom(code);
  if (!players || players.length === 0) return;

  const update = {
    code,
    players: players.map((player) => ({
      userId: player.userId,
      username: player.username,
    })),
    playerCount: players.length,
    capacity: 4,
  };
  for (const player of players) {
    io.to(`user:${player.userId}`).emit("room:updated", update);
  }
}

function startMatch(io: Server, players: PlayerSeat[], mode: MatchMode) {
  const state = dealFirstFive(createMatch(players, mode));
  state.turnDeadline = Date.now() + env.TURN_TIMEOUT_MS;
  matchStore.set(state);
  console.log(`[GAME] Starting match ${state.id} (${mode}) with players: ${players.map(p => `${p.username}(${p.userId})`).join(', ')}`);
  for (const player of players) {
    io.to(`user:${player.userId}`).socketsJoin(`match:${state.id}`);
    io.to(`user:${player.userId}`).emit("match:created", { matchId: state.id, mode });
  }
  io.to(`match:${state.id}`).emit("match:created", { matchId: state.id, mode });
  broadcastState(io, state.id);
  if (state.players[state.firstPlayerSeat]?.isBot) {
    maybeBotPowerSelect(io, state.id);
  } else {
    schedulePowerSelectTimeout(io, state.id, state.firstPlayerSeat, state.turnDeadline!);
  }
}

function broadcastState(io: Server, matchId: string) {
  const state = requireMatch(matchId);
  // Log-only invariant: a state-level duplicate is supposed to be
  // impossible (single 52-card deck, each card dealt once). If it ever
  // does happen, say so in the server log instead of silently serving
  // a duplicated card to the table. Never throw here.
  const invariantError = assertUniqueCards(state);
  if (invariantError) {
    console.error(`[INVARIANT] match ${matchId}: ${invariantError}`);
  }
  console.log(`[GAME] Broadcasting state for match ${matchId}, phase: ${state.phase}`);
  for (const player of state.players) {
    io.to(`user:${player.userId}`).emit("match:state", publicStateForSeat(state, player.seat));
  }
  io.to(`match:${matchId}:spectators`).emit("match:spectatorState", publicStateForSeat(state));
}

function reconnectMatch(io: Server, socket: AuthedSocket) {
  // Cancel any pending disconnect grace timer
  const graceTimer = disconnectGraceTimers.get(socket.user!.id);
  if (graceTimer) {
    clearTimeout(graceTimer);
    disconnectGraceTimers.delete(socket.user!.id);
  }

  const state = matchStore.findByUser(socket.user!.id);
  if (!state) return;
  const player = state.players.find((item) => item.userId === socket.user!.id);
  if (player) player.connected = true;
  matchStore.set(state);
  socket.join(`match:${state.id}`);
  broadcastState(io, state.id);
  io.to(`match:${state.id}:spectators`).emit("match:spectatorState", publicStateForSeat(state));
}

function maybeBotPowerSelect(io: Server, matchId: string) {
  const state = requireMatch(matchId);
  const first = state.players[state.firstPlayerSeat];
  if (!first?.isBot || state.phase !== "power-select") return;
  setTimeout(() => {
    const fresh = matchStore.get(matchId);
    if (!fresh || fresh.phase !== "power-select") return;
    // Pick the suit the bot has the most cards of
    const botHand = fresh.hands[fresh.firstPlayerSeat] || [];
    const suitCounts: Record<string, number> = {};
    for (const c of botHand) { suitCounts[c.suit] = (suitCounts[c.suit] || 0) + 1; }
    const bestSuit = (Object.entries(suitCounts).sort((a, b) => b[1] - a[1])[0]?.[0] ?? "spades") as Suit;
    const stateAfterDeal = dealRemainingCards(selectPowerSuit(fresh, fresh.firstPlayerSeat, bestSuit));
    stateAfterDeal.turnDeadline = Date.now() + env.TURN_TIMEOUT_MS;
    matchStore.set(stateAfterDeal);
    broadcastState(io, matchId);
    maybeBotTurn(io, matchId);
    if (!stateAfterDeal.players[stateAfterDeal.currentTurnSeat].isBot) {
      scheduleTurnTimeout(io, matchId, stateAfterDeal.currentTurnSeat, stateAfterDeal.turnDeadline, stateAfterDeal.turnGeneration);
    }
  }, env.BOT_THINK_MS);
}

function schedulePowerSelectTimeout(io: Server, matchId: string, expectedSeat: number, deadline: number) {
  const waitMs = Math.max(0, deadline - Date.now());
  setTimeout(() => {
    const fresh = matchStore.get(matchId);
    if (!fresh || fresh.phase !== "power-select" || fresh.firstPlayerSeat !== expectedSeat) return;

    // Auto-select best suit: count suits in the first player's 5 cards
    const hand = fresh.hands[fresh.firstPlayerSeat] || [];
    const suitCounts: Record<string, number> = {};
    for (const c of hand) {
      suitCounts[c.suit] = (suitCounts[c.suit] || 0) + 1;
    }
    const bestSuit = (Object.entries(suitCounts).sort((a, b) => b[1] - a[1])[0]?.[0] ?? "spades") as Suit;
    console.log(`[GAME] Match ${matchId}: Power-select timed out for human seat ${expectedSeat}. Auto-selected ${bestSuit}.`);

    if (fresh.players[expectedSeat]) {
      fresh.players[expectedSeat].timeoutCount = (fresh.players[expectedSeat].timeoutCount || 0) + 1;
    }
    io.to(`match:${matchId}`).emit("match:announcement", {
      message: `${fresh.players[expectedSeat]?.username ?? "Player"} was inactive on trump select (auto-picked ${bestSuit.toUpperCase()}).`,
      userId: fresh.players[expectedSeat]?.userId,
      username: fresh.players[expectedSeat]?.username,
      reason: "power-select-timeout",
    });

    const stateAfterDeal = dealRemainingCards(selectPowerSuit(fresh, fresh.firstPlayerSeat, bestSuit));
    stateAfterDeal.turnDeadline = Date.now() + env.TURN_TIMEOUT_MS;
    matchStore.set(stateAfterDeal);
    broadcastState(io, matchId);
    maybeBotTurn(io, matchId);
    if (!stateAfterDeal.players[stateAfterDeal.currentTurnSeat].isBot) {
      scheduleTurnTimeout(io, matchId, stateAfterDeal.currentTurnSeat, stateAfterDeal.turnDeadline, stateAfterDeal.turnGeneration);
    }
  }, waitMs);
}

// Bot-turn watchdog. The previous version had no retry: if
// chooseBotCard threw and no legal fallback card was found, the bot
// simply never played and the game stalled until the 45s turn timeout
// (Round 10, trick 6: Vector never played for ~11s, the timer sat
// under the wrong player, and the game only continued after the human
// re-played). Likewise a throw from playCard inside the setTimeout
// was uncaught and ended the bot's turn silently. Retries are bounded
// (3) and guarded by turnGeneration: if the turn has moved on since
// this call was scheduled, the retry does nothing, so a late retry
// can never play out of turn (playCard also throws when it is not
// the bot's turn, which is caught below).
function maybeBotTurn(io: Server, matchId: string, attempt = 0) {
  const state = matchStore.get(matchId);
  if (!state || state.phase !== "playing") return;
  const player = state.players[state.currentTurnSeat];
  if (!player?.isBot) return;
  const generationAtSchedule = state.turnGeneration;
  const retry = () => {
    if (attempt < 3) {
      console.error(
        `[BOT] retrying bot turn for match ${matchId} (attempt ${attempt + 1}/3)`
      );
      maybeBotTurn(io, matchId, attempt + 1);
    } else {
      console.error(
        `[BOT] giving up bot turn for match ${matchId} after 3 attempts; the turn timeout will advance the game`
      );
    }
  };
  setTimeout(() => {
    const fresh = matchStore.get(matchId);
    if (!fresh || fresh.phase !== "playing") return;
    const bot = fresh.players[fresh.currentTurnSeat];
    if (!bot?.isBot) return;
    // The turn moved on while we were waiting: nothing to do.
    if (fresh.turnGeneration !== generationAtSchedule) return;
    let card;
    try {
      card = chooseBotCard(fresh, fresh.currentTurnSeat, bot.botDifficulty ?? "medium");
    } catch (err) {
      console.error(`[BOT] chooseBotCard failed for seat ${fresh.currentTurnSeat}, falling back:`, err);
      const legal = legalCardsForSeat(fresh, fresh.currentTurnSeat);
      if (!legal || legal.length === 0) {
        retry();
        return;
      }
      card = legal[0];
    }
    let result;
    try {
      result = playCard(fresh, fresh.currentTurnSeat, card.id);
    } catch (err) {
      console.error(`[BOT] playCard failed for match ${matchId}:`, err);
      retry();
      return;
    }
    matchStore.set(fresh);
    broadcastState(io, matchId);
    void persistIfComplete(io, fresh);

    if (result.trickCompleted && !result.matchCompleted) {
      setTimeout(() => {
        const freshAfterTrick = matchStore.get(matchId);
        if (freshAfterTrick && freshAfterTrick.phase === "trick-resolving") {
          startNextTrick(freshAfterTrick);
          freshAfterTrick.turnDeadline = Date.now() + env.TURN_TIMEOUT_MS;
          matchStore.set(freshAfterTrick);
          broadcastState(io, matchId);
          maybeBotTurn(io, matchId);
          if (!freshAfterTrick.players[freshAfterTrick.currentTurnSeat].isBot) {
            scheduleTurnTimeout(io, matchId, freshAfterTrick.currentTurnSeat, freshAfterTrick.turnDeadline, freshAfterTrick.turnGeneration);
          }
        }
      }, 2000);
    } else {
      maybeBotTurn(io, matchId);
      if (fresh.phase === "playing" && !fresh.players[fresh.currentTurnSeat].isBot) {
        scheduleTurnTimeout(io, matchId, fresh.currentTurnSeat, fresh.turnDeadline!, fresh.turnGeneration);
      }
    }
  }, env.BOT_THINK_MS);
}

async function persistIfComplete(io: Server, state: ReturnType<typeof requireMatch>) {
  if (state.phase !== "complete") return;
  if (state.mode === "offline") return;
  
  const rankResults: Record<string, any> = {};

  // Apply ranked MMR updates BEFORE cleanup
  if (state.mode === "ranked") {
    const season = currentSeason();
    const humanPlayers = state.players.filter(p => !p.isBot);
    
    // Calculate average MMR of each team for opponent average
    const teamAPlayers = humanPlayers.filter(p => teamForSeat(p.seat) === "A");
    const teamBPlayers = humanPlayers.filter(p => teamForSeat(p.seat) === "B");
    
    for (const player of humanPlayers) {
      const myTeam = teamForSeat(player.seat);
      const won = state.winnerTeam === myTeam;
      // Use 0 as default opponent MMR (simple estimate for Iron III)
      const opponentAvg = 0;
      
      try {
        const result = await applyRankedResult(player.userId, season, opponentAvg, won);
        rankResults[player.userId] = {
          oldMmr: result.oldMmr,
          newMmr: result.newMmr,
          mmrDelta: result.mmrDelta,
          rank: result.rankDetail,
        };
      } catch (err) {
        console.error(`Failed to update rank for ${player.userId}:`, err);
      }
    }
    
    // Send rank update to each player
    for (const player of humanPlayers) {
      if (rankResults[player.userId]) {
        io.to(`user:${player.userId}`).emit("rank:updated", rankResults[player.userId]);
      }
    }
  }

  // ── Update Statistics & Check Achievements ────────────────────────
  const matchDurationMs = state.startedAt ? Date.now() - state.startedAt : undefined;
  for (const player of state.players.filter(p => !p.isBot)) {
    const myTeam = teamForSeat(player.seat);
    const won = state.winnerTeam === myTeam;
    const teamCaptures = state.captures[myTeam];
    const tensCapturedThisMatch = teamCaptures?.tens?.length ?? 0;
    const acesCapturedThisMatch = teamCaptures?.aces ?? 0;

    if (!isOfflineDevMode) {
      try {
        const stats = await StatisticsModel.findOneAndUpdate(
          { userId: player.userId },
          {
            $inc: {
              matches: 1,
              wins: won ? 1 : 0,
              tensCaptured: tensCapturedThisMatch,
              acesCaptured: acesCapturedThisMatch,
            },
            $setOnInsert: { currentWinStreak: 0, bestWinStreak: 0 },
          },
          { upsert: true, new: true }
        );

        const newStreak = won ? (stats.currentWinStreak + 1) : 0;
        const bestStreak = Math.max(stats.bestWinStreak, newStreak);
        await StatisticsModel.updateOne(
          { userId: player.userId },
          { $set: { currentWinStreak: newStreak, bestWinStreak: bestStreak } }
        );

        const rankTier = rankResults[player.userId]?.rank?.tier;
        const newAchievements = await checkAndAwardAchievements(
          player.userId, state, won,
          {
            matches: stats.matches,
            wins: stats.wins,
            tensCaptured: stats.tensCaptured,
            acesCaptured: stats.acesCaptured,
            currentWinStreak: newStreak,
            bestWinStreak: bestStreak,
          },
          rankTier,
          matchDurationMs
        );

        if (newAchievements.length > 0) {
          const defs = newAchievements.map(code => ACHIEVEMENTS.find(a => a.code === code)).filter(Boolean);
          io.to(`user:${player.userId}`).emit("achievements:unlocked", { achievements: defs });
        }
      } catch (err) {
        console.error(`Failed to update statistics for ${player.userId}:`, err);
      }
    }
  }

  setTimeout(() => {
    matchStore.delete(state.id);
  }, 10000);

  if (isOfflineDevMode) return;
  await MatchModel.create({
    mode: state.mode,
    state,
    players: state.players,
    winnerTeam: state.winnerTeam,
    completedAt: new Date()
  });
  await ReplayModel.create({
    matchId: state.id,
    events: state.replayEvents,
    powerSuit: state.powerSuit,
    winnerTeam: state.winnerTeam,
    durationMs: matchDurationMs
  });
}

function requireMatch(matchId: string) {
  const state = matchStore.get(matchId);
  if (!state) throw new Error("Match not found");
  return state;
}

function seatForUser(players: PlayerSeat[], userId: string) {
  const player = players.find((item) => item.userId === userId);
  if (!player) throw new Error("User is not seated in this match");
  return player.seat;
}

async function broadcastFriendStatus(io: Server, userId: string, status: "online" | "offline") {
  if (isOfflineDevMode) return;
  try {
    const friends = await FriendModel.find({
      status: "accepted",
      $or: [{ requesterId: userId }, { addresseeId: userId }]
    });
    for (const f of friends) {
      const otherId = f.requesterId.toString() === userId ? f.addresseeId.toString() : f.requesterId.toString();
      io.to(`user:${otherId}`).emit("friend:status", { userId, status });
    }
    // Update user status in DB
    await UserModel.updateOne({ _id: userId }, { $set: { status, lastSeenAt: new Date() } });
  } catch (err) {
    console.error("broadcastFriendStatus error:", err);
  }
}

function scheduleTurnTimeout(io: Server, matchId: string, expectedSeat: number, deadline: number, expectedGeneration: number) {
  const waitMs = Math.max(0, deadline - Date.now());
  
  setTimeout(() => {
    const state = matchStore.get(matchId);
    if (!state || state.phase !== "playing" || state.currentTurnSeat !== expectedSeat) return;
    if (state.turnGeneration !== expectedGeneration) return; // Reject stale timeout
    
    // Disable auto-play timer for humans in offline (bot) matches
    if (state.mode === "offline") return;

    const player = state.players[expectedSeat];
    if (player.isBot) return;
    
    player.timeoutCount = (player.timeoutCount || 0) + 1;
    console.log(`[GAME] Match ${matchId}: Seat ${expectedSeat} (${player.username}) timed out (count: ${player.timeoutCount}). Auto-playing card.`);

    io.to(`match:${matchId}`).emit("match:announcement", {
      message: `${player.username} was inactive (auto-played).`,
      userId: player.userId,
      username: player.username,
      reason: "auto-play",
    });

    const legalCards = legalCardsForSeat(state, expectedSeat);
    if (!legalCards || legalCards.length === 0) return;
    
    let cardToPlay = legalCards[0];
    
    try {
      const result = playCard(state, expectedSeat, cardToPlay.id);
      
      // Always refresh deadline after any auto-played card
      state.turnDeadline = Date.now() + env.TURN_TIMEOUT_MS;
      
      matchStore.set(state);
      broadcastState(io, matchId);
      void persistIfComplete(io, state);
      
      if (result.trickCompleted && !result.matchCompleted) {
        setTimeout(() => {
          const fresh = matchStore.get(matchId);
          if (fresh && fresh.phase === "trick-resolving") {
            startNextTrick(fresh);
            fresh.turnDeadline = Date.now() + env.TURN_TIMEOUT_MS;
            matchStore.set(fresh);
            broadcastState(io, matchId);
            maybeBotTurn(io, matchId);
            if (!fresh.players[fresh.currentTurnSeat].isBot) {
               scheduleTurnTimeout(io, matchId, fresh.currentTurnSeat, fresh.turnDeadline, fresh.turnGeneration);
            }
          }
        }, 2000);
      } else {
        maybeBotTurn(io, matchId);
         if (state.phase === "playing" && !state.players[state.currentTurnSeat].isBot) {
            scheduleTurnTimeout(io, matchId, state.currentTurnSeat, state.turnDeadline!, state.turnGeneration);
         }
      }
    } catch (err) {
      console.error("Auto-play timeout error", err);
    }
  }, waitMs);
}
