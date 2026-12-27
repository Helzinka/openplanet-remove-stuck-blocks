bool g_windowOpen = false;

[Setting category="General" name="Hide block types with more blocks than this" min=1 max=5000]
int S_MaxPerType = 200;

[Setting category="General" name="Blocks to list"]
BlockKind S_Kind = BlockKind::All;

const string WindowTitle = "\\$f66" + Icons::TimesCircle + "\\$z Remove Stuck Blocks";
const float HueRed = 0.0f;
const float HueBlue = 0.6f;
const string FallbackWarning = "If the game refuses, its whole square is cleared: other blocks there can be deleted too.";

void RenderMenu()
{
    if (UI::MenuItem(WindowTitle, "", g_windowOpen)) {
        g_windowOpen = !g_windowOpen;
        if (!g_windowOpen) HideTarget();
    }
}

void Update(float dt)
{
    if (GetEditor() is null) ForgetMap();
}

void RenderInterface()
{
    auto editor = GetEditor();
    if (!g_windowOpen || !IsUsable(editor)) return;

    UI::SetNextWindowSize(560, 620, UI::Cond::FirstUseEver);
    if (UI::Begin(WindowTitle, g_windowOpen, UI::WindowFlags::NoCollapse)) {
        UI::BeginDisabled(g_deleting);
        RenderToolbar();
        if (!g_deleting) UpdateList();
        UI::TextWrapped("\\$9fd" + (g_status == "" ? g_summary : g_status));
        AddTooltip("Hidden blocks: terrain, free blocks, clips, types with more than " + S_MaxPerType + " blocks (see settings)\nand blocks excluded by the \"Show\" choice.");
        UI::Separator();
        RenderRows();
        UI::EndDisabled();
    }
    UI::End();
    if (!g_windowOpen) HideTarget();
}

void RenderToolbar()
{
    bool changed = false;
    string filter = UI::InputText("Search", g_filter, changed);
    if (changed) SetFilter(filter);
    UI::SameLine();
    if (UI::Button("Clear")) SetFilter("");

    UI::AlignTextToFramePadding();
    UI::Text("Show:");
    UI::SameLine();
    RenderKindButton("All", BlockKind::All);
    UI::SameLine();
    RenderKindButton("Custom", BlockKind::Custom);
    UI::SameLine();
    RenderKindButton("Game", BlockKind::Game);

    if (UI::Button("Refresh")) {
        g_status = "";
        g_listDirty = true;
        HideTarget();
    }
    UI::SameLine();
    if (UI::Button("Undo")) startnew(UndoLast);
    AddTooltip("Undoes the last change made in the editor, even if it was not made here.");
    UI::SameLine();
    UI::TextDisabled("Items placed on a deleted block are deleted too.");
}

void RenderKindButton(const string &in label, BlockKind kind)
{
    if (!UI::RadioButton(label, S_Kind == kind)) return;
    S_Kind = kind;
    g_status = "";
}

void RenderRows()
{
    int flags = UI::TableFlags::RowBg | UI::TableFlags::ScrollY | UI::TableFlags::SizingStretchProp;
    if (!UI::BeginTable("blocks", 3, flags)) return;

    UI::TableSetupColumn("Actions", UI::TableColumnFlags::WidthFixed, 160.0f);
    UI::TableSetupColumn("Block", UI::TableColumnFlags::WidthStretch);
    UI::TableSetupColumn("Position", UI::TableColumnFlags::WidthFixed, 110.0f);

    UI::ListClipper clipper(int(g_rows.Length));
    while (clipper.Step()) {
        for (int i = clipper.DisplayStart; i < clipper.DisplayEnd; i++) {
            UI::PushID(i);
            UI::TableNextRow();
            RenderRow(g_rows[i]);
            UI::PopID();
        }
    }
    UI::EndTable();
}

void RenderRow(Row@ row)
{
    UI::TableNextColumn();
    if (row.Block is null) RenderTypeButtons(row.Type);
    else RenderBlockButtons(row.Block);

    UI::TableNextColumn();
    UI::AlignTextToFramePadding();
    if (row.Block is null) UI::Text("\\$fd6" + row.Type.DisplayName);
    else if (row.Number == 0) UI::Text(row.Type.DisplayName);
    else UI::Text("\\$8ab      block " + row.Number);
    if (row.Type.Custom) AddTooltip(row.Type.Name);

    UI::TableNextColumn();
    UI::AlignTextToFramePadding();
    if (row.Block is null) UI::Text("\\$fd6x" + row.Type.Blocks.Length);
    else UI::Text("\\$8ab" + CoordText(row.Block.Coord));
}

void RenderTypeButtons(BlockType@ type)
{
    bool expanded = IsExpanded(type.Name);
    string label = (expanded ? "- " : "+ ") + type.Blocks.Length + "##expand";
    if (UI::ButtonColored(label, 0.0f, 0.0f, 0.35f)) ToggleExpanded(type.Name);
    AddTooltip(expanded ? "Hide the blocks of this type." : "Show each block of this type.");
    UI::SameLine();
    if (UI::ButtonColored("Delete all", HueRed)) startnew(DeleteType, type);
    AddTooltip("Deletes the " + type.Blocks.Length + " blocks of this type.\n" + FallbackWarning);
}

void RenderBlockButtons(BlockRef@ block)
{
    if (UI::ButtonColored("Target", HueBlue)) startnew(TargetBlock, block);
#if TMNEXT
    AddTooltip("Moves the camera to this block and highlights it.");
#else
    AddTooltip("Moves the camera to this block.");
#endif
    UI::SameLine();
    if (UI::ButtonColored("Delete", HueRed)) startnew(DeleteBlock, block);
    AddTooltip("Deletes this block.\n" + FallbackWarning);
}

void AddTooltip(const string &in text)
{
    if (UI::IsItemHovered()) UI::SetTooltip(text);
}

void OnDisabled()
{
    HideTarget();
}

void OnDestroyed()
{
    HideTarget();
}
