# Raffle-Rouser

## Scope
- Raffles run from a Raffle Bowl on a multiplayer roleplay server. Not in v1: payment, prize storage, buyer confirmation,
  one item per ticket.
- Adds menu options and commands. Wraps no vanilla function but the three sandbox option screens (`SandboxReset.lua`).
- Icons, models, and sounds are vanilla's, by name. The release should have original icons and models. Never add vanilla
  files to the repo.

## Rules
- The server owns every raffle (`Store.lua`). Never put raffle data in global mod data, and never send a client a raffle
  itself: only `Raffle.publicView`, or `Raffle.staffView` for staff. Both name each field they let out. The account must
  not leave the server otherwise.
- Trust nothing from a client: not account names, item mod data, numbers (`RR.isWhole`), or text (`RR.cleanText`). A bowl's
  raffle comes from `Server.raffleOn` and `runs` (item ID and link code), never from its mod data alone.
- Viewing goes by access to the bowl, which the game decides: the option is in the inventory windows. The server only checks
  the link code that the client read from the bowl, not where the bowl is. Don't add a range. Staff can view any raffle.
- The rules are in `Raffle.lua`, without the game's API. A function that can refuse returns true, or false and
  `{ translation key, arguments }`. Each such key needs a text (a test checks).
- A change to a raffle ends in `changed` (time, account, save) and `log`. The log is the only archive.
- `RaffleRouserAction` fields must keep the names of `new`'s parameters: the server rebuilds the action from them. Don't
  name one `name` or `action`: the game uses both.
- Lua the server also runs can't use client classes (`HaloTextHelper` only in client code paths). `lua/server` files start
  with `if isClient() then return end`: the client loads that folder too.
- What counts as a bowl to craft with goes by the game's tag `base:bowl`, never a list of types: in the recipe, and in
  `RR.isPlainBowl` and `RR.isPlainBowlType`. The Raffle Bowl itself must not have the tag.
- The recipe input for the bowl needs `flags[ItemCount]`: bowls have a FluidContainer, and the game doesn't use those up
  otherwise. The recycling recipe has no outputs: with exactly one, vanilla writes the used items to its mod data.
- Clearing a name or mod data: `syncItemFields` sends neither a default name nor empty mod data (`Bowls.clear`).
- `tooDarkToRead` is always false on the server, so light is checked by the client only.
- Announcements are real chat messages, sent by the bowl holder's client (`Announce.lua`). The mod must not set ranges for
  them or change those of the chat. The server sends the holder facts (`kind` and values) and the level it forces. The
  client uses the higher one of that and the player's, and takes out the names for a generic announcement. All are actions of the holder's character, so only what the holder does is one. New kinds go in
  `actions`, and need a text without names, too.
- A new sandbox option goes in `sandbox-options.txt`, `RR.DEFAULTS`, `RR.LIMITS`, and `Sandbox.json` (a test compares
  them). `SandboxReset.lua` knows combo, text, and number boxes, but no tick boxes.
- `Bowls.lua` reads the mod data key of Item Personalization (`IPers.DATA_KEY` there). Keep the two the same. The original
  bowl gets its markings with that mod's `giveBackMarks`, which leaves out the paper's. A replacement Raffle Bowl gets them
  with `Bowls.copyMarkings`, which keeps the `part` of each. Both mods must also work without the other.
- A new saved field goes in `Codec.lua`: both `encode` and the readers. Old files must still load, or raise `FORMAT` and
  read both.

## After a game update
Check in the bytecode dump or vanilla Lua: `GlobalModData.receiveRequest` (any table to any client?), `ModStorage`,
`NetTimedAction.set` and the 20 ms per unit, `SyncItemFieldsPacket`, `CraftRecipeData.processDestroyAndUsedItems`
(skips fluid containers without `ItemCount`), `ISHandcraftAction:performRecipe` (`OnCreate` before the inputs go?),
`IsoPlayer.tooDarkToRead`, vanilla's writing check in `ISInventoryPaneContextMenu.lua`,
`MainOptions:addModOptionsPanel` and
`ISComboBox:getOptionTooltip` (the level's tooltip), `ISChat:onCommandEntered`, `ISChat.onTabAdded` (`chatStreams`),
and the sounds `RummageInInventory` and `MapOpen`.

## Testing
- `tests/run-tests.ps1` runs the offline tests (LuaJIT). `tests/stubs.lua` holds the stand-ins for the game's API.
- In-game checks are in `TESTING.md`.
