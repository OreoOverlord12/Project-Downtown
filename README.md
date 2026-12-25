# Project Downtown

A class-based shooter for Windows and Linux: two teams, four classes, one city block. Play online with friends, or practice against bots. *Working title, still in testing.*

## Download

**[Get the newest version here](https://github.com/OreoOverlord12/Project-Downtown/releases/latest)**. Under "Assets", pick the file for your computer:

- **Windows:** `ProjectDowntown-…-Windows.zip`. Extract it, then double-click `Project Downtown.exe`. If Windows says it doesn't know the app, click "More info", then "Run anyway".
- **Linux:** `ProjectDowntown-…-Linux.zip`. Extract it, then double-click `ProjectDowntown.x86_64`.

You can ignore the files that start with `update-`: the game gets those by itself.

Nothing has to be installed. You only download it once: after that the game **updates itself** when it starts.

## The classes

| | Gun | Special |
|---|---|---|
| **Jim** | Automatic rifle | An RC car with a bomb on it |
| **Bob** | Shotgun | A charge that goes through people, doors and windows |
| **Tucker** | SMG | Three decoys that run around and shoot |
| **James** | Sniper rifle | Hellfire: body heat in the scope and exploding bullets |

Sprint and crouch to slide. The **Weapons** page has iron sights, red dots and a scope to choose from.

## Playing with friends

One of you clicks **Host a game**, presses Esc in the match, and reads out the game code. The others click **Join a friend** and type it in. **Quick Match** finds an open game, or starts one with bots. If the host leaves, somebody else takes over and the match goes on. All the controls are in `HOW TO PLAY.txt`, which comes with the game.

If joining doesn't work, click "Copy connection report" on the join page and send that to whoever hosts.

The match runs on one of the players' computers, and the players' games connect directly to each other. So the people you play with could find out your home's internet address, like with any game hosted at home.

## Looking inside

This is a [Godot 4.8](https://godotengine.org) project: `project.godot` opens it. `READ ME FIRST.txt` says where things are. The `extras` folder has the tools that built the city and the tests; the game doesn't need them.
