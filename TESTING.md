# Testing Raffle-Rouser

## Offline tests

```powershell
.\tests\run-tests.ps1
```

They run with the game API stubbed out, so they don't prove the game calls behave as expected: that's what the
[in-game cases](#in-game-cases) are for. They cover the following.

- `test_raffle.lua`: names, caps, ticket numbers, each state's rules, 300 tickets for 15 buyers, the odds over 10,000
  draws, what clients get to see, and the file format.
- `test_server.lua`: a raffle from start to finish, checks before and after actions, forged and repeated requests,
  who is told what to announce (also when it's forced), a new holder, two raffles at once, staff moves and cancels,
  restarts (also in the middle of writing the file), inactivity, recycling, and that no account name is sent to players.
- `test_item_personalization.lua`: which markings the bowl gets back with the Item Personalization mod, with an older version
  of it, and without it, and that a replacement Raffle Bowl keeps the part of each marking.
- `test_action.lua`: the timed action's length, checks, and sounds, and that the server can rebuild it.
- `test_client.lua`: menu options in each state, windows, announcements, and the mod options.
- `test_singleplayer.lua`: both sides in one process.
- `test_sandbox_options.lua`: options, defaults, limits, and texts agree, and Reset to Defaults works.
- `test_translations.lua`: every text exists, and percent signs are written as `%%`.
- `test_modversion.lua`: the version in `mod.info`.

## In-game cases

Run them on a dedicated server with at least two clients, unless a case says otherwise. Cases 1 to 16 are the spec's
"Done when" list, with 17 to 19 for its security points. The log is `..._RaffleRouser.txt` in the server's `Logs` folder.

| # | Case | Last run | Last result |
|---|---|---|---|
| 1 | [Making a Raffle Bowl](#case-1-making-a-raffle-bowl) | | |
| 2 | [Recycling an unused bowl](#case-2-recycling-an-unused-bowl) | | |
| 3 | [Finishing](#case-3-finishing) | | |
| 4 | [Canceling](#case-4-canceling) | | |
| 5 | [When a raffle can be canceled](#case-5-when-a-raffle-can-be-canceled) | | |
| 6 | [A big raffle](#case-6-a-big-raffle) | | |
| 7 | [Pen and light](#case-7-pen-and-light) | | |
| 8 | [Interrupted sales](#case-8-interrupted-sales) | | |
| 9 | [Drawing: sounds and canceling](#case-9-drawing-sounds-and-canceling) | | |
| 10 | [Checks before and after an action](#case-10-checks-before-and-after-an-action) | | |
| 11 | [Announcements](#case-11-announcements) | | |
| 12 | [Restart](#case-12-restart) | | |
| 13 | [The cap](#case-13-the-cap) | | |
| 14 | [Handing over the bowl](#case-14-handing-over-the-bowl) | | |
| 15 | [Staff move a raffle](#case-15-staff-move-a-raffle) | | |
| 16 | [Two raffles, one manager](#case-16-two-raffles-one-manager) | | |
| 17 | [Forged commands](#case-17-forged-commands) | | |
| 18 | [The same draw twice](#case-18-the-same-draw-twice) | | |
| 19 | [Account names stay on the server](#case-19-account-names-stay-on-the-server) | | |
| 20 | [The bowl travels](#case-20-the-bowl-travels) | | |
| 21 | [Full inventory at a draw](#case-21-full-inventory-at-a-draw) | | |
| 22 | [Looks](#case-22-looks) | | |
| 23 | [With the server's other mods](#case-23-with-the-servers-other-mods) | | |
| 24 | [Sandbox options](#case-24-sandbox-options) | | |
| 25 | [Inactivity](#case-25-inactivity) | | |
| 26 | [Single player](#case-26-single-player) | | |
| 27 | [Viewing entries](#case-27-viewing-entries) | | |
| 28 | [Forced announcements](#case-28-forced-announcements) | | |
| 29 | [The minimum in the level option's tooltip](#case-29-the-minimum-in-the-level-options-tooltip) | | |
| 30 | [With Item Personalization](#case-30-with-item-personalization) | | |
| 31 | [Another mod's bowl](#case-31-another-mods-bowl) | | |
| 32 | [The paper's markings](#case-32-the-papers-markings) | | |

### Case 1: Making a Raffle Bowl

1. In the crafting window, make a Raffle Bowl from an empty Bowl and a Sheet of Paper.
2. Make another from a Ceramic Bowl.
3. Right-click an ordinary bowl.
4. Try with only a sheet that has writing on it, then with only a bowl of water.

**Pass:** Steps 1 and 2 use up the bowl and the paper and give one Raffle Bowl each. The ordinary bowl shows no raffle
options. Step 4 can't be crafted, and the note and water are unharmed.

### Case 2: Recycling an unused bowl

Items keep their name and mod data. To give a bowl mod data, use another mod that adds some, such as an etching from
Item Personalization.

1. Rename a Bowl and add mod data to it. Leave a second one as it is. Do the same with two Ceramic Bowls.
2. Make Raffle Bowls from all four.
3. Recycle one renamed and one plain bowl.
4. Restart the server, then recycle the other two.
5. Start a raffle on a new Raffle Bowl, and look for the recycle option. Close entries, and look again.

**Pass:** Each comes back as one bowl of its own type, with its name and mod data, or the default name if it had none.
No paper. The bowl with a raffle can't be recycled, and its entries are unchanged.

### Case 3: Finishing

1. Make a Raffle Bowl from a renamed Ceramic Bowl.
2. Start a raffle, sell tickets, close entries, and draw one.
3. Hover over Finish Raffle, then finish the raffle.

**Pass:** The option's tooltip warns that the raffle will be gone, and wraps onto several lines. You get the renamed
Ceramic Bowl back, and no paper. The server's log has the raffle's `action=archive`
lines.

### Case 4: Canceling

1. Start a raffle and sell 5 tickets.
2. Choose Cancel Raffle..., then Keep Raffle. Do it again, but close the window with Enter, then with Esc.
3. View the entries.
4. Cancel the raffle for real.

**Pass:** The warning names the raffle, says that all entries will be lost and this can't be undone, and gives the
number of tickets. Step 3 shows all 5. After step 4 it's an unused Raffle Bowl that can be recycled, and the
cancellation is announced.

### Case 5: When a raffle can be canceled

**Setup:** player A (not staff) and a staff account.

1. A starts a raffle, sells tickets, and closes entries. Look at A's menu.
2. A reopens entries. Look again, then close them.
3. A draws a ticket. Look again.
4. Staff cancel the raffle from Raffles (Staff)....

**Pass:** A can cancel only while it's open, and after the draw can neither reopen nor cancel. Staff can still cancel
it, and A keeps the Raffle Winner item.

### Case 6: A big raffle

**Setup:** entry cap 20, and Time to add each ticket at 0.1 if you're in a hurry.

1. Start a raffle with cap 20.
2. Sell 20 tickets to each of 15 names.
3. View the entries, close, and draw 10 tickets.
4. Finish.

**Pass:** 300 tickets, numbered 1 to 300. The entries window scrolls, and nothing stutters.

### Case 7: Pen and light

1. Without anything to write with, right-click the bowl.
2. Pick up a pen and go into a dark room. Compare with writing in a notebook there.
3. Remove tickets in the dark, without the pen.
4. Try a pencil, a marker, and a crayon in the light.

**Pass:** Add Tickets... is gray in steps 1 and 2, and its tooltip says why. It's gray wherever vanilla blocks writing
for light. Removing works. All the writing tools work.

### Case 8: Interrupted sales

**Setup:** 20 tickets at 0.5 seconds: 10 seconds to act in.

1. Start adding 20 tickets, and cancel with Esc.
2. Start again, and drop the pen partway.
3. Start again, and have another player take the bowl, or drop it.
4. Start removing tickets, and cancel.

**Pass:** The entries don't change, and the next sale goes on with the next number. When it stops by itself, you're
told why.

### Case 9: Drawing: sounds and canceling

**Setup:** player B stands a few tiles from manager A, with sound above 50%. Zombies within hearing of normal noises.

1. A draws a ticket.
2. A starts another draw, and cancels it halfway.
3. A views the entries.

**Pass:** Both hear rustling for 3 seconds, then paper, then see the announcement. Canceling stops the rustling, shows
no ticket, and leaves the entries as they were. No zombie reacts to the sounds (a chat mod can make the announcement
itself attract them). Note whether the sounds fit.

### Case 10: Checks before and after an action

**Setup:** two managers can't hold one bowl, so staff help.

1. Fill in Add Tickets with more than the name's cap, and press Add.
2. Start adding 20 tickets. Before it ends, staff move the raffle to another bowl.

**Pass:** Step 1 doesn't start, and the window says why. In step 2 nothing is added, and the manager is told why.

### Case 11: Announcements

**Setup:** managers A and B side by side, with the range at /me for A and /melong for B (Options > Mods), and a third
player C. Raffle announcements at Full details for both, and Forced announcements at None. Run it with vanilla's chat, then with the chat mod of the live server.

1. With C next to them, A and B each add two tickets, remove one, close entries, and draw a ticket.
2. Both type a /me and a /melong of their own (or /say and /yell, if the chat has neither) while C walks away, to find
   where C stops getting each. Then announce something from just inside and just outside those distances.
3. A opens the chat, types half a message, and has a ticket sale end while typing. Then A sends the message.
4. A opens the chat again, and presses the up arrow.

**Pass:** With a chat mod that has the commands, everything in step 1 reads like "Jane adds two tickets for John Doe
to the Mystery Boxes raffle." If it has no /melong, both use /me. If it has neither, it's in parentheses, by /say for
A and /yell for B. Announcements reach as far as the same kind of typed message. In step 3 nothing typed is lost, and
the announcement comes after it. In step 4 the chat starts with the command that A last used, and announcements aren't
among the earlier messages.

### Case 12: Restart

1. Start one raffle and sell tickets. Close another one and draw a ticket.
2. Quit the server normally and start it again.
3. View the entries of both, sell one more ticket, and draw one more.

**Pass:** Everything is as it was, and the numbers go on.

### Case 13: The cap

1. In a raffle with cap 10, sell 10 to Jane Doe.
2. Sell 1 to `jane   DOE`.
3. Sell 10 to Jane Do.

**Pass:** Step 2 is refused, and the form says that the name has 10 and can have 0 more. Step 3 works.

### Case 14: Handing over the bowl

1. A sells tickets, then trades the bowl to B.
2. B sells a ticket, closes, and draws.
3. A tries to manage the raffle.

**Pass:** B can do everything. A has no options for it.

### Case 15: Staff move a raffle

1. A logs off with the bowl of a running raffle.
2. A staff member with an unused Raffle Bowl opens Raffles (Staff)..., and moves the raffle to it.
3. The staff member sells a ticket.
4. A logs back in and right-clicks the old bowl.

**Pass:** The list shows A's account as the last one. The raffle goes on in the new bowl. A's bowl is an unused Raffle
Bowl with its plain name, at the latest ten game minutes after A is back, and never controls the raffle.

### Case 16: Two raffles, one manager

1. Start two raffles, with different caps and prizes, on two bowls.
2. Sell to the same name in both, up to both caps.
3. Close and draw one. View both.

**Pass:** Entries, numbers, caps, prizes, and draws don't mix. Menus, announcements, and tickets name their raffle.

### Case 17: Forged commands

**Setup:** a second client, started with `-debug`, on an account without the bowl. Only admins may connect that way by
default, so give the account a role of its own with the `ConnectWithDebug` capability, but not `AddItem`. The bowl's ID
is in the `action=start` line of the server's log.

1. In the Lua console:

   ```lua
   sendClientCommand(getPlayer(), "RaffleRouser", "close", { bowl = <ID>, request = "x1" })
   ```

2. The same with `finish` and `cancel`.

**Pass:** Nothing changes. The log has an `action=rejected` line for each, with the account.

### Case 18: The same draw twice

**Setup:** as in case 17, but on the manager's client, with a closed raffle.

1. In the Lua console, send twice:

   ```lua
   sendClientCommand(getPlayer(), "RaffleRouser", "prepare", { action = "draw", bowl = <ID>, prize = 0, request = "x2" })
   ```

2. Double-click Draw Ticket, and Draw in its window.

**Pass:** Step 1 gives no ticket at all: only the action draws. Step 2 gives one ticket.

### Case 19: Account names stay on the server

The offline tests check what the server sends. This checks what players see.

1. As an ordinary player, view a raffle's entries and look at the bowl, announcements, and tickets.
2. In the Lua console of case 17's client: `ModData.request("RaffleRouser")`, and a moment later
   `print(ModData.get("RaffleRouser") and ModData.get("RaffleRouser").world)`

**Pass:** No account name anywhere. The table holds only a random ID.

### Case 20: The bowl travels

**Setup:** a bowl with a running raffle. View its entries after each step.

1. Drop it, and pick it up.
2. Place it in the world with Place Item, and pick it up.
3. Put it in a crate, leave the area, come back, and take it.
4. Put it in a worn bag.
5. Die with it, and take it from the body with another character.

**Pass:** It still runs its raffle each time. Nobody can manage it while it's on the ground, in the crate, or on the body.

### Case 21: Full inventory at a draw

1. Fill your inventory to its limit.
2. Draw a ticket.

**Pass:** The draw counts, and the Raffle Winner is on the ground beside you.

### Case 22: Looks

1. Look at both items in the inventory, in hand, and on the ground.
2. Draw a ticket for a 40-character name, and look at the item's name and tooltip.
3. Open every window at a small and a large font size, and with a gamepad.

**Pass:** The filled rice bowl passes for a bowl of slips, for now. Names aren't cut off in a way that hides who won.
Buttons and fields fit their windows.

### Case 23: With the server's other mods

**Setup:** the live server's mod list on the dev server.

Run a raffle from start to finish.

**Pass:** No errors in the consoles. The menu options and announcements show.

### Case 24: Sandbox options

1. In game, change the options as an admin, and use Reset to Defaults. Do the same on the new game and server settings
   screens.
2. Set Who can start to approved accounts, list one of two players, and have both try. Then staff only.

**Pass:** The page resets, combo box included. Only those allowed can start, and the option is gray for others, with
the reason.

### Case 25: Inactivity

**Setup:** Cancel after inactivity at 1 day.

1. Start a raffle, stop the server, and set the PC's clock 2 days ahead, or wait.
2. Start the server, and wait ten game minutes.

**Pass:** The raffle is gone, the log has `action=expire`, and the bowl is an unused Raffle Bowl.

### Case 26: Single player

1. Run a raffle from start to finish in a single player game.
2. Save, quit to the menu, and load a different save. Then load the first one again.

**Pass:** Everything works. The other save has no raffles, and the first one still has its own.

### Case 27: Viewing entries

**Setup:** manager A with a running raffle, and player B, who isn't staff.

1. A carries the bowl. B right-clicks A, and the ground around A.
2. A drops the bowl. B right-clicks it in the loot window, from the next square and from behind a wall.
3. The same with the bowl in a crate, in a bag on the ground, in a car's trunk, and on a body.
4. A puts the bowl in a crate in a safehouse that B may not loot.
5. A puts the bowl where B can see it. B opens the right-click menu on it. Staff move the raffle to another bowl, and B
   then picks the option.

**Pass:** In step 1, B gets no raffle options. In steps 2 and 3, B can view the entries wherever the loot window shows the
bowl, and has no other raffle options. In step 4, B can't get to the
bowl, so there's no option. In step 5, B is told that the bowl has no raffle.

### Case 28: Forced announcements

**Setup:** manager A, and player B next to them. Restart the game after each change of the sandbox option.

1. Forced announcements at None: A adds two tickets, removes one, closes entries, and draws. Do it with A's Raffle
   announcements (Options > Mods) at None, Generic actions, and Full details.
2. Forced announcements at Generic actions: the same.
3. Forced announcements at Full details: the same.
4. Staff cancel a raffle whose bowl A carries.

**Pass:** The higher one of the two levels counts. None shows nothing. Generic actions shows everything with the number of
tickets, but no names, winners, ticket numbers, or prizes. Full details shows names, too. In step 4 only A is told, above
their head.

### Case 29: The minimum in the level option's tooltip

1. In the main menu, open Options > Mods, and hover over the Raffle announcements box.
2. Join a server with Forced announcements at Generic actions, and do the same.
3. An admin changes the sandbox option. Hover again.

**Pass:** Step 1 shows no tooltip. Step 2 shows "Minimum set in the sandbox options: Generic actions". Step 3 shows the new
level. If it doesn't, restart the game and look again. The help text under the box never changes.

### Case 30: With Item Personalization

**Setup:** the Item Personalization mod, a sharp knife, paint, and a renamed Bowl with an etching.

1. Make a Raffle Bowl from it, and hover over it.
2. Paint something on the Raffle Bowl. Rename it.
3. Start a raffle, and look at the name. Rename the bowl again, sell a ticket, close entries, and draw.
4. Hover over the Raffle Winner. Rename it, and hover again.
5. Scratch out the etching on the Raffle Bowl, and finish the raffle.
6. Make another Raffle Bowl from a marked bowl, paint on it, and recycle it without a raffle.

**Pass:** The Raffle Bowl shows the etching in step 1, and the painting after step 2. Starting the raffle replaces the
name, and renaming the bowl during it changes nothing else. The ticket's tooltip names the winner, also once it's renamed.
In step 5 you get the bowl with its first name, the etching scratched out, and the painting. In step 6 both markings are
there.

### Case 31: Another mod's bowl

**Setup:** no mod with such a bowl is known, so make a small local test mod with this item script, and don't publish it:

```
module TestBowls
{
    item WoodenBowl
    {
        DisplayCategory = Cooking,
        ItemType = base:normal,
        Weight = 0.5,
        Icon = Bowl,
        ConditionMax = 10,
        Tags = base:bowl,
    }
}
```

1. Spawn two `TestBowls.WoodenBowl`. Set the condition of both to 3 in the debug menu, and rename one.
2. Make Raffle Bowls from both.
3. Recycle the renamed one. Start and finish a raffle on the other.
4. Make another Raffle Bowl from a wooden bowl. Take the test mod off the mod list, load the save again, and recycle it.

**Pass:** In step 3 both come back as wooden bowls with condition 3, one with its name. In step 4 you get a vanilla Bowl, and
there are no errors in the console.

### Case 32: The paper's markings

The paper is used up, so the bowl must not come back with its markings.

**Setup:** Item Personalization 0.21.0 or newer, a sharp knife, and paint. Run it once with Item Personalization before
Raffle-Rouser in the mod list, and once after it. For step 6, a Raffle Bowl made with Raffle-Rouser 0.8.0 from an etched
bowl and a painted sheet.

1. Etch something on a Bowl. Paint something else on a blank Sheet of Paper, and score it.
2. Make a Raffle Bowl from them, and hover over it.
3. Paint a third thing on the Raffle Bowl.
4. Recycle it, and hover over the bowl. Drop it, pick it up, and hover again.
5. Do steps 1 to 3 again. Start a raffle, sell a ticket, close entries, draw, and finish the raffle. Hover over the bowl.
6. Recycle the Raffle Bowl from version 0.8.0.
7. Make a Raffle Bowl from an unmarked Bowl and a painted sheet, and recycle it.

**Pass:** The Raffle Bowl shows all markings in steps 2 and 3. In steps 4 and 5 the bowl has the etching and the third
marking, and neither of the paper's. In step 6 it has the etching and the paint. In step 7 it has none. There are no errors
in the console.

## Results

| Build | Date | Case | Result |
|---|---|---|---|
