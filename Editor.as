CGameCtnEditorFree@ GetEditor()
{
    return cast<CGameCtnEditorFree>(GetApp().Editor);
}

bool IsUsable(CGameCtnEditorFree@ editor)
{
    if (editor is null || editor.PluginMapType is null || editor.Challenge is null) return false;
#if TMNEXT
    return Permissions::OpenAdvancedMapEditor() && GetApp().CurrentPlayground is null;
#else
    return !editor.PluginMapType.IsSwitchedToPlayground;
#endif
}

CGameCtnChallenge@ GetMap()
{
    auto editor = GetEditor();
    if (editor is null) return null;
    return editor.Challenge;
}

uint BlockCount()
{
    auto map = GetMap();
    if (map is null) return 0;
    return map.Blocks.Length;
}

string CoordText(const int3 &in coord)
{
    return "<" + coord.x + ", " + coord.y + ", " + coord.z + ">";
}
