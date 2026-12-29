# Project Downtown

A class-based shooter for Windows and Linux: two teams, five classes, and two maps: a city block and a suburb with a creek. Play online with friends, or practice against bots. *Working title, still in testing.*

## Download

**[Get the newest version here](https://github.com/OreoOverlord12/Project-Downtown/releases/latest)**. Under "Assets", pick the file for your computer:

- **Windows:** `ProjectDowntown-…-Windows.zip`. Extract it, then double-click `Project Downtown.exe`. If Windows says it doesn't know the app, click "More info", then "Run anyway".
- **Linux:** `ProjectDowntown-…-Linux.zip`. Extract it, then double-click `ProjectDowntown.x86_64`.

You can ignore the files that start with `update-`: the game gets those by itself.

Nothing has to be installed. You only download it once: after that the game **updates itself** when it starts.

## The classes

| | Guns | Special |
|---|---|---|
| **Jim** | Em-Four (medium AR), Skar (heavy AR) | An RC car with a bomb on it |
| **Bob** | Remmy (pump shotgun), Coach Gun (double barrel), Double-A (automatic) | A dash through people, doors and windows |
| **Tucker** | Oozi, Skorpio, Oomph (medium, light and heavy SMG) | Three decoys that run around and shoot |
| **James** | Arktik (heavy sniper), Skout (light sniper), SR-52 (DMR) | Hellfire: body heat in the scope and exploding bullets |
| **Carl** | Thumper (grenade launcher), and the Grease Gun as his secondary | A Molotov that sets the floor on fire |

Everybody also takes a second weapon (the Klock pistol, the Magnum revolver or the Stubby sawed-off shotgun), a melee weapon (fists, brass knuckles, the baseball bat Louie or a sledgehammer) and one kind of grenade: normal, impact, claymore, concussion or ping. The **Weapons** page has all of them, iron sights, red dots and scopes to go with them, and camos and weapon skins that change only the look. Parked cars, the truck and the bus can be set on fire and blown up.

## Unlocking things

You start with Jim. Your first finished match unlocks the other four, and it can be one against bots. Every match pays **Tokenz (TZ)**: 150 for finishing it, and more for damage, kills, assists and a victory. On the **Weapons** page they buy weapons and grenades for 1,000 TZ each, sights for 200 to 400 TZ, and camos and skins for 500 to 2,000 TZ. The first gun of every character, the pistol, fists, the normal grenade and all specials are free. Nothing costs real money, and getting killed never costs any Tokenz.

If you played a version before 0.8.0 on your PC and never started your progress over, everything up to version 0.8.2 is unlocked already. What has come since is bought by everybody.

## Playing with friends

One of you clicks **Custom Match > Host**, presses Esc in the match, and reads out the game code. The others type it in under **Custom Match > Join**, where matches that are open to anyone are listed too. **Quick Match** finds an open game, or starts one with bots. To stay on the same team, one of you makes a **Squad** and sends the others its code: whatever match the leader goes into, everybody comes along. After a match everybody votes on the next map. If the host leaves, somebody else takes over and the match goes on. All the controls are in `HOW TO PLAY.txt`, which comes with the game.

If joining doesn't work, click "Copy connection report" on the join page and send that to whoever hosts.

The match runs on one of the players' computers, and the players' games connect directly to each other. So the people you play with could find out your home's internet address, like with any game hosted at home.

## Looking inside

This is a [Godot 4.8](https://godotengine.org) project: `project.godot` opens it. `READ ME FIRST.txt` says where things are. The `extras` folder has the tools that built the maps, and the tests; the game doesn't need them.
