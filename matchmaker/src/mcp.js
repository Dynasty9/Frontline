// The admin area for agents: a Model Context Protocol server over Streamable
// HTTP (POST /mcp, one JSON-RPC message or a batch per request, answered as
// plain JSON). An agent connects with an admin API key as its bearer token,
// exactly as a script calling the /admin routes would (server.js checks it),
// and gets read-only tools over the same data the website's admin pages show:
// crash and performance reports, battles, players, live lobbies, replays and
// the error tally.
//
// No sessions and no server-sent events: every tool answers at once, so the
// protocol's simplest form is all there is to it.

export const PROTOCOL_VERSIONS = ['2025-11-25', '2025-06-18', '2025-03-26', '2024-11-05'];
export const MCP_BODY = 64 * 1024;

const ok = (id, result) => ({ jsonrpc: '2.0', id, result });
const fail = (id, code, message) => ({ jsonrpc: '2.0', id: id ?? null, error: { code, message } });

export class ToolError extends Error {}

// tools: [{name, description, input: {properties, required}, run(args, who)}]
export function createMcp({ name, version, tools, instructions = '' }) {
	const byName = new Map(tools.map((t) => [t.name, t]));
	const list = tools.map((t) => ({
		name: t.name,
		title: t.title,
		description: t.description,
		inputSchema: { type: 'object', properties: t.input?.properties ?? {}, required: t.input?.required ?? [], additionalProperties: false },
		annotations: { readOnlyHint: true, openWorldHint: false },
	}));

	async function one(msg, who) {
		if (!msg || typeof msg !== 'object' || msg.jsonrpc !== '2.0' || typeof msg.method !== 'string') return fail(msg?.id, -32600, 'Invalid request.');
		const { id, method, params = {} } = msg;
		// a notification (no id) gets no answer
		if (id === undefined) return null;
		switch (method) {
			case 'initialize': {
				const asked = params?.protocolVersion;
				return ok(id, {
					protocolVersion: PROTOCOL_VERSIONS.includes(asked) ? asked : PROTOCOL_VERSIONS[0],
					capabilities: { tools: { listChanged: false } },
					serverInfo: { name, version },
					instructions,
				});
			}
			case 'ping':
				return ok(id, {});
			case 'tools/list':
				return ok(id, { tools: list });
			case 'tools/call': {
				const tool = byName.get(params?.name);
				if (!tool) return fail(id, -32602, `No tool called ${params?.name}.`);
				try {
					const result = await tool.run(params.arguments ?? {}, who);
					const structured = result && typeof result === 'object' && !Array.isArray(result) ? result : { result };
					return ok(id, { content: [{ type: 'text', text: JSON.stringify(result) }], structuredContent: structured });
				} catch (e) {
					// the tool's own failure (bad id, nothing found): the agent reads it and tries again
					if (e instanceof ToolError || e?.status) return ok(id, { content: [{ type: 'text', text: e.message }], isError: true });
					throw e;
				}
			}
			default:
				return fail(id, -32601, `No method ${method}.`);
		}
	}

	// The response body for a request body (null: 202 Accepted, nothing to say).
	return async function handle(body, who) {
		if (Array.isArray(body)) {
			const out = (await Promise.all(body.map((m) => one(m, who)))).filter(Boolean);
			return out.length ? out : null;
		}
		return one(body, who);
	};
}
