# Warmane DS

<p align="center">
  <a href="https://buymeacoffee.com/nichon"><img src="images/buymeacoffee-qr.png" width="200" alt="Buy Me a Coffee QR code (buymeacoffee.com/nichon)"></a>
  <br>
  If you like the app, please consider <a href="https://buymeacoffee.com/nichon">buying me a coffee</a>.
</p>

---

Warmane DS is an Android launcher for playing [Warmane](https://www.warmane.com) (World of Warcraft
3.3.5a) on the AYN Thor.

This is a fork of [WoW Mobile](https://github.com/marcocastignoli/wow-mobile), and uses the
touch screen controls of the [AYN Thor WoW Launcher](https://github.com/wyattabuntjer/AYN-Thor-WoW-Launcher).

**[Download here](https://github.com/nicho-n/warmane-ayn-thor/releases/latest/download/warmane-ayn-thor.apk)**

<p align="center">
  <img src="images/ayn-thor.jpg" width="500" alt="Warmane DS on the AYN Thor: the game on the top screen, the touch targeting page on the bottom screen">
</p>

## Features

- **Touch targeting:** a page on the bottom screen lists nearby units, your party, your
  raid (Raid Heal mode), battleground or arena players; tap one to target it. Each box shows
  important buffs and debuffs with timers (crowd control, immunities, your own DoTs, debuffs
  you can dispel, buffs you can purge). Mobs on screen are numbered 1., 2., 3. on their nameplate,
  and their box has a tab in that number's colour, so you can tell which box is which mob. Slide a finger on the boxes to use them as a trackpad,
  with Left click and Right click in the bottom corners. The Interface, Utility and Quests
  pages do the same; with it on, their buttons press when you lift your finger.
- **Quest Log:** a Quests page on the bottom screen lists your quests like Questie's tracker,
  in two columns. Tap a quest to read it and track or abandon it; tap a zone to fold it.
- **Touch screen controls:** button pages, a keyboard and a trackpad on the bottom screen,
  with the game on the top screen. The gear menu opens a **web browser** on the bottom screen
  (tap **◀ Pad** in the corner to get the pad back).
- **Opinionated console controls:** a remappable ConsolePort controller layout, plus **A** to
  play, enter the world and log in, and the **D-pad** to pick a character.
- **Enhanced Movement Mode** (off by default, turn it on under Settings > Movement): backpedalling
  rotates your character 180 degrees, and strafing enables free look. A movement setup that rivals
  the precision of a mouse.
- **Recommended addons** (optional, offered when you choose your game folder): Questie,
  Bagnon, Auctionator, Leatrix Plus, SexyMap, GearScoreLite, BattlegroundTargets,
  ShadowedUnitFrames raid frames, BarKeeper and SortAndMail, with recommended settings. WoW keeps
  action bars on the server, so moving things on a PC moves them on the Thor too; BarKeeper keeps
  each computer's own (install it on the PC as well). SortAndMail adds Open All to the mailbox,
  and on a PC (without ThorControls) the Bagnon sort button too.

## Default controller layout

Characters that don't have ConsolePort bindings yet start with this layout. Change it in
ConsolePort's binding menu; `/thor defaults` puts it back on the current character.

Buttons are named by the letters printed on the Thor (X top, A right, B bottom, Y left),
with the Thor's controller mode set to **Standard** (its default).

ABXY and the D-pad are action bar buttons; holding L2, R2 or both switches to another
set of action bar buttons. ThorControls adds an **Eat & Drink** macro that always uses the best
food and drink in your bags at once (it leaves Well Fed food for when you want the buff); it starts on D-pad right (if that button is empty) and can be
dragged anywhere like a spell. Other buttons:

| Button | Action |
|---|---|
| A / B / X / Y | Action bar |
| D-pad | Action bar |
| L1 | Target nearest enemy |
| R1 | Jump |
| L1 + R1 | Look behind you while held |
| Select | Target nearest friend |
| Select + L2 | World map |
| Start | Left click (places ground spells like Blizzard), then interact with the unit under the pointer |
| Start + L2 | Game menu |
| Start + R2 | Raid cursor |
| Start + L2 + R2 | Toggle auto-run |
| D-pad up + L2 | Camera zoom in |
| D-pad down + L2 | Camera zoom out |
| A + L2 + R2 | Open all bags |
| B + L2 + R2 | Utility ring |
| Left stick | Move. With "Moving backwards rotates character" on: pulled fully back, turn around and run (part way back walks backwards) |
| Right stick | Camera. While placing a ground spell, it moves the circle instead |
| R3 | Camera rotate mode: the right stick swings the camera around your character; R3 again puts it back behind you. With "Free camera rotation while strafing" on, it is also on while you strafe. With "Forward moves where the camera looks" on, holding the left stick straight forward ends it and you move where the camera looks |
| Back | Pointer mode: the right stick moves the pointer, L3 clicks |
| L3 | Friendly nameplates on/off (a click in pointer mode) |

## Requirements

- AYN Thor. Other Android devices may run it, but the bottom-screen features need the
  Thor's second screen.
- Your own World of Warcraft 3.3.5a (build 12340) client. No game files are included.

## Setup

1. Install the APK ([download](https://github.com/nicho-n/warmane-ayn-thor/releases/latest/download/warmane-ayn-thor.apk)), or build it (see below).
2. Open the app and pick the folder that contains `Wow.exe`. The app lists the addons it
   will install and, if you continue, first zips your `Interface/AddOns` folder into the
   game folder as `AddOns-backup-<date>.zip`.
3. Press **Play**.

A new game folder is set up for Warmane (`logon.warmane.com`) at 1920x1080. Realm,
resolution, account name and auto-login can be changed in **WoW Settings**. With the
account name set, the controller is set up before your first login.

## Addons

The app installs these. Only their own folders are replaced; other addons are left alone.

| Addon | Installed | What it does |
|---|---|---|
| `ThorControls` | Always | Sets up ConsolePort for the controller layout and the right-stick camera; Thor layout fixes (`/thor`). Stops the frame stalls on each cast (ConsolePort's action buttons each ran a native cooldown sweep every global cooldown) and keeps the cooldown numbers exact. |
| `WoWMobileLink` | Always | Sends unit info to the touch targeting page. |
| `WarriorReady` | Always | Warriors only, once turned on (it asks on each warrior's first login; `/wr on`, `/wr off`). Procs and abilities you have the rage for light up, with L2 / R2 actions shown beside their button; the same action bar in every stance; the current stance in the corner. |
| `WarriorSwing` | Always | Warriors: a swing timer where the cast bar is, in combat, with a blinking "NOT ATTACKING" warning while auto attack is off. On by default; `/swing off`, `/swing on`. |
| ConsolePortLK | Always | Controller UI. Replaces any other ConsolePort. |
| NotPlater | If missing | Nameplates. Required for touch targeting. |

`ThorControls`, `WoWMobileLink`, `WarriorReady` and `WarriorSwing` are updated on Play when the
app has a newer version.
Your ConsolePort bindings are kept.

## Building

```
./gradlew assembleRelease
```

Requires JDK 17, Android SDK (platform 34), NDK 24.0.8215888 and CMake 3.22.1.

## Credits

- [WoW Mobile](https://github.com/marcocastignoli/wow-mobile) by marcocastignoli: the app
  this is forked from.
- [AYN Thor WoW Launcher](https://github.com/wyattabuntjer/AYN-Thor-WoW-Launcher) by
  wyattabuntjer: the bottom-screen pad is ported from it.
- [WoW Imito](https://github.com/MrAnonymz/WoW-Imito) by MrAnonymz: original inspiration.
- [Winlator](https://github.com/brunodev85/winlator) by brunodev85: the Wine + Box64
  engine.
- [Box64](https://github.com/ptitSeb/box64) by ptitSeb and contributors.
- [ConsolePortLK](https://github.com/leoaviana/ConsolePortLK) by leoaviana: included.
- [NotPlater](https://github.com/RichSteini/NotPlater) by RichSteini: bundled (MIT).

## License

This fork is distributed under the GPL-3 (see `COPYING`): it contains the AYN Thor WoW
Launcher's GPL-3 code. Winlator and WoW Mobile are LGPL-2.1 (see `LICENSE`). Bundled
addons keep their own licenses. Box64 source details:
`app/src/main/assets/box64/BOX64-0.4.5-SOURCE.txt`.

World of Warcraft is a trademark of Blizzard Entertainment. This project is not
affiliated with Blizzard Entertainment, Warmane, or AYN.
