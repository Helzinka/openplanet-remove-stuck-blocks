const uint64 MaxMsPerFrame = 15;

bool g_targetShown = false;
bool g_deleting = false;

CGameCtnBlock@ FindBlock(BlockRef@ target, uint &out count)
{
    count = 0;
    auto map = GetMap();
    if (map is null) return null;

    CGameCtnBlock@ found;
    for (uint i = 0; i < map.Blocks.Length; i++) {
        auto block = map.Blocks[i];
        if (!target.Matches(block)) continue;
        if (count == 0) @found = block;
        count++;
    }
    return found;
}

uint CountMatches(BlockRef@ target)
{
    uint count;
    FindBlock(target, count);
    return count;
}

// The return values of the game's removal functions are unreliable, so each attempt is checked against the map.
bool RemoveOne(CGameEditorPluginMap@ pmt, BlockRef@ target)
{
    uint before;
    auto block = FindBlock(target, before);
    if (block is null) return false;

    RemoveExact(pmt, block, target);
    if (CountMatches(target) < before) return true;

    pmt.RemoveBlock(target.Coord);
    if (CountMatches(target) < before) return true;

    // Clearing the whole square also removes custom blocks that the eraser misses.
    pmt.CopyPaste_ResetSelection();
    pmt.CopyPaste_AddOrSubSelection(target.Coord, target.Coord);
    pmt.CopyPaste_Remove();
    pmt.CopyPaste_ResetSelection();
    return CountMatches(target) < before;
}

void RemoveExact(CGameEditorPluginMap@ pmt, CGameCtnBlock@ block, BlockRef@ target)
{
    if (block.BlockInfo is null) return;
#if TMNEXT
    if (target.Ghost) {
        pmt.RemoveGhostBlock(block.BlockInfo, target.Coord, target.Dir);
        return;
    }
#endif
    pmt.RemoveBlockSafe(block.BlockInfo, target.Coord, target.Dir);
}

void DeleteBlock(ref@ data)
{
    auto target = cast<BlockRef>(data);
    auto editor = GetEditor();
    if (g_deleting || !IsUsable(editor)) return;

    uint countBefore = BlockCount();
    bool removed = RemoveOne(editor.PluginMapType, target);
    SaveUndoPoint(removed, countBefore);
    Finish((removed ? "Deleted: " : "The game refused to delete: ") + target.Name + " " + CoordText(target.Coord));
}

void DeleteType(ref@ data)
{
    if (g_deleting || !IsUsable(GetEditor())) return;
    g_deleting = true;
    DeleteAllOf(cast<BlockType>(data));
    g_deleting = false;
}

void DeleteAllOf(BlockType@ type)
{
    uint total = type.Blocks.Length;
    uint countBefore = BlockCount();
    uint removed = 0;
    uint64 frameStart = Time::Now;
    for (uint i = 0; i < total; i++) {
        if (Time::Now - frameStart > MaxMsPerFrame) {
            g_status = "Deleting " + type.DisplayName + ": " + i + "/" + total;
            yield();
            frameStart = Time::Now;
            if (!IsUsable(GetEditor())) break;
        }
        if (RemoveOne(GetEditor().PluginMapType, type.Blocks[i])) removed++;
    }

    if (!WaitForEditor()) return;
    SaveUndoPoint(removed > 0, countBefore);
    Finish(type.DisplayName + ": " + removed + "/" + total + " deleted");
}

// Test mode can interrupt a deletion: its undo point is saved once the player is back in the editor.
bool WaitForEditor()
{
    while (!IsUsable(GetEditor())) {
        if (GetEditor() is null) return false;
        yield();
    }
    return true;
}

// A refused deletion can still remove neighbouring blocks, which must be undoable too.
void SaveUndoPoint(bool removed, uint countBefore)
{
    if (removed || BlockCount() != countBefore) GetEditor().PluginMapType.AutoSave();
}

void UndoLast()
{
    auto editor = GetEditor();
    if (g_deleting || !IsUsable(editor)) return;
    Finish(editor.PluginMapType.Undo() ? "Undone" : "Nothing to undo");
}

void Finish(const string &in status)
{
    g_status = status;
    g_listDirty = true;
    HideTarget();
    print(status);
}

void TargetBlock(ref@ data)
{
    auto target = cast<BlockRef>(data);
    auto editor = GetEditor();
    if (g_deleting || !IsUsable(editor)) return;

    auto pmt = editor.PluginMapType;
    float squareSize = pmt.CollectionSquareSize;
    int groundY = int(pmt.CollectionGroundY);
    pmt.CameraTargetPosition = vec3(
        (target.Coord.x + 0.5f) * squareSize,
        (target.Coord.y - groundY + 0.5f) * pmt.CollectionSquareHeight,
        (target.Coord.z + 0.5f) * squareSize
    );
    pmt.CameraToTargetDistance = 4.0f * squareSize;

#if TMNEXT
    uint count;
    HighlightBlock(pmt, FindBlock(target, count), target.Coord);
#endif
    g_status = "Target: " + target.Name + " " + CoordText(target.Coord);
}

void HighlightBlock(CGameEditorPluginMap@ pmt, CGameCtnBlock@ block, const int3 &in coord)
{
    if (pmt.CustomSelectionCoords.Length > 0) {
        pmt.CustomSelectionCoords.RemoveRange(0, pmt.CustomSelectionCoords.Length);
    }
    AddSquare(pmt, coord);
    if (block !is null) {
        for (uint i = 0; i < block.BlockUnits.Length; i++) {
            auto unit = block.BlockUnits[i];
            if (unit !is null) AddSquare(pmt, UnitCoord(unit, coord));
        }
    }
    pmt.CustomSelectionRGB = vec3(1.0f, 0.8f, 0.1f);
    pmt.ShowCustomSelection();
    g_targetShown = true;
}

// Despite its name, AbsoluteOffset is sometimes relative to the block. A small offset on a block that is far
// from the map's corner can only be relative.
int3 UnitCoord(CGameCtnBlockUnit@ unit, const int3 &in coord)
{
    nat3 offset = unit.AbsoluteOffset;
    int3 square = int3(int(offset.x), int(offset.y), int(offset.z));
    bool small = Math::Abs(square.x) < 8 && Math::Abs(square.z) < 8;
    bool farFromCorner = coord.x >= 8 || coord.z >= 8;
    return small && farFromCorner ? coord + square : square;
}

void AddSquare(CGameEditorPluginMap@ pmt, const int3 &in coord)
{
    if (coord.x < 0 || coord.y < 0 || coord.z < 0) return;
    nat3 square = nat3(uint(coord.x), uint(coord.y), uint(coord.z));
    for (uint i = 0; i < pmt.CustomSelectionCoords.Length; i++) {
        nat3 known = pmt.CustomSelectionCoords[i];
        if (known.x == square.x && known.y == square.y && known.z == square.z) return;
    }
    pmt.CustomSelectionCoords.Add(square);
}

void HideTarget()
{
    if (!g_targetShown) return;
    g_targetShown = false;
    auto editor = GetEditor();
    if (editor !is null && editor.PluginMapType !is null) editor.PluginMapType.HideCustomSelection();
}
