hl.on("hyprland.start", function()
    hl.exec_cmd("@polkitAgent@/libexec/polkit-kde-authentication-agent-1")
end)

hl.window_rule({
    match  = { class = "nvim-editor" },
    float  = true,
    size   = "(monitor_w*0.6) (monitor_h*0.7)",
    center = true,
})
