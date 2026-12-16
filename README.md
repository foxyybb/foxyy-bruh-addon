# Foxyy Bruh

Someone says `bruh`. You say `bruh`.

Foxyy Bruh is a little chat addon for **World of Warcraft: Forever** that joins
in when someone says a word or phrase you've picked. It starts with `bruh`, but
you can add your own triggers and choose where you want it to reply.

## Make it your own

Type **`/bruh`** to open the settings.

- **Pick your triggers.** Add a word or phrase, switch it on or off, or remove it.
  Yes, you can remove `bruh` too.
- **Pick your chats.** Choose guild, group and nearby chat, character and
  Battle.net whispers, or the public and custom channels you've joined.
- **Keep your preferences.** Each character has its own settings, and updating
  the addon won't reset them.

To add a trigger, enter it under **Words or phrases to echo** and click
**Add trigger** or press Enter. The switches let you pause individual triggers
without deleting them.

It matches the whole message, never individual words inside a sentence.
For example, `Speaking of AQ, we should` matches that complete phrase, but not
`AQ` or `Speaking of AQ, we should go`.

Matching ignores ASCII/Latin capitalization, trims surrounding whitespace,
and treats repeated spaces, tabs, and Unicode spaces as a single space.
Zero-width spaces, word joiners, and byte-order marks are ignored.
Accented Latin text matches its uppercase/lowercase and composed/decomposed
forms; accents are not removed, so `cafe` does not match `café`.
Replies preserve the capitalization you configured, with spacing normalized.
Existing saved triggers retain their previous reply text.

Triggers can be up to **255 UTF-8 bytes**, including spaces. Accented characters
may use multiple bytes. Longer triggers are rejected, not split or truncated,
so a reply always remains one complete message within the conservative chat limit.

**Each public or custom channel starts switched off.** To use one, make sure
**Public / custom channels** is on, then enable the channel under **Joined channels**.
The other supported chat types start enabled.

## Installation

1. Download `foxyy_bruh-v*.zip` from the
   [latest release](https://github.com/foxyybb/foxyy-bruh-addon/releases/latest)
   and extract it.
2. Put the extracted `foxyy_bruh` folder in your Forever installation's
   `Interface/AddOns` folder. Don't put it inside another addon folder.
3. Fully restart WoW, enable **Foxyy Bruh** in the AddOns list, and type `/bruh`.

Updating? Copy all files from the ZIP into the existing `foxyy_bruh` folder,
including `Unicode.lua`, then use `/reload`.

## Quick commands

| Command | What it does |
| --- | --- |
| `/bruh` | Open settings |
| `/bruh on` | Turn the addon on |
| `/bruh off` | Turn the addon off |
| `/bruh status` | Check settings and whether WoW is blocking replies |
| `/bruh debug` | Toggle local diagnostic logging without message text or sender names |
| `/bruh debug off` | Turn diagnostic logging off; it also starts off after every reload |
| `/bruh guild retry` | Clear the saved guild-sending pause; retry only on the next enabled trigger |

## A few things to know

- Your own messages won't trigger a reply. After you send a trigger yourself
  (manually or through the addon), that trigger is suppressed in the same
  conversation until **six seconds pass without another repetition**.
  Each repetition restarts that quiet period. Other triggers and conversations
  remain independent, with a **3-second cooldown per destination**.
- WoW doesn't allow automatic replies everywhere. In public/custom channels and
  outdoor say/yell, you'll get a **Send reply** button instead. Click it within
  three seconds if you want to join in.
- Guild replies are automatic when the client allows them; they never show a
  **Send reply** button. Some Forever clients block addon guild sends even though
  party sends work ([reported client issue](https://us.forums.blizzard.com/en/wow/t/delayed-guild-chat-messages-blocked-as-tainted/2414922)).
  If a guild send fails, the addon waits **seven days or until your WoW build
  changes**, whichever comes first. The next eligible guild trigger then gets
  one normal send attempt. A success resumes replies; another rejection starts
  a new wait and may produce a WoW warning. The pause survives `/reload` and
  does not affect other chats. No test messages are sent and old triggers are
  never replayed. `/bruh status` shows the wait; `/bruh guild retry` clears it
  early. Turning **Guild** off prevents even these retry attempts.
- If WoW blocks an automatic send in another chat type, that trigger immediately
  offers a **Send reply** button for the remainder of its three-second window.
  Future triggers in that chat type use the button too. These fallbacks are saved
  per character and survive `/reload`. Blocked messages are never retried automatically.
- Everyone who wants to reply needs the addon. The person starting the joke doesn't.
- Battle.net whispers have a separate switch and reply privately by account ID
  when the client provides `C_BattleNet.SendWhisper` or `BNSendWhisper`.
  Their chain tracking is separate from in-game character whispers.
  Communities aren't included.
- Battlegrounds and some other instances can restrict addons from reading chat.
  If replies stop, use `/bruh status` to check for WoW chat restrictions and
  whether **Instance / battleground** replies are enabled. Replies resume when
  restrictions clear, as long as your settings allow them.
- The quiet period stops immediate echo chains, but a repetition after six
  quiet seconds can start a new one. Use `/bruh off` to stop all replies.

This is an early version for WoW Forever and still needs in-game testing.
