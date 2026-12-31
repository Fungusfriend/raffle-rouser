# Raffle-Rouser

> [!CAUTION]
> Work in progress: this mod has not been tested in game yet. Expect bugs.

Project Zomboid (Build 42.23 or newer) mod for roleplay servers. A player runs a raffle from a bowl of paper slips:
they sell tickets in character, and the server keeps the entries and draws the winners at random. Whoever holds the bowl
runs the raffle.

## What it adds

| Item | How to get it |
|---|---|
| Raffle Bowl | Craft it by hand from an empty bowl and a blank sheet of paper. Any item with the game's `base:bowl` tag works, except food: vanilla's `Base.Bowl` and `Base.ClayBowl`, and other mods' bowls that have the tag. Named after its raffle once one starts: "Raffle Bowl (Car)". |
| Raffle Winner | The server makes one at each draw: "Raffle Winner (Jane Doe)", with the raffle, ticket number, winner, and prize in the tooltip, so a renamed ticket still shows who won. |

A Raffle Bowl without a raffle can be turned back into the bowl it was made from (right-click it), with that bowl's name,
condition, and mod data. The paper is gone.

With Item Personalization 0.21.0 or newer, the Raffle Bowl shows the markings of both the bowl and the paper. The bowl you
get back has its own, as they are on the Raffle Bowl by then, and those made on the Raffle Bowl since. The paper's are gone
with the paper. A Raffle Bowl made before both mods could tell them apart (Raffle-Rouser 0.8.1) also gives back the paper's
markings, except scored ones, which a bowl can't have. With an older Item Personalization, the bowl gets them all.

Right-click a Raffle Bowl that you carry, also in a bag:

| Option | When | What it does |
|---|---|---|
| Start Raffle... | No raffle on the bowl | Sets a raffle name, the most tickets per name, and an optional prize list. |
| Add Tickets... | Open | Type the name the buyer gives, and how many. Takes time for each ticket, something to write with, and light, as writing does in vanilla. The window shows how many tickets the name has and can still have. |
| Remove Tickets... | Open | Takes back a name's newest tickets. Needs no pen or light. |
| View Entries | Any time | Prizes, names, counts, and drawn tickets. |
| Edit Prizes and Cap... | Open | The cap locks after the first sale. |
| Close Entries / Reopen Entries | Open / closed, before the first draw | Locks the bowl's tickets. |
| Draw Ticket | Closed | Reach into the bowl. You can name the prize first. The winner's other tickets stay in. |
| Award Prizes... | After a draw | Marks which drawn ticket got which prize. |
| Finish Raffle | Closed | Turns the bowl back into the original one. Players can't view the raffle anymore, so its tooltip says to hand out all the prizes first. The raffle stays in the server's log. |
| Cancel Raffle... | Open | Ends the raffle and loses its entries, after a warning. |

Other players:

