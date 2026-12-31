# Decisions

Why Raffle-Rouser is the way it is: the reason, what was rejected, and who decided. What the mod does is in the README.
Decisions that apply to every Fungusfriend mod (licensing, layout, testing) are in
[pz-tools `DECISIONS.md`](https://github.com/Fungusfriend/pz-tools/blob/main/DECISIONS.md).

One entry per decision. Add new entries at the end. When a decision changes, add a new entry and mark the old one
superseded rather than editing it. "By" is "Fungusfriend" for Fungusfriend's own decisions. The first entries come from
the v1 spec, which doesn't say when each was made. Their date is that of the first version of the mod.

A superseded entry gets a strikethrough on its heading and, as its first line, a **Status:** line saying when and by
what it was superseded, with a link. Don't otherwise change the heading: GitHub builds the anchor from the heading
text, so an emoji or added word would break links to the entry.

```markdown

### ~~Old decision~~

- **Status:** ❌ Superseded 2026-12-30 by [New decision](#new-decision).
- **Date:** ...
```

---

## From the v1 spec

### Whoever holds the bowl runs the raffle

- **Date:** 2026-12-30
- **Decision:** Control follows the Raffle Bowl. Permission is only needed to start a raffle.
- **Reason:** Handing the bowl over hands over the raffle, without a menu step or staff. A thief controls it, as they
  would in character.
- **Rejected:** None recorded.
- **By:** Fungusfriend (v1 spec)

### Entries are data, not items

- **Date:** 2026-12-30
- **Decision:** Tickets are entries kept by the server. Only a drawn ticket becomes an item.
- **Reason:** For simplicity and ease of management, especially with a lot of tickets.
- **Rejected:** One item per ticket.
- **By:** Fungusfriend (v1 spec)

### The cap goes by the name on the ticket

- **Date:** 2026-12-30
- **Decision:** The entry cap applies to the typed name, ignoring capitals and extra spaces. The mod doesn't record
  which account bought a ticket, and never suggests a character's name.
- **Reason:** Each of a player's characters can enter under its own name, with its own cap.
- **Rejected:** None recorded.
- **By:** Fungusfriend (v1 spec)

### No payment, prize storage, or buyer confirmation in v1

- **Date:** 2026-12-30
- **Decision:** The manager collects money and hands out prizes in character. Buyers don't confirm purchases.
- **Reason:** The mod can't prove that anyone paid. Announcements, the entry list, and the log make unpaid tickets easy
  to spot.
- **Rejected:** Buyer confirmation, for now: it's the first candidate for v2 if unpaid tickets become a problem.
- **By:** Fungusfriend (v1 spec)

### A raffle can't be canceled once it's closed

- **Date:** 2026-12-30
- **Decision:** The holder can cancel only an open raffle, and reopen a closed one only before the first draw. Staff can
  cancel any raffle.
- **Reason:** Canceling a closed raffle could be considered an exploit.
- **Rejected:** None recorded.
- **By:** Fungusfriend (v1 spec)

### The original bowl comes back, the paper doesn't

- **Date:** 2026-12-30
- **Decision:** Recycling and finishing return the original bowl with its type, name, and mod data (and condition: see
  [Any bowl with the game's tag works](#any-bowl-with-the-games-tag-works)).
- **Reason:** The paper was cut up and written on to make tickets.
- **Rejected:** None recorded.
- **By:** Fungusfriend (v1 spec)

### Vanilla art by name until the release

- **Date:** 2026-12-30
- **Decision:** Items use vanilla icons and models by name during development. The release gets original ones.
- **Reason:** The mod ships no vanilla files that way, which is the simplest option for licensing. Original art can be
  GPL like the rest.
- **Rejected:** Edited copies of vanilla art: the game's terms for those conflict with the GPL, so they'd need a folder
  of their own, outside the license.
- **By:** Fungusfriend (v1 spec)

## Made while building it

### Raffles are in a file on the server, not in global mod data

- **Date:** 2026-12-30
- **Decision:** The server keeps raffles in a file of its own (`getModStorage()`). Global mod data holds only a random ID
  of the world.
- **Reason:** Any client can request any table of global mod data from the server, and the raffles hold account names
  (`GlobalModData`, build 27379912). The spec names a server-side file as the way out if that's so.
- **Rejected:** Global mod data, the spec's first choice.
- **By:** Fungusfriend (v1 spec's fallback), after Claude's check of the game's code. The world ID and the two files
  written in turns are Claude's.

### Light is checked on the client only

- **Date:** 2026-12-30
- **Decision:** The client blocks selling in the dark. The server checks everything else again, but not the light.
- **Reason:** `tooDarkToRead` always returns false on a server (build 27379912).
- **Rejected:** None recorded.
- **By:** Fungusfriend (v1 spec's fallback), after Claude's check of the game's code

### Staff are the roles with the Add Item capability

- **Date:** 2026-12-30
- **Decision:** Staff means a role with `Capability.AddItem`: GM, moderator, and admin by default. Staff can always
  start raffles, whatever the option says. In single player, the player counts as staff.
- **Reason:** The spec says "staff" without naming roles. Someone who can spawn items could already make any prize or
  bowl.
- **Rejected:** Checking role names: servers can define their own roles.
- **By:** Claude, confirmed by Fungusfriend

### ~~Two options for the announcement ranges~~

- **Status:** ❌ Superseded 2026-12-30 by [Announcements are ordinary chat messages](#announcements-are-ordinary-chat-messages).
- **Date:** 2026-12-30
- **Decision:** The ranges of /say and /yell stay sandbox options, 30 and 60 tiles by default.
- **Reason:** Lua can't read the server's own chat ranges (build 27379912). The spec asks for options in that case.
- **Rejected:** Reading them from the game.
- **By:** Fungusfriend (v1 spec's fallback), after Claude's check of the game's code

### The approved accounts are a sandbox option, though clients can read it

- **Date:** 2026-12-30
- **Decision:** The list stays a sandbox option, as in the spec. Its tooltip and the README say that it isn't secret.
- **Reason:** The game sends every sandbox option to every client. It lists who may start raffles, not who bought or ran
  one.
- **Rejected:** None recorded.
- **By:** Claude, confirmed by Fungusfriend

### ~~Other players view entries from the holder or the bowl on the ground~~

- **Status:** ❌ Superseded 2026-12-30 by [Viewing entries takes access to the bowl](#viewing-entries-takes-access-to-the-bowl).
- **Date:** 2026-12-30
- **Decision:** Right-clicking a player, or a Raffle Bowl on the ground, offers to view entries. The server answers with
  the raffles in range.
- **Reason:** The spec lets anyone near the bowl view entries, but doesn't say how. A bowl in someone else's bag can't be
  clicked.
- **Rejected:** None recorded.
- **By:** Claude, rejected by Fungusfriend

### Naming the prize at a draw marks it awarded

- **Date:** 2026-12-30
- **Decision:** A prize picked before a draw is marked as awarded to the drawn ticket. Drawing for it again moves the
  mark to the new ticket. Award Prizes... changes marks by hand.
- **Reason:** The spec lets a manager draw again if a winner is absent.
- **Rejected:** None recorded.
- **By:** Claude, confirmed by Fungusfriend

### ~~Announcements are ordinary chat messages~~

- **Status:** ❌ Superseded 2026-12-30 by [All announcements are actions](#all-announcements-are-actions).
- **Date:** 2026-12-30
- **Decision:** Announcements are sent with the chat's own /say or /yell. The two range options are gone. So where a chat
  mod's /say or /yell attracts zombies, announcements do too, unlike in the v1 spec.
- **Reason:** The mod's options shouldn't override the ranges of /say and /yell, not even for its own announcements.
- **Rejected:** Sandbox options for the ranges.
- **By:** Fungusfriend

### ~~Adding and removing tickets is an action~~

- **Status:** ❌ Superseded 2026-12-30 by [All announcements are actions](#all-announcements-are-actions).
- **Date:** 2026-12-30
- **Decision:** It's announced as an action, such as "Jane adds two tickets for John Doe to the Mystery Boxes raffle.",
  with /me if a chat mod has it.
- **Reason:** Shows what's happening as it's happening so raffle watchers can keep apprised.
- **Rejected:** None recorded.
- **By:** Fungusfriend. Parentheses in /say or /yell where there's no /me are Claude's, confirmed by Fungusfriend.

### Announcements are entered in the chat as if typed

- **Date:** 2026-12-30
- **Decision:** The bowl holder's client puts the message in the chat's text box and calls `ISChat:onCommandEntered`.
- **Reason:** Chat mods replace what happens to a message after that, but vanilla's chat, Total Immersive Chat System,
  RPChat, and buffy's roleplay chat all start there and list their commands the same way. So no mod needs code of its own.
- **Rejected:** `processSayMessage` and `processShoutMessage`: chat mods with their own channels don't use them for
  /say, and there's none for /me.
- **By:** Claude, confirmed by Fungusfriend

### Viewing entries takes access to the bowl

- **Date:** 2026-12-30
- **Decision:** A player can view a raffle if they carry its bowl or can reach it in the loot window (how the server checks
  it: [The bowl's code is enough to view](#the-bowls-code-is-enough-to-view)). The range option and
  viewing by right-clicking the holder are gone. Staff can still view any raffle from their list.
- **Reason:** Viewing a raffle should mean looking at the inventory that the bowl is in, and that already has a range.
- **Rejected:** Keeping the range, so that buyers can check the entries while the manager carries the bowl.
- **By:** Fungusfriend

### All announcements are actions

- **Date:** 2026-12-30
- **Decision:** Every announcement is sent with the chat's own /me (say range) or /melong (yell range), as the player
  picks. The mod still has no ranges of its own.
- **Reason:** Managers can announce results out loud in their own character's words. They're free to announce wrong ones.
  The mod does nothing against that, except to send /me messages that name the winners.
- **Rejected:** Draws, closed entries, and cancellations as /say or /yell in the mod's words.
- **By:** Fungusfriend

### Servers can force announcements

- **Date:** 2026-12-30
- **Decision:** A sandbox option with three levels: none (default, each player decides), generic actions (how many
  tickets, but no names), and full details. The player always picks the range.
- **Reason:** Accurate announcements should be optional for a server to enforce.
- **Rejected:** Not recorded.
- **By:** Fungusfriend

### Details of the announcements

- **Date:** 2026-12-30
- **Note:** (1) is changed by [/melong falls back to /me](#melong-falls-back-to-me).
- **Note:** (2) is replaced by [Players pick the level of their announcements](#players-pick-the-level-of-their-announcements).
- **Decision:** (1) A chat without /me or /melong gets /say or /yell, with the action in parentheses. (2) A player's own
  announcements are on by default. (3) Generic draws also leave out the ticket number and the prize. (4) A raffle ended
  by staff or for inactivity isn't announced; only the bowl's holder is told.
- **Reason:** (1) It keeps the range that the player picked: Total Immersive Chat System has /me but no /melong, and
  vanilla has neither. (2) Not recorded. (3) A ticket number leads to a name in the entry list. (4) It isn't something
  that the holder's character did.
- **Rejected:** None recorded.
- **By:** Claude, confirmed by Fungusfriend

### Players pick the level of their announcements

- **Date:** 2026-12-30
- **Decision:** The mod option has the same three levels as the sandbox option: none, generic actions, or full details.
- **Reason:** Players should be able to choose how specific their announcements are.
- **Rejected:** An on/off option.
- **By:** Fungusfriend. Claude's, confirmed: the server's level is a minimum, so the higher of the two counts.

### Players' announcements are generic by default

- **Date:** 2026-12-30
- **Decision:** The mod option's default is generic actions.
- **Reason:** Players likely wouldn't know of the feature if it didn't come up naturally. Once they see it, they might
  look for an option to opt out (if the sandbox settings allow it). Generic descriptions are the least intrusive.
- **Rejected:** Full details, the default until now.
- **By:** Fungusfriend

### The level option's tooltip shows the server's minimum

- **Date:** 2026-12-30
- **Decision:** Hovering over the level box shows the current sandbox option. The help text stays as it is.
- **Reason:** The info stays out of the way unless players are curious.
- **Rejected:** Showing it in the help text; graying out levels below the minimum.
- **By:** Fungusfriend

### /melong falls back to /me

- **Date:** 2026-12-30
- **Decision:** For a player who picked /melong, a chat without it gets /me. /yell in parentheses is only for a chat that
  has neither.
- **Reason:** Total Immersive Chat System has no /melong. Its /yell shows an action as shouted speech in quotation marks,
  and attracts zombies. A shorter range is better than that.
- **Rejected:** /yell in parentheses, which keeps the range; waiting for the chat mod to add /melong.
- **By:** Fungusfriend, on Claude's suggestion

### ~~A bowl keeps the markings it got as a Raffle Bowl~~

- **Status:** ❌ Superseded 2026-12-31 by [The paper's markings go with the paper](#the-papers-markings-go-with-the-paper).
- **Date:** 2026-12-30
- **Decision:** Turning a Raffle Bowl back gives the bowl the Item Personalization markings that it has then, not those
  from when it was made. The rest of its mod data and its name are still the original bowl's.
- **Reason:** Otherwise, markings added in between are lost, and scratched-out ones come back.
- **Rejected:** Leaving out markings that came from the sheet of paper: that they're merged onto the bowl is for Item
  Personalization to fix.
- **By:** Fungusfriend, on Claude's suggestion

### The ticket's tooltip names the winner

- **Date:** 2026-12-30
- **Decision:** A Raffle Winner item has the winner's name in its tooltip, too.
- **Reason:** Players can rename the item. The tooltip still shows who won.
- **Rejected:** None recorded.
- **By:** Fungusfriend, on Claude's suggestion

### The bowl's code is enough to view

- **Date:** 2026-12-30
- **Decision:** To view a raffle on a bowl that the player doesn't carry, the client sends the bowl's link code, and the server
  checks that it's the raffle's. The server doesn't check where the bowl is.
- **Reason:** The game already decides which inventories a player can get at, so checking it again is redundant.
- **Rejected:** Working out on the server whether the player can reach the bowl, by the loot window's limits. It would stop
  a modified client that kept the code from viewing the raffle later, or from elsewhere. But viewing changes nothing and
  shows no accounts, and the copied limits could refuse players whose other mods change them.
- **By:** Fungusfriend

### Any bowl with the game's tag works

- **Date:** 2026-12-30
- **Decision:** A Raffle Bowl can be made from any item with the tag `base:bowl`, except food. It turns back into that item,
  with the condition it had. How often it was repaired, and the like, isn't kept.
- **Reason:** Other mods can add bowls, such as a wooden one. Without the condition, making a Raffle Bowl and turning it
  back would repair a worn bowl for the cost of one paper.
- **Rejected:** Only vanilla's two bowls; leaving out the condition until there's a bowl that needs it.
- **By:** Fungusfriend

### The paper's markings go with the paper

- **Date:** 2026-12-31
- **Decision:** Turning a Raffle Bowl back gives the bowl its own Item Personalization markings, as they are by then, and
  those made on the whole Raffle Bowl, but not the paper's. Item Personalization decides which is which. Raffle Bowls made
  before this don't say which part a marking is on, so all their markings count as made on the whole Raffle Bowl.
- **Reason:** The paper is used up in the raffle, so its markings shouldn't turn up on the bowl. Item Personalization 0.21.0
  links each marking to its part, which it didn't when the earlier decision was made.
- **Rejected:** None recorded.
- **By:** Fungusfriend
