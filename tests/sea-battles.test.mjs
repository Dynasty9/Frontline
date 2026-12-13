// A late captain joins a running battle on an actual loopback ENet link.
// Step both processes so UDP handshakes, orders and snapshots reach the peer.
import assert from "node:assert/strict";
import { createSocket } from "node:dgram";
import { test } from "node:test";
import { Game, v3 } from "./lib/game.mjs";

const freePort = () => new Promise((resolve, reject) => {
  const socket = createSocket("udp4");
  socket.once("error", reject);
  socket.bind(0, "127.0.0.1", () => {
    const { port } = socket.address();
    socket.close(() => resolve(port));
  });
});

for (const coop of [false, true]) {
  test(`late sea captain takes ${coop ? "an allied escort" : "the opposing helm"}`, async () => {
    const port = `--port=${await freePort()}`;
    const host = await Game.start({ args: ["--scenario=sea", "--listen", "--play", "--seed=8", port, coop ? "--coop" : "--duel"] });
    let client;
    try {
      await host.step(8);
      client = await Game.start({ args: ["--join=127.0.0.1", port] });
      const step = (ticks) => Promise.all([host.step({ticks}), client.step({ticks})]);
      let local, remote;
      for (let i = 0; i < 200; i++) {
        [local, remote] = await step(4);
        if (remote.mine >= 0) break;
      }
      assert.equal(remote.side, coop ? 0 : 1);
      assert.equal(remote.seed, local.seed);
      assert.equal(remote.mine, 1);
      assert.equal(remote.ships[1].helm, true);
      assert.ok(remote.tick >= 240);
      if (coop) {
        // An owned flagship cannot be commandeered, even by its teammate.
        await client.send("sea", {ship: 0, order: "take"});
        await client.send("sea", {ship: 2, order: "take"});
        await client.send("sea", {ship: 2, order: "spread"});
        await client.send("sea", {ship: 2, order: "smoke"});
      } else {
        assert.equal(remote.ships[0].target, undefined);
        assert.equal(remote.ships[0].spot, undefined);
        await client.send("sea", {ship: 0, order: "take"});
        await client.send("sea", {order: "target", point: v3(0, 0)});
        await client.send("sea", {order: "point", point: {v3: [2, 8, -70]}});
        await client.send("sea", {order: "ammo", point: v3(1, 0)});
        await client.send("sea", {order: "auto"});
        await host.send("sea", {order: "auto"});
      }
      for (let j = 0; j < 10; j++) [local, remote] = await step(10);
      assert.equal(local.mine, 0);
      assert.equal(remote.mine, coop ? 2 : 1);
      if (coop) {
        assert.equal(local.ships[2].helm, true);
        assert.equal(remote.ships[2].narrow, true);
        assert.equal(local.ships[2].narrow, true);
        assert.equal(remote.ships[1].helm, false);
      } else {
        assert.equal(remote.ships[1].ammo, 1);
        assert.deepEqual(remote.ships[1].spot, [2, 8, -70]);
        assert.equal(local.ships[1].spot, undefined);
        // Hand both ships back, so they manoeuvre as well as shoot.
        await host.send("sea", {order: "crew"});
        await client.send("sea", {order: "crew"});
        for (let i = 0; i < 155 && remote.winner < 0; i++) [local, remote] = await step(180);
        assert.ok(remote.winner >= 0);
        assert.equal(remote.winner, local.winner);
        assert.deepEqual(remote.score, local.score);
        for (const i of [0,1]) {
          assert.ok(local.ships[i].shots > 10 && local.ships[i].hits > 0);
          assert.deepEqual(remote.ships[i], local.ships[i]);
        }
      }
      for (const game of [host,client]) assert.deepEqual((await game.scriptErrors()).recent, []);
    } finally {
      const code = await client?.close();
      assert.equal(await host.close(), 0, host.output.slice(-16).join("\n"));
      if (client) assert.equal(code, 0, client.output.slice(-16).join("\n"));
    }
  });
}
