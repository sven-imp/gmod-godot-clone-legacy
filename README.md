# GMod Godot

An experimental, legacy Garry's Mod-inspired sandbox made in Godot 4.
This repository preserves an older version of the project and is provided as-is.

## Features

- First-person movement, sprinting, crouching, jumping, noclip, and a flashlight
- Physics props and ragdolls
- Physgun and gravity gun interactions
- Toolgun modes for welding, ropes, thrusters, balloons, dupe, color, and more
- Spawn menu with maps, props, weapons, and utility controls
- Crowbar and several Half-Life-inspired weapons
- `gm_construct` and `gm_flatgrass` maps
- Undo support, HUD notifications, and pause-menu controls
- Custom project icon
- Optional "Potato Mode" graphics setting for intentionally worse rendering

## Requirements

- Godot 4 with support for the project format used in `gmod-godot/project.godot`
- A graphics environment that supports Godot's Forward+ renderer

## Running the project

Open the `gmod-godot` directory as a project in the Godot editor, or run it from the
command line:

```sh
godot --path gmod-godot
```

Pre-exported Linux and Windows executables are also kept in `gmod-godot/`.
The Linux launcher is `GMod Godot.sh`; the Windows executable is
`GMod Godot.console.exe`.

## Controls

| Action | Control |
| --- | --- |
| Move | WASD |
| Jump | Space |
| Sprint | Shift |
| Crouch | Ctrl |
| Look | Mouse |
| Spawn menu | Q |
| Undo | Z |
| Noclip | V |
| Flashlight | F |
| Fire / use tool | Left mouse |
| Secondary action | Right mouse |
| Switch weapon or tool | 1-8, mouse wheel |
| Thruster fire | T |
| Pause menu | Esc |

The in-game pause menu contains a controls reference and settings for field of view,
mouse sensitivity, map selection, and restarting the current map.
