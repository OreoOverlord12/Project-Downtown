class_name About
extends RefCounted
## What the game is called and where it lives.
##
## THE NAME IS IN ONE PLACE: config/name in project.godot. Everything in the game and the names of
## the downloads come from there. To rename the game, change it there, run extras/release/build.sh,
## and it says which texts (README and so on) still have the old one. Leave these alone:
## - the save folder (custom_user_dir_name in project.godot), or everybody loses their settings
## - the names inside the update zips (extras/release/build.sh), or old versions can't update

## The project on GitHub. Old addresses keep forwarding after a rename there.
const HOME := "https://github.com/OreoOverlord12/Project-Downtown"


static func title() -> String:
	return str(ProjectSettings.get_setting("application/config/name"))


static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))


## Betas are versions somebody picks in Settings to try out unfinished things. Their third number is 90
## or more: 0.9.90 is a beta on the way to 0.10.0. That way every game sees a beta as newer than any
## normal 0.9.x, and older than the finished 0.10.0. The buttons on GitHub check the number too.
static func is_beta(v := version()) -> bool:
	return int(v.get_slice(".", 2)) >= 90 if v.count(".") >= 2 else false


## For file names: "Project Downtown" -> "ProjectDowntown".
static func short() -> String:
	return title().replace(" ", "")


## Is this one of the project's tests and not a real game? Those start with --script, which finished
## copies of the game don't have. They get save files of their own, so that nobody loses anything.
static func testing() -> bool:
	return "--script" in OS.get_cmdline_args() or "-s" in OS.get_cmdline_args()
