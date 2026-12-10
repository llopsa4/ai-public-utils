using System.Collections.Generic;

namespace CampFire.Render;

/// <summary>The pure part of the interface surfaces (src/render/uiLogic.ts): which frame a surface shows.</summary>
public static class UiLogic
{
    /// <summary>The manifest key of each surface kind: panel, button, bar.</summary>
    public static readonly Dictionary<string, string> Key = new()
    {
        ["panel"] = "ui_panel", ["button"] = "ui_button", ["bar"] = "ui_bar_frame",
    };

    /// <summary>
    /// The frame a surface shows for a look (normal, active, disabled) and pointer state: a button has four states, the rest
    /// one.
    /// </summary>
    public static string SurfaceFrame(string kind, string look, bool over, bool down)
    {
        if (kind != "button") return Key[kind];
        string state = look == "disabled" ? "disabled" : look == "active" || down ? "pressed" : over ? "hover" : "normal";
        return $"ui_button/{state}";
    }
}
