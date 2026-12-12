# Sea Battles

Choose **Sea Battles** on the title screen or **Warships in Port** in the title screen's Field Manual. Pick a flagship from the list, leave the opponent on Auto and press **Battle stations**. For a first gunnery exercise, switch to **Duel** and pick Bismarck. Her automatic opponent is Prince of Wales.

## Building a fleet

**Frontline Tier X** is a fleet format. Roman numerals beside individual names are the original World of Warships PC tiers. A Tier V ship keeps its own guns, armor and hit points. Automatic opponents favor a similar PC tier and role, with named pairings such as Warspite and Giulio Cesare. Fleets can mix tiers, years and theaters. The fleet editor makes alternative matchups possible.

| Port list | What you can select |
|---|---|
| Frontline Tier X · WWII | 88 wartime flagships from 12 navies. 38 battleships, 25 cruisers and 25 destroyers. No prototypes, training-only ships or postwar completions. |
| WoWS · Tier X only | 11 original PC Tier X flagships, including four optional fits. Escorts can come from other tiers. |
| All ships | 92 WWII fits and the 1915 Viribus Unitis. The latter can only fight a duel. |

Either flagship can be a battleship (BB), a heavy or light cruiser (CA or CL), or a destroyer (DD). **Escorts** picks the other two roles on both sides. Auto uses ships as close as possible to the flagship's original tier, with national presets to break ties. Germany, Britain, the United States, Japan, France, Italy and the Soviet Union have all three roles. Dutch, Polish, Canadian, Australian and New Zealand ships use British allies for missing roles. Flags show the operating navy in the modeled year. The [index below](#ship-sources) groups sister ships and shows each profile's PC tier.

The standard list includes iconic one-offs such as Hood and Shimakaze. Kitakami's unusual forty-tube escort conversion and Gearing, on trials and training in 1945, are opt-in. Tromp and Attilio Regolo were historically cruisers and occupy the PC destroyer slot only by explicit selection. Hood is labeled battlecruiser and fills the battleship slot. Aircraft carriers, submarines and paper designs are outside this mode.

Search for a class to see its sisters. For example, `Iowa`, `Kongo` and `Myoko` each find four ships. Accents are optional. Up and Down step through the filtered list. Search for an enemy by ship, class or navy, or leave the choice on Auto. Frontline prepares both fleets before starting a battle. Cancel or Escape returns you to the same setup.

## Inspect a ship

- **Move around it.** Drag to orbit, Shift-drag or middle-drag to pan, and scroll or pinch to zoom toward the cursor. Double-click a fitting to center it. Choose Bridge, Turrets or Deck for a close-up. Click the zoom ratio to fit the hull at the current angle. Reset or Home restores the starting view. Changing ships keeps the angle and relative zoom. Reduce Motion removes the camera glide.
- **Inspect armament.** The outlines follow the main guns, secondaries, torpedo tubes and light AA. Pick a category to clear the other outlines. Hover to see the fitted weapon, its station, coordinates and, where applicable, its firing sector and reload. Click to pin it. Use the arrows to reach obstructed mounts. Drag or scroll over the preview to rotate or magnify it and double-click to reset. Click the same weapon or press Escape to unpin.
- **Read the armor.** Armor overlays the rated plates on the visible ship in dry dock. Inner shows the internal protection. Move the slider to change opacity or choose Isolate to hide the exterior. Hover a plate for its thickness and angle from the surface normal. Rooms shows illustrative magazine, engine, boiler and steering spaces.
- **Take a section.** Drag the cut along the small plan, or scroll a metre at a time. Hover a line or its label to highlight the matching cross section.

## How to fight

1. **Prepare** in Port. Check which turrets can bear at the angle you intend to fight. Choose the fleets and press Battle stations.
2. **Steer** with W and S for the engine telegraph and A and D for the rudder. Space orders stop. F hands the ship back to its crew or takes the helm of the selected ally. C selects the next ally.
3. **Fire** with the left mouse button. Shift fires one ready mount. T tracks a spotted enemy and predicts its course. Z or the wheel brings up the sight. Right-drag in the sight to correct lead and range, Alt-click to aim at a fixed point. Try 1 or 2 to change shells, 3 for tubes, B for automatic fire, V to follow a shell or torpedo.
4. **Survive** by angling the armored belt. R controls damage, H repairs recoverable damage and G lays destroyer smoke. L shows which plates recent hits crossed, impact angles, module damage and the outcome. F1 shows the current bindings and F2 hides the HUD.
5. **Command** from the Tab chart. Select an ally, right-click water for a course, Shift-right-click to add a waypoint or select a spotted enemy to focus fire. Order the crew to hold, patrol or withdraw. Take another surviving helm if your ship sinks.

