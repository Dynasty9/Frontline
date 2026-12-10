// The do-nothing bot: gives no orders at all. Its starting squads defend
// themselves under their own leaders and nothing more. The floor of the ladder.
import { runBot } from "./protocol.mjs";

runBot({ decide: () => [] });
