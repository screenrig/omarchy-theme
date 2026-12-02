-- screenRIG: hard, quiet edges. Amber marks the one window that has focus;
-- every other edge is the surface tone. Radius 4 is the brand card radius.
local active_border_color = "rgba(F8B334ff)"
local inactive_border_color = "rgba(3D4B5Fff)"

hl.config({
  general = {
    border_size = 2,
    col = {
      active_border = active_border_color,
      inactive_border = inactive_border_color,
    },
  },

  decoration = {
    rounding = 4,
  },

  group = {
    col = {
      border_active = active_border_color,
      border_inactive = inactive_border_color,
    },
  },
})
