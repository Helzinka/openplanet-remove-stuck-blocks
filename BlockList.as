// ManiaPlanet 4 crashes when map blocks are read through their ManiaScript fields (PluginMapType.Blocks,
// BlockModel, Dir, Coord). Only use Challenge.Blocks, BlockInfo, BlockDir and CoordX/Y/Z.

const string CustomSuffix = "_CustomBlock";
const string FileSuffix = ".Block.Gbx";

enum BlockKind
{
    All,
    Custom,
    Game
}

// Identifies a block without keeping a handle to it: undo recreates blocks, and a stale handle crashes the game.
class BlockRef
{
    string Name;
    int3 Coord;
    CGameEditorPluginMap::ECardinalDirections Dir;
    bool Ghost;

    BlockRef(CGameCtnBlock@ block, const string &in name)
    {
        Name = name;
        Coord = int3(int(block.CoordX), int(block.CoordY), int(block.CoordZ));
        Dir = DirOf(block);
        Ghost = IsGhost(block);
    }

    bool Matches(CGameCtnBlock@ block)
    {
        return block !is null
            && int(block.CoordX) == Coord.x
            && int(block.CoordZ) == Coord.z
            && int(block.CoordY) == Coord.y
            && DirOf(block) == Dir
            && IsGhost(block) == Ghost
            && NameOf(block) == Name;
    }
}

class BlockType
{
    string Name;
    string DisplayName;
    bool Custom;
    bool Listed;
    BlockRef@[] Blocks;

    BlockType(const string &in name, CGameCtnBlockInfo@ model)
    {
        Name = name;
        Custom = name.EndsWith(CustomSuffix);
        Listed = !IsTerrain(model) && (Custom || !IsClip(model));
        DisplayName = WithoutSuffix(WithoutSuffix(name, CustomSuffix), FileSuffix);
    }
}

// A row without a block is the header of a type that has several blocks.
class Row
{
    BlockType@ Type;
    BlockRef@ Block;
    uint Number;

    Row(BlockType@ type, BlockRef@ block, uint number)
    {
        @Type = type;
        @Block = block;
        Number = number;
    }
}

BlockType@[] g_types;
Row@[] g_rows;
dictionary g_expanded;
string g_filter;
string g_status;
string g_summary;

bool g_listDirty = true;
bool g_rowsDirty = true;
uint g_lastCount = 0;
int g_lastMaxPerType = 0;
BlockKind g_lastKind = BlockKind::All;
uint g_unlistedBlocks = 0;

string WithoutSuffix(const string &in text, const string &in suffix)
{
    if (!text.EndsWith(suffix)) return text;
    return text.SubStr(0, text.Length - suffix.Length);
}

string NameOf(CGameCtnBlock@ block)
{
    auto model = block.BlockInfo;
    return model is null ? "(no model)" : string(model.IdName);
}

CGameEditorPluginMap::ECardinalDirections DirOf(CGameCtnBlock@ block)
{
    return CGameEditorPluginMap::ECardinalDirections(int(block.BlockDir));
}

bool IsGhost(CGameCtnBlock@ block)
{
#if TMNEXT
    return block.IsGhostBlock();
#else
    return false;
#endif
}

// Free blocks (Trackmania 2020) have no grid position, so the editor cannot remove them by coordinates.
bool IsFree(CGameCtnBlock@ block)
{
    return int(block.CoordX) < 0;
}

bool IsTerrain(CGameCtnBlockInfo@ model)
{
    return cast<CGameCtnBlockInfoFlat>(model) !is null
        || cast<CGameCtnBlockInfoFrontier>(model) !is null
        || cast<CGameCtnBlockInfoTransition>(model) !is null;
}

// The game creates clips to join blocks and always refuses to delete them. Each attempt freezes the editor.
bool IsClip(CGameCtnBlockInfo@ model)
{
    return cast<CGameCtnBlockInfoClip>(model) !is null;
}

void UpdateList()
{
    if (g_listDirty || BlockCount() != g_lastCount) ReadBlocks();
    if (g_rowsDirty || S_MaxPerType != g_lastMaxPerType || S_Kind != g_lastKind) BuildRows();
}

void ForgetMap()
{
    g_windowOpen = false;
    g_listDirty = true;
    g_status = "";
    g_targetShown = false;
    g_deleting = false;
}

void ReadBlocks()
{
    auto map = GetMap();
    if (map is null) return;
    g_listDirty = false;
    g_rowsDirty = true;
    g_lastCount = map.Blocks.Length;
    g_types.RemoveRange(0, g_types.Length);
    g_unlistedBlocks = 0;

    dictionary typesByName;
    for (uint i = 0; i < map.Blocks.Length; i++) {
        auto block = map.Blocks[i];
        if (block is null) continue;
        if (IsFree(block)) {
            g_unlistedBlocks++;
            continue;
        }

        BlockType@ type;
        string name = NameOf(block);
        if (!typesByName.Get(name, @type)) {
            @type = BlockType(name, block.BlockInfo);
            typesByName.Set(name, @type);
            if (type.Listed) g_types.InsertLast(type);
        }

        if (type.Listed) type.Blocks.InsertLast(BlockRef(block, name));
        else g_unlistedBlocks++;
    }
}

void BuildRows()
{
    g_rowsDirty = false;
    g_lastMaxPerType = S_MaxPerType;
    g_lastKind = S_Kind;
    g_rows.RemoveRange(0, g_rows.Length);

    string filter = g_filter.Trim().ToLower();
    uint types = 0;
    uint blocks = 0;
    uint hidden = g_unlistedBlocks;
    for (uint i = 0; i < g_types.Length; i++) {
        auto type = g_types[i];
        if (!IsWantedKind(type) || int(type.Blocks.Length) > S_MaxPerType) {
            hidden += type.Blocks.Length;
            continue;
        }
        types++;
        blocks += type.Blocks.Length;
        if (filter == "" || type.DisplayName.ToLower().Contains(filter)) AddRows(type);
    }
    g_summary = types + " block types, " + blocks + " blocks (" + hidden + " hidden)";
}

void AddRows(BlockType@ type)
{
    if (type.Blocks.Length == 1) {
        g_rows.InsertLast(Row(type, type.Blocks[0], 0));
        return;
    }

    g_rows.InsertLast(Row(type, null, 0));
    if (!IsExpanded(type.Name)) return;
    for (uint i = 0; i < type.Blocks.Length; i++) {
        g_rows.InsertLast(Row(type, type.Blocks[i], i + 1));
    }
}

bool IsWantedKind(BlockType@ type)
{
    return S_Kind == BlockKind::All || type.Custom == (S_Kind == BlockKind::Custom);
}

void SetFilter(const string &in filter)
{
    g_filter = filter;
    g_status = "";
    g_rowsDirty = true;
}

bool IsExpanded(const string &in name)
{
    return g_expanded.Exists(name);
}

void ToggleExpanded(const string &in name)
{
    if (IsExpanded(name)) g_expanded.Delete(name);
    else g_expanded.Set(name, true);
    g_rowsDirty = true;
}
