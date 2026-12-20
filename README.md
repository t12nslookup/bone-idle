# Bone Idle

A small, source-available idle digging game made with Godot 4.4. Search Earth and, eventually, the Moon, Mars, Mercury, Venus, Bear Planet and Dinosaur Planet; hire and assign searchers; discover and sell finds; upgrade your operation; and sell the company to invest in permanent shares.

## Run

1. Install [Godot 4.4 or newer](https://godotengine.org/download/) (the standard edition).
2. Open `project.godot` in Godot and press **F5**. Alternatively, run `godot --path .`.
3. Alex is already searching the utilities waste pile. Finds are stored until sold: use **Sites** to sell them, or hire a Seller from the reputation store. Use **Crew** to hire from the agency and assign people, and **Sites** to purchase unlocked sites. Swipe the tab bar horizontally if some tabs are off screen.

This project contains editable source and original placeholder pixel art; there are no external assets or runtime dependencies.

## How it works

- Each hired searcher has base and effective find chance, rare-find chance and search speed, shown on the Crew tab. Unassigned and investigating staff still draw salary. Off-world assignments pay 2x to 7x base salary depending on the destination, including when a site is exhausted or under investigation. If the company cannot pay a worker for a second, that worker does not work during that second. Search speed approaches a minimum of 0.5 seconds per search, with at most two searches per worker per second. Tool and share speed bonuses have diminishing returns.
- Each owned site has a finite number of searches. The initial waste pile is free, but purchasing a replacement has a price. Space prices start at twice their listed values. Base prices scale by the square root of one plus the number of companies sold; the purchase price increases by a further 5% of that base per previous purchase of the same site, across companies. Purchases before this feature cannot be reconstructed and do not count. Resale value is 25% of the current base price, scaled by the proportion of searches remaining. A working property manager reduces purchase prices by 10% and increases resale values by 10%. The first time each site type is exhausted, it awards a cash bonus of $100 plus 25% of its current base price; this bonus is awarded only once across all companies and does not count as find sales. Sell and repurchase an exhausted site to start a fresh dig. Later sites unlock when the company's cumulative find sales reach the displayed threshold.
- Buy a named shuttle on the Vehicles tab with company cash for each off-world destination where you want to buy a site. Bear Planet also requires the permanent interplanetary drive, and Dinosaur Planet the permanent time-dilation crystal, both purchased with reputation. Shuttles reset when the company is sold; existing saves receive free shuttles for destinations with owned sites.
- Earth sites yield bones and fossils. Space sites have location-specific weighted pools, including toys and books on Bear Planet and advanced machinery on the living Dinosaur Planet, home to T. rex, Triceratops, Iguanodon and other dinosaurs. Common and rare finds use the searcher's respective chances. Dinosaur Planet has ordinary animal bones, rare sellable human remains and separate remains of its intelligent inhabitants; dinosaur police investigations identify the species.
- Human remains on Earth and intelligent dinosaur remains on Dinosaur Planet stop that site for a 45-second police investigation, which determines whether the remains are modern or historic. Investigated remains are not sold. The site cannot be sold during the investigation. Other sites continue. A working Scheduler can move crew to other sites and reconsider the investigated site after it reopens.
- Finds are held in storage until sold, manually or by the Seller. Stored finds retain their value at discovery. Upgrades and shares affect subsequent discoveries. A non-blocking confirmation appears for each newly discovered type, and the Finds tab shows discovered items and their base values and bonuses. Discoveries persist across companies.
- Each site has its own exceptionally rare mythical find: after a successful non-human search, its base chance is one in 500,000, with a small experience-and-potential bonus. Each can be found once per company, even if a site is repurchased. Selling a company makes them available again, but the encyclopedia remembers discoveries. Searchers' starting ability and growth also increase find values, preserving differences even at the chance caps.
- Selling the company grants reputation based on the square root of that company's find sales. Company progress resets, but reputation, shares, discoveries and claimed first-completion bonuses remain. Buy or sell 1%, 10% or the maximum affordable/owned shares at time-varying reputation prices. The percentage buttons have minimum quantities of one and five respectively; selling percentages use the remaining holdings. Bone Exchange and Orbital Logistics increase find sale values linearly by 5% and 15% per share respectively. Swift Shovels shares increase speed-upgrade strength by `0.05 * log2(1 + shares)`, approaching the 0.5-second search limit. This changes existing speed-share benefits. Smiley Exchange is purely tradeable; Lunchbox Collective shortens both crew and office lunches with diminishing returns towards five seconds. The analyst compares successive reviews and shows the total known purchase cost, current sale value and estimated profit or loss using weighted-average purchase cost; the analyst never trades or predicts future prices. Older shares have unknown purchase prices, so their profit or loss cannot be calculated. For accounting, those older shares are treated as sold first; subsequently purchased shares retain their known average cost.
- The bulk upgrade licence costs 10 reputation and permanently unlocks buying the cheapest affordable upgrade repeatedly. Existing saves keep their previously free buy-all ability.
- Upgrade prices continue to grow beyond 64-bit integer limits. A price beyond the supported floating-point range is unavailable. Previously inflated upgrade levels are preserved because the intended levels cannot be reconstructed; selling the company resets them normally.
- Rejuvenation Remedies shares extend retirement ages for all crew, candidates and office staff towards age 80. The fraction of the gap closed is `ln(1 + shares) / ln(100000001 + shares)`; for someone retiring at 65, 50 shares raise that to about 68.2 and 20 million shares to about 78.6. This replaces the old curve for existing holdings, so staff already beyond their new retirement age may retire. The benefit follows current holdings, including across company sales. Selling shares lowers retirement ages immediately; anyone already past their new retirement age retires at once.
- Offline time simulates the full elapsed time using the device clock. A loading screen shows catch-up progress; partially simulated time is not saved if the game closes before catch-up completes. Salaries are paid from available cash, investigations resolve, and searches stop at each site's limit. Finds are held for sale unless the Seller has the separate offline-work licence. The property manager also requires an offline-work licence. A welcome-back notice reports searches, finds, payroll and completion bonuses. Busy companies and long absences can still take time to simulate.
- People are individuals with a name, age, retirement age and growth potential. They age one year per half-hour of paid work, improve with experience (including on the job), and retire with a certificate of service shown on your next visit (also after offline retirements). Staff capacity starts at 5. An employed Trainer allows assigning someone to training without searching; while both are working, the trainee gains 3.2 times ordinary paid experience, with each trainer speed upgrade adding 0.2x. During either person's lunch, the trainee gains ordinary paid experience. When the Trainer retires, trainees become unassigned. With the Scheduler and an employed Trainer, optional training rotation assigns a person to training when this leaves at least one open site staffable.
- After at least one year of experience, crew can earn ranks above their starting agency rank as soon as their individual find chance, rare-find chance and speed reach 80% of the next rank's standard agency skill score; company upgrades and shares do not count. Each earned rank adds a compounded 10% salary increase on top of existing skill raises, and the rank appears on their retirement certificate. Existing workers' experience counts immediately; their saved starting rank and skills do not change.
- For example, a standard-quality rookie hired at 25 and retiring at 65 with the lowest Promising growth can reach Astro-excavator near retirement with continuous training and an unupgraded trainer, even with offset lunch breaks. A lowest-Exceptional rookie can reach at least Palaeontologist without training. Starting quality, potential and available paid years affect individual outcomes; a shorter career may not reach the top.
- Searchers take a 60-second paid lunch break after every four minutes of searching. Canteen levels, office lunch levels and Lunchbox Collective shares shorten the relevant breaks to `5 + 55 / (1 + log35(1 + shares) + ln(1 + levels))` seconds, approaching five seconds without a hard plateau. Breaks still end on whole simulation ticks. The Better sieves, Specialist training and Power tools upgrades raise searcher pay by 5% per level. Find and rare-find upgrades have diminishing returns: for each worker, they approach 75% of the gap between their base chance and the overall 95% or 90% limit. More skilled workers therefore retain higher chances even with extreme upgrades.
- Pay rises with skill: each whole year of experience gives an annual raise based on the person's improved find chance and speed, on top of the upgrade increases. The HR tab's salary negotiation (cash, up to level 5) shrinks the total raise by 15% per level. Every ten paid minutes, a person who found at least 14x their pay earns an automatic bonus (two minutes of salary, paid from cash if available) and a five-minute performance boost to find-chance and speed-upgrade strength, subject to the same diminishing returns and limits.
- Each site has a minimum and maximum crew; a site below its minimum does not search.
- The reputation store (Company tab) employs office staff, who are paid every working second, including while idle, after the crew; unpaid staff don't work. They work on an interval and take lunch breaks. The **Seller** (25 reputation, $0.10/s) sells stored finds, the **HR manager** (10 reputation, $0.20/s) brings candidates, the **Scheduler** (25 reputation, $0.20/s) assigns workers, the **Property manager** (25 reputation, $0.20/s) improves property prices, the **Stock market analyst** (20 reputation, $0.10/s) reviews prices, and the **Trainer** (20 reputation, $0.20/s) improves training. Office staff start aged 20-48 and retire aged 60-70, like HR candidates; they age at the same rate as crew while paid and receive a differently coloured certificate. Recruit a replacement in the Office for 20% of the original reputation cost, keeping the licence and upgrades. Work-speed and lunch upgrades cost reputation and raise wages; these upgrades reset when the company is sold.
- The separate property automation licence (20 reputation) lets a working property manager sell exhausted sites after investigations and repurchase them when affordable; selling unassigns their crew. Existing property-manager owners receive this licence when migrating. The property development licence (20 reputation) also allows buying unlocked, affordable new sites. Automatic recruitment (20 reputation) lets working HR hire the best affordable candidate when there is capacity and open digs need more crew, and assign that hire to an open dig. Crew in training do not fill dig vacancies. Advanced recruitment (20 reputation) allows HR to replace a non-training worker only when a candidate's skill score is at least 50% higher and the hire leaves at least half the available cash. New licences start locked; each purchased automation can be switched on or off in the Office.
- Automated hires, staff replacements and site purchases show a plan and wait 60 paid working seconds before acting; this gives the player time to intervene. The countdown pauses while the responsible employee is at lunch, unpaid or unavailable offline. Plans are saved, rechecked before action, and cancelled if no longer valid or if their automation is switched off. Scheduler moves and automatic site sales have no additional warning delay. Offline automated actions are included in the welcome-back report. Manual HR candidate refresh starts at $100, multiplies by five with each purchase and falls one step every ten minutes, including offline. Aptitude testing, salary negotiation, office expansion and candidate hires also cost cash.
- Seller and property manager offline-work licences cost 20 reputation each and persist across companies; without them those staff do not work or receive wages while away. Other office roles continue to work offline. All store purchases persist across companies. Without a Seller, use "Sell stored finds" on Sites.
- If cash is below $1 and there are no finds to sell, the Sites tab offers busking for a random $150-$300. This is emergency cash, not find sales, and does not increase prestige earnings. Achievements are not yet implemented.
- Saves are local to the device/browser, automatic every 10 seconds and on actions or app pause. Browser storage can be cleared or evicted. An unreadable save is reported and not overwritten. There is no cloud save.
- Settings offers local JSON backup export and restore on native builds. Choose a separate file and keep it outside the app's private storage if you want it to survive uninstalling or changing devices. Restoring replaces the current game after confirmation, validates and migrates older supported saves, and resumes from the restored state without simulating the time since the backup. A valid backup can also recover an unreadable active save. When saving is blocked by an unreadable save, Settings can instead save the current session after confirmation, preserving a copy of the old file in the app's local data directory. Web backup import/export is not yet supported.
- Settings also selects full, abbreviated (K, M, B, T, Q), or scientific display for large numbers. B means 1,000 million. This affects presentation only and survives selling the company.
- Settings can preview optional, entirely offline fake advertisements, including horoscopes, cheese jobs and Dino Daycare. After 3-5 seconds, a close button appears; the cheese job ads put their "Apply now" button above the ad, and the other buttons appear in random locations. All pretend shop and application buttons only close the ad. These previews grant no rewards. There are no real ads, ad tracking, purchases, applications, or automatic ads.
- Credits appear in Settings: Bone Idle is brought to you by Mr LIMS Limited, with Jon Adams (Uncle) as chief programmer.
- A first-launch tutorial introduces Alex, wages, lunches and the tabs. Replay it from Settings; existing saves do not have it forced on them.
- The Mini-games tab previews mining and drilling, a dumper-truck jump and an asteroid shooter. These are ideas only; games, tickets and unlocks are not implemented.
- Saves are version 15; older saves are upgraded on load (hired staff become people, crews over a site's maximum are trimmed, and saves that had automatic sales on receive a free Seller). Existing office staff keep their ages and retirement ages; their service is measured from the old starting age of 35. Existing inventory, historical space-site bone finds and any investigation already in progress are retained; only new discoveries use the new location-specific pools. Dinosaur species are recorded for new investigations; older reports have an unknown species. The encyclopedia is initialized from finds still recorded at owned or previously sold sites and inventory; discoveries no longer present in older saves cannot be reconstructed. Completion bonuses start unclaimed for older saves.

All game content and balance values live in `scripts/game_data.gd`; simulation and save logic are in `scripts/game.gd`. The UI is built in `scripts/main.gd`.

## Export

On this machine, the isolated Godot 4.4.1 Android toolchain is installed in `~/.local/share/bone-idle-android`. Build a signed debug APK with:

```sh
./scripts/build_android.sh
```

The output is `build/bone-idle-debug.apk`, for ARM 32-bit, ARM 64-bit and x86-64 Android devices (Android 5.0 or later). To install on a device with USB debugging enabled and authorized:

```sh
~/.local/share/bone-idle-android/sdk/platform-tools/adb devices
~/.local/share/bone-idle-android/sdk/platform-tools/adb install -r build/bone-idle-debug.apk
```

The build script uses this toolchain's isolated Godot settings and debug key; it does not change the usual Godot editor settings. `BONE_IDLE_ANDROID_TOOLCHAIN` can point it at another similarly configured installation. Keep the debug keystore if you want to update existing debug installs without uninstalling them.

For another machine or normal Godot editor export, install export templates matching your Godot version, OpenJDK 17 and the Android SDK packages listed in the [Godot 4.4 Android export guide](https://docs.godotengine.org/en/4.4/tutorials/export/exporting_for_android.html); set the Java SDK and Android SDK paths in Godot's Editor Settings, along with a debug keystore. In **Project > Export**, select Android and export with **Export With Debug** enabled. The preset's package ID is provisional; choose a unique, permanent ID before distribution. Debug and release signing keys differ, so changing keys can require uninstalling the old app and losing its local save: export a backup first. This debug APK is not a Play Store release.

The APK has been built and its signature verified, but has not yet been installed or tested on a device; in particular, the Android system backup picker still needs testing.

### iPhone

The iOS preset prepares an Xcode project, not an installable iPhone app. On a Mac, install Godot 4.4 or newer, its matching export templates, and Xcode. In **Project > Export > iOS**, enter your Apple **App Store Team ID** and a unique bundle identifier, then export into an empty folder. Open the generated Xcode project, configure signing with your Apple account and a suitable provisioning profile, and build to the connected iPhone or distribute through Apple's supported channels. See [Godot's iOS export guide](https://docs.godotengine.org/en/4.4/tutorials/export/exporting_for_ios.html). The preset's identifier is provisional. No signed iOS build or device test is available from this Linux environment.

### Web and itch.io

Install Godot 4.4 or newer, the matching Godot export templates (including Web), and `zip`, then run:

```sh
./scripts/build_web.sh
```

Upload `build/bone-idle-web.zip` to an itch.io project with **Kind of project: HTML**. The ZIP contains `index.html` at its root and all the files it needs. In the embed settings, select **Mobile Friendly** after testing it on a phone; itch.io launches mobile games in fullscreen. Share the published project URL. To test locally, unzip into a folder and serve it over HTTP (for example `python3 -m http.server` in that folder); do not open `index.html` directly as a file.

The script uses `godot` on `PATH`, or the isolated Android toolchain's Godot and templates if `godot` is unavailable. Set `BONE_IDLE_GODOT` to use another executable; it uses the usual Godot settings and template location. The preset uses Godot's single-threaded Web export for better Safari and itch.io compatibility, with both desktop and mobile texture formats. It does not need cross-origin isolation headers. A recent browser supporting WebAssembly and WebGL 2 is required; iPhone Safari can work but should be tested on the actual device, as WebGL and performance vary.

Web saves use browser storage, not the Android or iOS save; there is no cloud sync or Web backup export/import. Storage can be blocked or cleared, particularly in private browsing or embedded pages. Background tabs may pause; on reopening, the game simulates elapsed time from the last save. See [Godot's Web export guide](https://docs.godotengine.org/en/4.4/tutorials/export/exporting_for_web.html) and [itch.io's HTML5 upload guide](https://itch.io/docs/creators/html5).

This repository does not include signing keys, export templates, store listings or platform-specific build artifacts.

## Tests

From the project directory, with Godot 4.4 or newer available as `godot`, run:

```sh
godot --headless --path . --script res://tests/game_test.gd
```

On this machine, if `godot` is not on your PATH, the Godot 4.4.1 copy downloaded for this session can be used directly:

```sh
"$HOME/.copilot/session-state/5d7eaaa4-fbb6-4f60-84f2-79c06ea0e7b3/files/godot/Godot_v4.4.1-stable_linux.x86_64" --headless --path . --script res://tests/game_test.gd
```

This copy is in temporary session storage and may eventually be removed. For a permanent setup, install Godot 4 and use its executable path or add it to your PATH. The `godot3` package is not compatible with this project.

The tests use an isolated in-memory game and do not modify the player's save.
The UI and save integration test writes and replaces saves. It requires `BONE_IDLE_UI_TEST=1` and an absolute `XDG_DATA_HOME`, and refuses to run if a save already exists there. Always use a new temporary data directory:

```sh
BONE_IDLE_UI_TEST=1 XDG_DATA_HOME="$(mktemp -d)" godot --headless --path . --script res://tests/ui_test.gd
```
