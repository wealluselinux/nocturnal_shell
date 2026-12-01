-- Nocturnal appearance: performance-tuned for low-RAM / integrated GPU
hl.config({
    general = {
        gaps_in = 4,
        gaps_out = 8,
        border_size = 1,
    },
    decoration = {
        rounding = 14,
        blur = {
            enabled = false,
            size = 4,
            passes = 2,
            noise = 0.02,
            vibrancy = 0.1,
            xray = false,
            new_optimizations = true,
        },
        shadow = { enabled = false },
    },
    animations = { enabled = false },
    misc = {
        disable_hyprland_logo = true,
    },
})

-- Float and center file picker dialogs
hl.window_rule({
    name = "kdialog-popup",
    match = { class = ".*kdialog.*" },
    float = true,
    size = {860, 560},
    center = true,
})
