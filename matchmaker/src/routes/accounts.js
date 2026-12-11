// Signing in and out (auth.js), and the signed-in player's own profile.

import { toUser } from '../auth.js';
import { bearer, HttpError, suspendedMessage } from '../http.js';

export function accountRoutes(ctx) {
	const { auth, limits, notBanned, needAuth, account, isDeveloper } = ctx;
	return {
		'POST /auth/signup': async ({ ip, body }) => {
			needAuth();
			limits.hit('auth', ip, 10);
			await notBanned(ip);
			return auth.signup(body.email, body.password, body.callsign);
		},

		'POST /auth/login': async ({ ip, body }) => {
			needAuth();
			limits.hit('auth', ip, 10);
			return { session: await auth.login(body.email, body.password) };
		},

		// Signing in with GitHub: where to send the player ({url}), then the code
		// they come back with, swapped for a session (see auth.js).
		'POST /auth/oauth': async ({ ip, body }) => {
			needAuth();
			limits.hit('auth', ip, 10);
			return { url: auth.oauthUrl(body.provider, body.redirect_to, body.code_challenge) };
		},

		'POST /auth/exchange': async ({ ip, body }) => {
			needAuth();
			limits.hit('auth', ip, 10);
			return { session: await auth.exchange(body.code, body.code_verifier) };
		},

		// An existing website login authorizes a separate session for the game.
		'POST /auth/game': async ({ req, ip }) => {
			needAuth();
			limits.hit('auth', ip, 10);
			const me = await auth.user(bearer(req)).catch(() => null);
			if (me?.suspended) throw new HttpError(403, suspendedMessage(me.suspended));
			const session = await auth.gameSession(bearer(req));
			return { token: session.refresh_token };
		},

		'POST /auth/refresh': async ({ ip, body }) => {
			needAuth();
			limits.hit('refresh', ip, 30);
			return { session: await auth.refresh(body.refresh_token) };
		},

		// this session; {scope: "global"} for every session the account has
		'POST /auth/logout': async ({ req, body }) => {
			needAuth();
			const token = bearer(req);
			if (token) await auth.logout(token, body.scope === 'global' ? 'global' : 'local');
			return { ok: true };
		},

		// admin: whether they're a developer, so the website shows them its admin pages
		'GET /me': async ({ req }) => {
			const a = await account(req, true);
			return { user: toUser(a), admin: await isDeveloper(a) };
		},

		// {callsign, icon, avatar, hide_history}, any of them. Renaming counts
		// against the sign-in limit as it always has; a player trying on
		// insignia (or a picture) gets more goes.
		'PATCH /me': async ({ req, ip, body }) => {
			if (body.callsign !== undefined) limits.hit('auth', ip, 10);
			else limits.hit('icon', ip, 30);
			const a = await account(req, true, true);
			const change = { callsign: body.callsign, icon: body.icon, avatar: body.avatar, hide_history: body.hide_history };
			if (Object.values(change).every((v) => v === undefined)) throw new HttpError(400, 'Nothing to change.');
			return { user: await auth.updateProfile(a.token, a, change) };
		},
	};
}
