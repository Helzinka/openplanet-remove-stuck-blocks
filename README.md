# Remove Stuck Blocks

An [Openplanet](https://openplanet.dev) plugin for ManiaPlanet 4 and Trackmania (2020). It lists the blocks of the map
you are editing and deletes the ones the eraser cannot reach.

```
Search [__________] [Clear]
Show: (•) All  ( ) Custom  ( ) Game
[Refresh] [Undo]
12 block types, 85 blocks (1204 hidden)
------------------------------------------------
[+ 9] [Delete all]   clipRemove3      x9
[Target] [Delete]    StadiumBase      <31, 9, 32>
```

## Installation

1. Download this repository (**Code > Download ZIP**).
2. Create a `RemoveStuckBlocks` folder in the plugins folder of your game and put `info.toml` and the `.as` files in it:
   - ManiaPlanet 4: `%USERPROFILE%\Openplanet4\Plugins`
   - Trackmania: `%USERPROFILE%\OpenplanetNext\Plugins`
3. The plugin is not signed, so set Openplanet's signature mode to **Developer**.
4. Load the plugin from the Openplanet **Developer** menu, or restart the game.

On Trackmania, your account needs access to the advanced map editor.

Version 1.2.0 was tested in game on ManiaPlanet 4. It has not been tested on Trackmania yet.

## Usage

1. Save a copy of your map.
2. Open the map in the editor, then open **Remove Stuck Blocks** from the Openplanet menu.
3. Find the block with the search field or the *Show* choices. A type with several blocks is a single row: click `+` to
   see each block.
4. Click **Target** to move the camera to the block, then **Delete**. **Delete all** deletes every block of a type.

**Undo** is the editor's own undo: it reverts the last change made to the map, whatever made it.

## Limitations

- When the game refuses to delete a block, the plugin clears its whole grid square. Other blocks on that square can be
  deleted too.
- Items placed on a deleted block are deleted with it.
- The game may still refuse to delete some blocks, such as road clips (`StadiumRoadMainClip`). Trying to delete many
  of them at once can slow the game down for a moment.
- Terrain and free blocks are not listed.
- Types with more than 200 blocks are hidden. You can change this limit in the plugin settings.
- Targeted blocks are highlighted on Trackmania only.

## Source files

| File | Content |
| --- | --- |
| `Main.as` | Window and settings |
| `BlockList.as` | Reading, grouping and filtering blocks |
| `Actions.as` | Target, delete and undo |
| `Editor.as` | Access to the map editor |

## License

[MIT](LICENSE)
