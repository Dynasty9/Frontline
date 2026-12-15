# Isolated menu handoff check

Run on Linux with a display (a private X display is suitable):

```sh
python3 tools/check_menu_offer.py --godot /path/to/godot --output /tmp/menu-handoff-results
```

The output directory must be new. The runner mounts the real menu in a temporary project and uses separate disposable settings profiles. No force-offer flag is used. Pointer events activate Begin before Missions exists, rejection/restart/retry, Skip, and the alternate Missions entry. Accepted handoffs also check duplicate callback activation.

Service autoload startup is suppressed, preparation hints do nothing, and native launch and web host/start calls return inert outcomes. The web branch is selected by a fixture-only predicate substitution: this is not browser runtime or scene-readiness coverage. The runner never loads the game scene, starts a server, or saves footage. The `.gd.in` template is materialized only inside that temporary project so the game's normal script import does not compile fixture-only interfaces.