- **See announcements** in chat, as messages from whoever holds the bowl (see [Announcements](#announcements)).
- **Can view entries** if they can get at the bowl: right-click it in the loot window, on the ground, in a container or
  vehicle, or on a body. While someone carries the bowl, only they can view them (and staff).

Staff (roles with the Add Item capability: GM and up by default) have **Raffles (Staff)...** when they right-click the
world while there's a raffle, or a Raffle Bowl they carry. It lists every raffle with the last account to act on it.
There they can view one, cancel one, or move one to an unused Raffle Bowl they carry, such as when a manager logged off
with the bowl. The old bowl then has no raffle, also once its holder is back.

## Announcements

What a manager does in a raffle shows in chat as an action of their character, sent by their own client. With all
details, that looks like this:

| What | Example |
|---|---|
| Tickets added | *Jane* adds two tickets for John Doe to the Mystery Boxes raffle. |
| Tickets removed | *Jane* removes two tickets for John Doe from the Mystery Boxes raffle. |
| Entries closed | *Jane* closes entries for the Mystery Boxes raffle. Tickets in the bowl: 40. |
| Ticket drawn | *Jane* draws ticket #12 from the Mystery Boxes raffle. John Doe wins: A car! |
| Raffle canceled | *Jane* cancels the Mystery Boxes raffle. |

Each player has two mod options (Options > Mods):

- **Raffle announcements:** how much your character announces, by the levels below. Generic actions by default. Pick None to
  announce everything in your own words. What you say is up to you, true or not.
- **Range of your raffle announcements:** `/me`, as far as `/say` (default), or `/melong`, as far as `/yell`. It also
  applies to forced ones. If the chat has no `/melong`, `/me` is used, so they reach less far. If it has neither, they're
  sent with `/say` or `/yell`, in parentheses: "(cancels the Mystery Boxes raffle.)"

| Level | What it does |
|---|---|
| None | Nothing. |
| Generic actions | Leaves out the names on tickets, winners, ticket numbers, and prizes: "draws one ticket from the Mystery Boxes raffle." |
| Full details | As in the examples above. |

The sandbox option **Forced announcements** has the same levels, and sets the least that's announced: None by default, so
it's up to each player. If the server's level and the player's differ, the higher one counts. In a game, hovering over the
player's option shows the server's level.

- **The chat's rules apply:** its ranges, garbling, names, languages, and slow mode. In chat mods where `/say` or `/yell`
  attracts zombies, so do announcements sent with them. As with any message, a two-way radio that's on can send them,
  too.
- **Chat mods:** the mod enters the message the way a typed one is, and finds the command in the chat's own list. Made to
  fit RPChat and buffy's roleplay chat (both commands), Total Immersive Chat System (`/me` only), and vanilla's chat
  (neither).
- **Timing:** they wait while the player is typing, so nothing typed is lost.
- **Without a chat**, as in single player, only the player sees them, above their head.
- **Raffles ended by staff or for inactivity** aren't announced. Only the bowl's holder is told, above their head.

## What it doesn't do

It doesn't handle payment or hold prizes: the manager collects money and hands out prizes in character. The buyer isn't
asked to confirm, so a manager can add tickets that nobody paid for. The log shows it, and so do announcements with
all details, and the entry list when the manager puts the bowl down for others to look.

## Sandbox options

| Option | Default | Range |
|---|---|---|
| Who can start a raffle | Anyone | Anyone, approved accounts and staff, or staff only |
| Approved accounts | empty | Account names separated by semicolons |
| Highest entry cap a manager can set | 20 | 1 to 100 |
| Highest ticket total per raffle | 500 | 10 to 2,000 |
| Time to add or remove each ticket (seconds) | 0.5 | 0 to 5 |
| Time to draw a ticket (seconds) | 3 | 0 to 10 |
| Cancel after inactivity (days) | 7 | 1 to 60 real days |
| Forced announcements | None | None, generic actions, or full details (see [Announcements](#announcements)) |

A Reset to Defaults button below them sets them all back.

The game sends all sandbox options to every player who joins, so the approved accounts aren't secret.

## The log

The server writes every change to a log of its own, `..._RaffleRouser.txt` in its `Logs` folder: the account that acted,
the raffle, the action, and the ticket's name, quantity, and numbers. Refused commands are in it too. It never says which
account bought a ticket: the mod doesn't know.

```
account="amy" action=add raffle=R12 title="Car" name="Jane Doe" quantity=5 first=11 last=15
```

A finished raffle's prizes, winners, and remaining entries are written there as `action=archive` lines.

## How it works

- The server owns every raffle, in a file of the mod's own (`getModStorage()`, new in 42.23), not in global mod data: any
  client can ask the server for a whole table of that. Global mod data only holds a random ID of the world, so a new world
  doesn't take over the old one's raffles.
- The file is written after each change, in turns to two files, so one is always whole. The world is saved less often. If
  the server crashes, the raffles are up to date, but items may be from before: a Raffle Winner item can be gone though
  its draw counts, and a bowl can have lost its raffle. Staff can move the raffle to another bowl, and the log says what
  was drawn.
- A raffle knows its bowl by the item's ID and a random link code, which the bowl has in its mod data. Moving the raffle
  makes a new code. A client can write anything to the mod data of an item it holds, so a copied code on another bowl does
  nothing, and a forged original bowl becomes a plain one.
- Selling, removing, and drawing are timed actions. The server checks before one starts, times it itself, and checks
  again when it ends. Only then does anything change, or a ticket get picked. Each request has an ID, so none is done
  twice.
- Announcements come from the manager's client, so a modified one could keep quiet or say something else, even if they're
  forced. The entry list
  and the log come from the server.
- Only the client can tell whether it's too dark to write: the server doesn't know the light around players (build
  27379912). A modified client could sell in the dark.

## Layout

```
Contents/mods/RaffleRouser/42/media/
  scripts/RaffleRouser.txt               items and recipes
  sandbox-options.txt
  lua/shared/RaffleRouser/Core.lua       options, names, and checks for both sides
  lua/shared/RaffleRouser/Raffle.lua     the rules of a raffle, without the game's API
  lua/shared/RaffleRouser/Codec.lua      raffles as text
  lua/shared/RaffleRouser/Recipes.lua    what the recipes call
  lua/shared/TimedActions/               adding, removing, and drawing
  lua/server/RaffleRouser/Server.lua     commands and their checks, announcements, the log
  lua/server/RaffleRouser/Store.lua      the file
  lua/server/RaffleRouser/Bowls.lua      changes to items
  lua/client/RaffleRouser/               menus, windows, announcements, options
```

## Versions

The Workshop item changes only when a version is released. Each release is tagged `vX.Y.Z` and listed under
[Releases](https://github.com/Fungusfriend/raffle-rouser/releases), with its notes in
[CHANGELOG.md](CHANGELOG.md). `main` can have changes that aren't released yet.

## Testing

See [TESTING.md](TESTING.md). Offline tests: `.\tests\run-tests.ps1` (needs LuaJIT).

## Removing the mod

Finish or cancel raffles and turn Raffle Bowls back into normal ones first. Without the mod, the game doesn't know its
items, so Raffle Bowls and Raffle Winners are lost.

## Contributing

Bug reports, fixes, and translations are welcome: see the shared
[contributing guide](https://github.com/Fungusfriend/.github/blob/main/CONTRIBUTING.md).

## License

Copyright (C) 2026 Fungusfriend. Licensed under the GNU General Public License v3.0 or later (GPL-3.0-or-later):
see [LICENSE](LICENSE). A copy ships with the mod in `Contents/mods/RaffleRouser/LICENSE`.

The items use the game's own icons and models, and the draw its sounds, by name. The mod ships no copies of them. They
belong to The Indie Stone and aren't covered by this license.
