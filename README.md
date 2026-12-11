# Hangman: Friendslop Dungeon

A native Windows & macOS desktop first-person 3D "friendslop" Hangman game built in **Godot 4.4.1**.

## How to Play
- **Launch (Windows):** Double-click `build/HangmanFriendslop.exe` or `PlayHangman.bat`!
- **Mouse Look:** Look around your circular dungeon table (`±115°` yaw so you can see all 3 rival seats and up at the dangling ragdoll). Hold **Right-Click** or **Shift** to zoom/inspect (trackpad-friendly).
- **Guessing Letters:** Click any 3D key on your tabletop QWERTY board **or** type `A–Z` directly on your keyboard.
- **Cold Gamble:** Before any letter has been guessed in the round, click the glowing brass **Cold Gamble Lever** (or press `G`) to type a whole-word guess (`+2` limbs if wrong). Press `Tab` or empty `Enter` to cancel.
- **10-Second Word Solve:** After any correct letter guess, type `A–Z` and `Space` directly (`Enter` to submit, `Tab` or empty `Enter` to pass safely).
- **Abilities & Throwables:**
  - Click any **Ability Item** on your left tray to activate it (including ringing **Brass Bell** during an AI's turn!).
  - Click any **Throwable** on your right rack (or your unlimited **Squeaky Hammer**) to grab it, aim at a rival or the hanging stickperson ragdoll, and **Left-Click** to throw (**Right-Click** or **Shift** to put back).
- **Pause:** Press `Esc`.

## Playing on macOS (Friend-Share Builds)
Because friend-share macOS builds (`HangmanFriendslop-macos.zip`) are unsigned rather than notarized through an Apple Developer storefront account, macOS Gatekeeper may show an "unidentified developer" or "damaged" warning on first launch:
1. Unzip `HangmanFriendslop-macos.zip` to extract `HangmanFriendslop.app`.
2. Open **Terminal** in the folder containing the app and clear the download quarantine flag once:
   ```bash
   xattr -cr HangmanFriendslop.app
   ```
3. Double-click `HangmanFriendslop.app` (or **Right-Click → Open**) to play.
4. On a MacBook trackpad, hold **Shift** to Zoom/Inspect and tap **Shift** to put back a held throwable instead of holding Right-Click.

## Game Modes
- **Standard Elimination:** Choose `1–3` AI opponents (drawn randomly from 5 distinct personalities) and `1–5` starting lives.
- **Endless Mode:** Starts with 3 lives (no max cap), escalates from 1 AI up to 3 AIs as you survive waves, awards `+1` life on every 10-correct-guess streak, and carries over unused ability items across rounds.
- **Black Market Store:** Spend Rope Coins to unlock 5 new Throwables and 6 new Ability Items into the Shared Table Pool.
- **Testing Sandbox (Opt-In QA Tools):** Enable **Developer / Testing Sandbox Tools** in Settings to unlock the **Testing Sandbox** launcher on the Main Menu (isolated ephemeral save with all items unlocked—never modifies your real save). Press **`F1`** in-game to open the right-docked Testing Drawer (Items/AI Attacks, Match State, and One-Click Scenarios) and **`F2`** to repeat your last action or scenario live in first-person.
