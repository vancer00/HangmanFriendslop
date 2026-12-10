# Hangman: Friendslop Dungeon

A native Windows desktop first-person 3D "friendslop" Hangman game built in **Godot 4.4.1**.

## How to Play
- **Launch:** Double-click `build/HangmanFriendslop.exe` or `PlayHangman.bat`!
- **Mouse Look:** Look around your circular dungeon table (`±115°` yaw so you can see all 3 rival seats and up at the dangling ragdoll). Hold **Right-Click** to zoom/inspect.
- **Guessing Letters:** Click any 3D key on your tabletop QWERTY board **or** type `A–Z` directly on your keyboard.
- **Cold Gamble:** Before any letter has been guessed in the round, click the glowing brass **Cold Gamble Lever** (or press `G`) to type a whole-word guess (`+2` limbs if wrong).
- **10-Second Word Solve:** After any correct letter guess, type `A–Z` and `Space` directly (`Enter` to submit, `Tab` or click `PASS` to skip safely).
- **Abilities & Throwables:**
  - Click any **Ability Item** on your left tray to activate it (including ringing **Brass Bell** during an AI's turn!).
  - Click any **Throwable** on your right rack (or your unlimited **Squeaky Hammer**) to grab it, aim at a rival or the hanging stickperson ragdoll, and **Left-Click** to throw (`Right-Click` to put back).
- **Pause:** Press `Esc`.

## Game Modes
- **Standard Elimination:** Choose `1–3` AI opponents (drawn randomly from 5 distinct personalities) and `1–5` starting lives.
- **Endless Mode:** Starts with 3 lives (no max cap), escalates from 1 AI up to 3 AIs as you survive waves, awards `+1` life on every 10-correct-guess streak, and carries over unused ability items across rounds.
- **Black Market Store:** Spend Rope Coins to unlock 5 new Throwables and 6 new Ability Items into the Shared Table Pool.