A duel has no capture points. In Sea Control, a neutral zone takes 26 seconds to capture. An uncontested owned zone earns 3 points every 5 seconds. Sinking a ship earns 100. Destroy the opposing fleet or reach 1,000 points. At 15 minutes, the higher score wins. A tie or simultaneous elimination is a draw.

## Multiplayer and replay

Choose **LAN co-op** for three captains on one side, or **LAN versus** for one to three per side. On another desktop running the same build, use the Server Browser to connect to the host's LAN address on UDP port 7777. The host starts immediately. Crews sail unclaimed ships and take over when a captain leaves. The host runs the simulation and filters contacts and orders by team. The browser build has solo play and observation, without LAN hosting.

**Watch AI** hands the whole battle to the crews. From Port, **Watch last battle** replays the host's most recent completed interactive match. The local replay holds the fleet, map seed, accepted orders and a checksum of the combat layouts. LAN peers and replays require the same layouts. Recordings from the earlier experimental sea builds are incompatible. Sea and land replays have separate files. The speed button cycles through 1×, 2× and 4× in offline play.

## Frontline models and World of Warships measurements

All 93 ship models come with Frontline. Port, the weapon previews, battles and replays use the same hulls and fitted weapons. No World of Warships installation, downloads or model packs are needed. Only the optional side-by-side viewer needs a local reference file.

| Part | How Frontline builds it |
|---|---|
| Exterior | Each fit has a [deck plan](../assets/sea/plans). Frontline builds the hull, superstructure, funnels, bridge, spars, gunhouses, radar, boats, cranes and deck fittings from measurements and shared parts. Paint, weathering, railings, rigging and small fittings are original interpretations. |
| Armor | [Cross sections](../assets/sea/sections) describe 85 hulls and 69 armored gunhouses. Each ship and rotating mount has its own thicknesses by material and layer. Shell impacts, the armor overlay and the section view use the same rebuilt surfaces. A zero or absent rating adds no steel. Some secondary guns have no rated gunhouse. Room outlines are illustrative. |
| Weapons | The [fleet register](../assets/sea/fleet.json) records station names, positions, bearings, traverse and elevation limits, excluded firing sectors, torpedo steering, gun pivots and muzzle positions. Roof guns follow their turret. Where a sister ship supplies a station or weapon, the register identifies the donor. |
| Combat | The selected fit keeps its battery and ammunition. Flight, dispersion, penetration, damage, detection and consumables use Frontline's rules. Light AA and depth charges are decorative. Dual-purpose guns fire at surface targets. |

Port keeps the current ship visible while the next one is being built. It retains the three most recently inspected ships and shares compatible weapons across sisters. **Ship data** names the reference hull and upgrade, the year of the fit, the rated surfaces and any missing stations. **Armament** shows the coordinates in metres and the firing sectors.

### Sources and verification

