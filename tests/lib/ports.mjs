import dgram from "node:dgram";
import { once } from "node:events";
import net from "node:net";

// Ask the OS for an unused loopback port of the same kind the game will bind.
// It is free again once the helper resolves, so start the listener straight away.
export async function freeTcpPort() {
  const server = net.createServer();
  server.listen(0, "127.0.0.1");
  await once(server, "listening");
  const { port } = server.address();
  await new Promise((resolve) => server.close(resolve));
  return port;
}

export async function freeUdpPort() {
  const socket = dgram.createSocket("udp4");
  socket.bind(0, "127.0.0.1");
  await once(socket, "listening");
  const { port } = socket.address();
  await new Promise((resolve) => socket.close(resolve));
  return port;
}