The [pinned PC 15.11 archive](https://github.com/landaire/wows-replay-data/blob/2624b6b7b7c453c02faef807cf904bda4c741d64/15.11.0_13699633/metadata.toml) supplies armor measurements and GameParams ratings. Station and deck measurements use the [matching PC client](https://dl-wows-gc.wargaming.net/ww/patches/wows_15.11.0.0.13699633_ww/wows.ww_15.11.0.0.13699633_client.dspkg) as a reference. The [model format](https://github.com/landaire/wows-toolkit/blob/dd6c0f3fdc1de18aae22da5f9ff2b05fdc22dda3/docs/MODELS.md) describes the coordinate frames and layers. A PC point maps to `15 × (x, y, −z)` metres. The bow points along negative Z and Y measures height above the waterline. Frontline generates its own meshes and materials. The repository and game exports exclude client art, textures, model exports and packs.

An offline audit compared the rebuilt surfaces from the running game with the PC ratings and geometry for each installed hull and mount. All 6,354 positive thickness ratings agreed. Sampling the corners, edge midpoints and centres of faces in both directions gave 3,946,201 comparisons. The largest sampled distance to the corresponding surface was 3.15 mm. All 2,798 placed stations agreed with the selected refit coordinates, including the two plan measurements on Kongō. These checks measure agreement with the references. They cannot establish the location of every fitting or plate on a historical ship.

### Compare ships in a source checkout

**Compare with WoWS** appears in Port when a matching local reference is available. Frontline is on the left and the stock PC ship on the right. The camera, scale and lighting are synchronized. Orbit, pan, zoom or double-click a detail on either side. **Bridge**, **Turrets** and **Deck** select close-ups. On Gneisenau, for instance, compare the wartime triples with the PC twins.

Use [wowsunpack 0.48](https://github.com/landaire/wows-toolkit/tree/fd37f4173f53e9f6a1b64568bc826ae525b2877b/crates/wowsunpack) with a local PC 15.11 installation. For any ship except Bismarck, take the `ship` index and `upgrade` from its entry under `ships` in the fleet register. Save the stock exterior to `build/sea/references/<id>.glb`. For example, from the checkout run

```sh
mkdir -p build/sea/references
wowsunpack --game-dir "/path/to/World_of_Warships" export-ship PGSB107 \
    --hull PGUH611_GNEISENAU_A --contents mesh --max-texture-size 4096 \
    -o build/sea/references/gneisenau.glb
```

Bismarck uses two files so you can also compare the armor. To open [Bismarck ’41](https://wowsdb.com/en/database/ships/bismarck-41-f177a124a8) at the bridge, run

```sh
mkdir -p build/sea
wowsunpack --game-dir "/path/to/World_of_Warships" export-ship PGSB708 --contents mesh --max-texture-size 4096 -o build/sea/Bismarck-41.glb
wowsunpack --game-dir "/path/to/World_of_Warships" export-ship PGSB708 --contents armor -o build/sea/Bismarck-41-armor.glb
python3 tools/launch.py live -- --sea-port --ship=bismarck --compare=bridge
```

**Quarter**, **Side** and **Top** restore the armor panels. **Broadside** rotates both sets of main turrets and their armor. **Inner armor** shows internal plates. **Isolate** hides the lower hulls. **Mounts** outlines Frontline's four main, fourteen secondary and twenty-two AA stations. Click a weapon to pin its rotatable model.

Bismarck's independent armor export records color bands. The viewer checks that the centre of each reference triangle lies within 5 mm of a rebuilt surface with the same band on the same fixed or rotating part. The matched plate supplies the millimetre reading. All 4,540 reference samples matched, including 3,951 with positive thickness. The separate position and bearing check matched all 40 stations. The viewer loads reference files only while comparing ships.

World of Warships and its reference artwork are © Wargaming. Frontline is unaffiliated with Wargaming. See the [player content policy](https://legal.wargaming.net/en/user-documents/content-policies/player-content-policy/).

### Wartime equipment and gaps

Every main gun station and torpedo bank comes from the selected PC hull. Of 602 secondary stations, 600 also come from that hull. The exception is Kongō's 1944 addition. The historical year describes the equipment and operator. Where the inventories differ, the register favors matching equipment and the wartime arrangement among the available PC sockets. A replacement's coordinates are exact for the selected PC socket. Its assignment to the real refit is a reconstruction. Where the PC hull represents another year, **Ship data** shows the PC model separately.

| Fit | Treatment |
|---|---|
| Gneisenau, Z-23, Myōkō class | 19 mounts use the ship's own PC station and a weapon measured on another PC ship. Gneisenau uses three Scharnhorst 283 mm triples on the longer PC hull. Z-23 uses Z-39's 150 mm guns. Atago supplies the quadruple torpedo banks for the four Myōkō sisters. |
| Kongō | Two twin 127 mm mounts absent from the PC hull are measured from [Yoshio Satō's October 1944 drawing, pp. 166–167](https://note.com/modelart_info/n/nae0c6a57bb0e). The plan places them 54.1% of the way from JGS6 to JGS12 longitudinally. The plan and elevation give approximately (±12.7, 6.8, −13.8) m. Elevation and traverse limits use neighboring mounts. Two light triple mounts use the former [aft rangefinder sites](https://www.combinedfleet.com/kongo.htm). |
| Oktyabrskaya Revolutsiya | [Late 1941](https://static10.labirint.ru/books/457685/demo.pdf#page=14) has ten 120 mm casemates after two were replaced with twin 76 mm guns and four more were landed. |
| South Dakota class | The [1944 fits](https://www.navypedia.org/ships/usa/us_bb_sdakota.htm) have twelve quadruple Bofors each. Massachusetts carries 43 single 20 mm mounts, Alabama 52 singles, Indiana 44 singles and four twins. |
| Other light AA | 1,728 placed stations. Of these, 95 borrow a same-class PC location and 289 carry a different weapon. The two groups can overlap. Each is identified in Armament. |

Missouri, Massachusetts and Fuyutsuki have new AA platforms at sites measured on Iowa, Alabama and Akizuki respectively. Mutsu uses eight sites and three deck levels from Nagato, plus its own two former 40 mm sites. This clears the 127 mm guns and searchlights on the earlier PC hull. Frontline reconstructs the covers over Mutsu’s torpedo ports, Johnston’s stern pedestal, Kongō’s extra gun platforms and unused casemate covers on Kongō and Haruna. The new platforms on Kongō replace two boats, their stowage and cranes. These additions are decorative and have no armor rating.

Across all 93 ships, 2,796 exterior weapon placements use 211 models. Rodney’s two fixed 622 mm tubes are internal. The Armament card shows their positions and firing data without an exterior model.

Thirteen light mounts have no verified free PC station. **Ship data** lists them as **Inventory only** and the 3D model omits them. Baltimore lacks one 20 mm single, North Carolina four 20 mm singles, Wisconsin two 20 mm twins, Nagato four 25 mm singles and Shimakaze two 25 mm triples.

### Sisters with different weapons

For nine vessels whose names appear only in crossover profiles, the index preserves the PC **ARP** or **AL** prefix. Port uses the historical name, year and flag. The crossover supplies the tier and game statistics. Each vessel appears once. Frontline omits the crossover paint and Littorio’s emblem.

- [Hiei and Kirishima](https://navypedia.org/ships/japan/jap_bb_kongo.htm) carry fourteen 152 mm casemate guns and four twin 127 mm mounts in 1942. [Haruna](https://www.combinedfleet.com/haruna.htm) has twelve casemate guns and a lower bridge after her 1943 refit. [Kongō](https://www.combinedfleet.com/kongo.htm) has eight casemate guns and six twins in early 1944. The four sisters share the upgraded PC 356 mm battery and its [firing arcs](https://shiptool.st/?S=JB7&T=MB).
- [Myōkō and Nachi](https://www.navypedia.org/ships/japan/jap_cr_nachi.htm) carry four quadruple torpedo banks in their early 1944 and early 1942 fits. Haguro and Ashigara carry two after their aft banks were removed in 1944. The four ships also have different light batteries.
- [Maya](https://www.combinedfleet.com/maya_t.htm) has four twin main turrets and six twin 127 mm mounts in spring 1944. Atago and [Takao](https://combinedfleet.com/takao_t.htm) have five and four respectively. Maya uses her own [firing plan](https://shiptool.st/?S=JC517&T=MB). The light battery represents installed guns and excludes portable machine guns.
- [Yukikaze](https://www.combinedfleet.com/yukika_t.htm) carries all three twin turrets in 1942. Her [PC torpedoes](https://shiptool.st/?S=JD718&T=TORP) are faster and shorter-ranged than Kagerō's. [Littorio](https://www.navypedia.org/ships/italy/it_bb_vittorio_veneto.htm) uses her class's wartime hull length, early light battery and the AL profile's AP and HE.

## Ship sources

Each named link opens its [WoWS DB](https://wowsdb.com/en/database/ships) profile. The year is the modeled fit and the Roman numeral is the original PC tier. The class link opens the reference battery diagram in Ship Tool. The history link gives class details and wartime service. See the [PC Tier X list](https://wowsdb.com/en/database/ships/tier/10) for the distinction between the PC and Frontline rosters.

| Navy | Slot | Class / plan | PC profile · tier · year | Service and protection |
|---|---|---|---|---|
| Germany | BB | [Bismarck](https://shiptool.st/?S=GB708&T=MB) | [Bismarck '41](https://wowsdb.com/en/database/ships/bismarck-41-f177a124a8) VIII · 1941<br>[Tirpitz](https://wowsdb.com/en/database/ships/tirpitz-8a6992b5dc) VIII · 1943 | [History](https://navypedia.org/ships/germany/ger_bb_bismarck.htm) · [Bismarck](https://www.kbismarck.com/armament.html) |
| Germany | BB | [Scharnhorst](https://shiptool.st/?S=GB507&T=MB) | [Scharnhorst](https://wowsdb.com/en/database/ships/scharnhorst-1039374a31) VII · 1943<br>[Gneisenau](https://wowsdb.com/en/database/ships/gneisenau-3bd3beb91b) VII · 1942 | [History](https://www.navypedia.org/ships/germany/ger_bb_scharnhorst.htm) |
| Germany | CA | [Admiral Hipper](https://shiptool.st/?S=GC508&T=MB) | [Admiral Hipper](https://wowsdb.com/en/database/ships/admiral-hipper-7ad77ded9c) VIII · 1942<br>[Prinz Eugen](https://wowsdb.com/en/database/ships/prinz-eugen-2295614a89) VIII · 1941 | [History](https://navypedia.org/ships/germany/ger_cr_hipper.htm) |
| Germany | DD | [Type 1936A](https://shiptool.st/?S=GD508&T=MB) | [Z-23](https://wowsdb.com/en/database/ships/z-23-8880e917c7) VIII · 1943<br>[Z-39](https://wowsdb.com/en/database/ships/z-39-f53db97069) VII · 1945 | [History](https://www.navypedia.org/ships/germany/ger_dd_1936a.htm) |
| Britain | BB | [Admiral](https://shiptool.st/?S=BB507&T=MB) | [Hood](https://wowsdb.com/en/database/ships/hood-1ed6fbe870) VII · 1941 | [History](https://navypedia.org/ships/uk/brit_bb1_hood.htm) · [Hood](https://hmshood.org.uk/ship/aaa.htm) |
| Britain | BB | [King George V](https://shiptool.st/?S=BB708&T=MB) | [Prince of Wales](https://wowsdb.com/en/database/ships/prince-of-wales-56bcf7e1a8) VIII · 1941<br>[Duke of York](https://wowsdb.com/en/database/ships/duke-of-york-424ab181d7) VII · 1943<br>[King George V](https://wowsdb.com/en/database/ships/king-george-v-2a72235a16) VII · 1941 | [History](https://navypedia.org/ships/uk/brit_bb1_king_george_v.htm) |
| Britain | BB | [Nelson](https://shiptool.st/?S=BB517&T=MB) | [Nelson](https://wowsdb.com/en/database/ships/nelson-f2c940d0f5) VII · 1942<br>[Rodney](https://wowsdb.com/en/database/ships/rodney-43ddf1b189) VII · 1941 | [History](https://navypedia.org/ships/uk/brit_bb1_nelson.htm) |
| Britain | BB | [Queen Elizabeth](https://shiptool.st/?S=BB2&T=MB) | [Warspite](https://wowsdb.com/en/database/ships/warspite-2c61dd0432) VI · 1940<br>[Queen Elizabeth](https://wowsdb.com/en/database/ships/queen-elizabeth-44bbfa0726) VI · 1941 | [History](https://www.navypedia.org/ships/uk/brit_bb1_queen_elizabeth.htm) |
| Britain | CL | [Edinburgh](https://shiptool.st/?S=BC108&T=MB) | [Belfast '43](https://wowsdb.com/en/database/ships/belfast-43-2db9a44610) VIII · 1943<br>[Edinburgh](https://wowsdb.com/en/database/ships/edinburgh-8982f92e2e) VIII · 1942 | [History](https://www.navypedia.org/ships/uk/brit_cr_edinburgh.htm) |
| Britain | CL | [Fiji](https://shiptool.st/?S=BC107&T=MB) | [Fiji](https://wowsdb.com/en/database/ships/fiji-3dcce397c3) VII · 1941 | [History](https://www.navypedia.org/ships/uk/brit_cr_fiji.htm) |
| Britain | DD | [J class](https://shiptool.st/?S=BD107&T=MB) | [Jervis](https://wowsdb.com/en/database/ships/jervis-62e81f5566) VII · 1940 | [History](https://www.navypedia.org/ships/uk/brit_dd_j_k_n.htm) |
| Britain | DD | [Tribal](https://shiptool.st/?S=BD517&T=MB) | [Cossack](https://wowsdb.com/en/database/ships/cossack-091f7bb30f) VIII · 1940 | [History](https://navypedia.org/ships/uk/brit_dd_tribal.htm) |
| United States | BB | [Iowa](https://shiptool.st/?S=AB509&T=MB) | [Missouri](https://wowsdb.com/en/database/ships/missouri-371cc76a4e) IX · 1945<br>[Iowa](https://wowsdb.com/en/database/ships/iowa-7b25896ec6) IX · 1944<br>[New Jersey](https://wowsdb.com/en/database/ships/new-jersey-9e696626db) X · 1944<br>[Wisconsin](https://wowsdb.com/en/database/ships/wisconsin-158ae3f06e) X · 1945 | [History](https://www.navypedia.org/ships/usa/us_bb_iowa.htm) |
| United States | BB | [North Carolina](https://shiptool.st/?S=AB12&T=MB) | [North Carolina](https://wowsdb.com/en/database/ships/north-carolina-582491ac1c) VIII · 1944 | [History](https://www.navypedia.org/ships/usa/us_bb_ncarolina.htm) |
| United States | BB | [Pennsylvania](https://shiptool.st/?S=AB506&T=MB) | [Arizona](https://wowsdb.com/en/database/ships/arizona-f5a65e54bf) VI · 1941 | [History](https://navypedia.org/ships/usa/us_bb_pennsylvania.htm) |
| United States | BB | [South Dakota](https://shiptool.st/?S=AB518&T=MB) | [Massachusetts](https://wowsdb.com/en/database/ships/massachusetts-2d5063ad21) VIII · 1944<br>[Alabama](https://wowsdb.com/en/database/ships/alabama-e7f394436d) VIII · 1944<br>[Indiana](https://wowsdb.com/en/database/ships/indiana-25630caf64) IX · 1944 | [History](https://www.navypedia.org/ships/usa/us_bb_sdakota.htm) |
| United States | CA | [Baltimore](https://shiptool.st/?S=AC108&T=MB) | [Baltimore](https://wowsdb.com/en/database/ships/baltimore-9efbdbd545) VIII · 1944 | [History](https://www.navypedia.org/ships/usa/us_cr_baltimore.htm) |
| United States | CL | [Cleveland](https://shiptool.st/?S=AC208&T=MB) | [Cleveland](https://wowsdb.com/en/database/ships/cleveland-cdf9ad0748) VIII · 1944 | [History](https://navypedia.org/ships/usa/us_cr_cleveland.htm) |
| United States | DD | [Allen M. Sumner](https://shiptool.st/?S=AD710&T=MB) | [Laffey](https://wowsdb.com/en/database/ships/laffey-45a612d45b) X · 1945 | [History](https://www.history.navy.mil/research/histories/ship-histories/danfs/l/laffey-ii.html) |
| United States | DD | [Fletcher](https://shiptool.st/?S=AD21&T=MB) | [Fletcher](https://wowsdb.com/en/database/ships/fletcher-42c6732f51) IX · 1943<br>[Kidd](https://wowsdb.com/en/database/ships/kidd-33bb1d32d5) VIII · 1945<br>[Johnston](https://wowsdb.com/en/database/ships/johnston-24b25bb62f) IX · 1944<br>[Black](https://wowsdb.com/en/database/ships/black-35e2b9e8d8) IX · 1944 | [History](https://navypedia.org/ships/usa/us_dd_fletcher.htm) · [Black](https://www.history.navy.mil/research/histories/ship-histories/danfs/b/black-i.html) |
| United States | DD | [Gearing](https://shiptool.st/?S=AD13&T=MB) | [Gearing](https://wowsdb.com/en/database/ships/gearing-9b84813cdd) X · 1945 | [History](https://www.history.navy.mil/research/histories/ship-histories/danfs/g/gearing.html) |
| United States | DD | [Somers](https://shiptool.st/?S=AD510&T=MB) | [Somers](https://wowsdb.com/en/database/ships/somers-6db3425f77) X · 1941 | [History](https://www.navsource.net/archives/05/381.htm) |
| Japan | BB | [Kongō](https://shiptool.st/?S=JB7&T=MB) | [Kongō](https://wowsdb.com/en/database/ships/kongo-e7b67b2b86) V · 1944<br>[ARP Haruna](https://wowsdb.com/en/database/ships/arp-haruna-6e3b80ce9c) V · 1943<br>[ARP Hiei](https://wowsdb.com/en/database/ships/arp-hiei-719ed5045a) V · 1942<br>[ARP Kirishima](https://wowsdb.com/en/database/ships/arp-kirishima-44e9c41a63) V · 1942 | [History](https://navypedia.org/ships/japan/jap_bb_kongo.htm) · [Kirishima](https://www.combinedfleet.com/Kirishima.htm) |
| Japan | BB | [Nagato](https://shiptool.st/?S=JB10&T=MB) | [Nagato](https://wowsdb.com/en/database/ships/nagato-673cad535c) VII · 1944<br>[Mutsu](https://wowsdb.com/en/database/ships/mutsu-f43f91e313) VI · 1942 | [History](https://www.navypedia.org/ships/japan/jap_bb_nagato.htm) |
| Japan | BB | [Yamato](https://shiptool.st/?S=JB18&T=MB) | [Yamato](https://wowsdb.com/en/database/ships/yamato-cb9f8f195c) X · 1945<br>[Musashi](https://wowsdb.com/en/database/ships/musashi-de61d3cc87) IX · 1942 | [History](https://www.navypedia.org/ships/japan/jap_bb_yamato.htm) |
| Japan | CA | [Myōkō](https://shiptool.st/?S=JC8&T=MB) | [Myōkō](https://wowsdb.com/en/database/ships/myoko-45ea765a6e) VII · 1944<br>[ARP Ashigara](https://wowsdb.com/en/database/ships/arp-ashigara-8ef4ca1c43) VII · 1944<br>[ARP Haguro](https://wowsdb.com/en/database/ships/arp-haguro-fd2c2b5344) VII · 1944<br>[ARP Nachi](https://wowsdb.com/en/database/ships/arp-nachi-a77436597f) VII · 1942 | [History](https://www.navypedia.org/ships/japan/jap_cr_nachi.htm) |
| Japan | CA | [Takao](https://shiptool.st/?S=JC38&T=MB) | [Atago](https://wowsdb.com/en/database/ships/atago-379cd2c0e7) VIII · 1944<br>[ARP Takao](https://wowsdb.com/en/database/ships/arp-takao-ec18aaacd7) VIII · 1942<br>[Maya](https://wowsdb.com/en/database/ships/maya-16b5bbc994) VII · 1944 | [History](https://www.navypedia.org/ships/japan/jap_cr_takao.htm) |
| Japan | CL | [Kuma](https://shiptool.st/?S=JC610&T=MB) | [Kitakami](https://wowsdb.com/en/database/ships/kitakami-ad1bd34edd) X · 1941 | [History](https://www.navypedia.org/ships/japan/jap_cr_kuma.htm) |
| Japan | DD | [Akizuki](https://shiptool.st/?S=JD108&T=MB) | [Fuyutsuki](https://wowsdb.com/en/database/ships/fuyutsuki-7d5fd2bc47) X · 1945<br>[Akizuki](https://wowsdb.com/en/database/ships/akizuki-a61cd086b9) VIII · 1944 | [History](https://navypedia.org/ships/japan/jap_dd_akitsuki.htm) |
| Japan | DD | [Kagerō](https://shiptool.st/?S=JD208&T=MB) | [Kagerō](https://wowsdb.com/en/database/ships/kagero-f1b23ed127) VIII · 1942<br>[AL Yukikaze](https://wowsdb.com/en/database/ships/al-yukikaze-170f2b88db) VIII · 1942 | [History](https://www.navypedia.org/ships/japan/jap_dd_kagero.htm) |
| Japan | DD | [Shimakaze](https://shiptool.st/?S=JD12&T=MB) | [Shimakaze](https://wowsdb.com/en/database/ships/shimakaze-4c7e1a500b) X · 1944 | [History](https://www.navypedia.org/ships/japan/jap_dd_shimakaze.htm) |
| Japan | DD | [Yūgumo](https://shiptool.st/?S=JD209&T=MB) | [Yūgumo](https://wowsdb.com/en/database/ships/yugumo-0cb5dfbd4e) IX · 1943 | [History](https://www.navypedia.org/ships/japan/jap_dd_yugumo.htm) |
| France | BB | [Bretagne](https://shiptool.st/?S=FB105&T=MB) | [Bretagne](https://wowsdb.com/en/database/ships/bretagne-b5ae06a957) V · 1940 | [History](https://navypedia.org/ships/france/fr_bb_bretagne.htm) |
| France | BB | [Dunkerque](https://shiptool.st/?S=FB506&T=MB) | [Dunkerque](https://wowsdb.com/en/database/ships/dunkerque-663cbd27df) VI · 1940<br>[Strasbourg](https://wowsdb.com/en/database/ships/strasbourg-8448315130) VII · 1940 | [History](https://navypedia.org/ships/france/fr_bb_dunkerque.htm) |
| France | BB | [Richelieu](https://shiptool.st/?S=FB108&T=MB) | [Richelieu](https://wowsdb.com/en/database/ships/richelieu-05cc808309) VIII · 1944 | [History](https://navypedia.org/ships/france/fr_bb_richelieu.htm) |
| France | CA | [Algérie](https://shiptool.st/?S=FC107&T=MB) | [Algérie](https://wowsdb.com/en/database/ships/algerie-3e0156242a) VII · 1940 | [History](https://navypedia.org/ships/france/fr_cr_algerie.htm) |
| France | DD | [Le Fantasque](https://shiptool.st/?S=FD108&T=MB) | [Le Fantasque](https://wowsdb.com/en/database/ships/le-fantasque-d043387a8a) VIII · 1940<br>[Le Terrible](https://wowsdb.com/en/database/ships/le-terrible-b36d87e212) VIII · 1940 | [History](https://navypedia.org/ships/france/fr_dd_le_fantasque.htm) |
| Italy | BB | [Conte di Cavour](https://shiptool.st/?S=IB505&T=MB) | [Giulio Cesare](https://wowsdb.com/en/database/ships/giulio-cesare-57b3d95db0) V · 1940 | [History](https://www.navypedia.org/ships/italy/it_bb_giulio_cesare.htm) |
| Italy | BB | [Littorio](https://shiptool.st/?S=IB108&T=MB) | [Vittorio Veneto](https://wowsdb.com/en/database/ships/vittorio-veneto-df35f1c007) VIII · 1941<br>[Roma](https://wowsdb.com/en/database/ships/roma-0138b2c172) VIII · 1943<br>[AL Littorio](https://wowsdb.com/en/database/ships/al-littorio-c712dfe839) VIII · 1941 | [History](https://www.navypedia.org/ships/italy/it_bb_vittorio_veneto.htm) |
| Italy | CA | [Zara](https://shiptool.st/?S=IC107&T=MB) | [Zara](https://wowsdb.com/en/database/ships/zara-185a0ea68a) VII · 1941<br>[Gorizia](https://wowsdb.com/en/database/ships/gorizia-b3d5f6ad83) VII · 1942 | [History](https://www.navypedia.org/ships/italy/it_cr_Zara.htm) |
| Italy | DD | [Capitani Romani](https://shiptool.st/?S=ID110&T=MB) | [Attilio Regolo](https://wowsdb.com/en/database/ships/attilio-regolo-e925dd76cb) X · 1942 | [History](https://www.navypedia.org/ships/italy/it_cr_regolo.htm) |
| Italy | DD | [Soldati](https://shiptool.st/?S=ID106&T=MB) | [Aviere](https://wowsdb.com/en/database/ships/aviere-65bb99e592) VI · 1942 | [History](https://www.navypedia.org/ships/italy/it_dd_soldati.htm) |
| Soviet Union | BB | [Gangut](https://shiptool.st/?S=RB505&T=MB) | [Oktyabrskaya Revolutsiya](https://wowsdb.com/en/database/ships/oktyabrskaya-revolutsiya-fd78e7bbcc) V · 1941 | [History](https://navypedia.org/ships/russia/ru_bb_sevastopol.htm) |
| Soviet Union | CL | [Kirov](https://shiptool.st/?S=RC525&T=MB) | [Kirov](https://wowsdb.com/en/database/ships/kirov-35907b4bea) V · 1941<br>[Molotov](https://wowsdb.com/en/database/ships/molotov-ef1b19c781) VI · 1942 | [History](https://www.navypedia.org/ships/russia/ru_cr_kirov.htm) |
| Soviet Union | DD | [Project 7](https://shiptool.st/?S=RD206&T=MB) | [Gnevny](https://wowsdb.com/en/database/ships/gnevny-c03fa1ac24) VI · 1941<br>[Gremyashchy](https://wowsdb.com/en/database/ships/gremyashchy-ec4af86270) V · 1942 | [History](https://www.navypedia.org/ships/russia/ru_dd_gnevnyy.htm) |
| Netherlands | CL | [De Ruyter](https://shiptool.st/?S=HC104&T=MB) | [De Ruyter](https://wowsdb.com/en/database/ships/de-ruyter-6229c6b572) IV · 1942 | [History](https://english.cultureelerfgoed.nl/site/binaries/site-content/collections/documents/2017/01/01/report-of-the-dutch-shipwrecks-in-the-java-sea/Verification_of_the_location_and%2B_ondition_of_the_Dutch_Shipwrecks_in_the_Java_Sea.pdf#page=48) |
| Netherlands | DD | [Tromp](https://shiptool.st/?S=HD610&T=MB) | [Tromp](https://wowsdb.com/en/database/ships/tromp-677929002a) X · 1942 | [History](https://navypedia.org/ships/netherlands/nl_cr_tromp.htm) |
| Canada | CL | [Uganda](https://shiptool.st/?S=UC17&T=MB) | [Uganda](https://wowsdb.com/en/database/ships/uganda-d1790c59ba) VII · 1945 | [History](https://www.navypedia.org/ships/canada/can_cr_uganda.htm) |
| Canada | DD | [Canadian Tribal](https://shiptool.st/?S=UD507&T=MB) | [Haida](https://wowsdb.com/en/database/ships/haida-2d673070f8) VII · 1944<br>[Huron](https://wowsdb.com/en/database/ships/huron-942e8156ef) VII · 1944 | [History](https://navypedia.org/ships/canada/can_dd_iroquois.htm) |
| Australia | CL | [Perth](https://shiptool.st/?S=UC506&T=MB) | [Perth](https://wowsdb.com/en/database/ships/perth-fdd0028346) VI · 1942<br>[Hobart](https://wowsdb.com/en/database/ships/hobart-87760ae1b9) VI · 1943 | [History](https://www.navypedia.org/ships/australia/aus_cr_sydney.htm) |
| New Zealand | CL | [Fiji](https://shiptool.st/?S=BC107&T=MB) | [Gambia](https://wowsdb.com/en/database/ships/gambia-2369264a15) VII · 1944 | [History](https://www.navypedia.org/ships/uk/brit_cr_fiji.htm) · [Gambia](https://navymuseum.co.nz/explore/by-collections/ships/gambia/) |
| New Zealand | CL | [Leander](https://shiptool.st/?S=BC106&T=MB) | [Leander](https://wowsdb.com/en/database/ships/leander-1e09735e54) VI · 1943 | [History](https://navypedia.org/ships/new_zealand/nz_cr_achilles.htm) · [Leander](https://navymuseum.co.nz/explore/by-collections/ships/leander/) |
| Poland | DD | [Grom](https://shiptool.st/?S=WD207&T=MB) | [Grom](https://wowsdb.com/en/database/ships/grom-aaeb3c935a) VII · 1940<br>[Błyskawica](https://wowsdb.com/en/database/ships/b-yskawica-047e134180) VII · 1939 | [History](https://www.navypedia.org/ships/poland/pl_dd_grom.htm) |
| Austria-Hungary | BB | [Tegetthoff](https://shiptool.st/?S=WB504&T=MB) | [Viribus Unitis](https://wowsdb.com/en/database/ships/viribus-unitis-399ca26497) V · 1915 | [History](https://navypedia.org/ships/austrohungary/ah_bb_viribus_unitis.htm) |
