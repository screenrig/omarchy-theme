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

-- The desktop's startup cover. Omarchy starts its shell by the name
-- omarchy-launch-shell once the config has loaded, with its own bin directory
-- first on PATH (default/hypr/envs.lua, loaded before this file). Where
-- boot/install-boot.sh has installed screenRIG's launcher, its directory goes
-- first instead, so the cover shows the screenRIG mark as a session starts.
-- Under any other theme, Omarchy's envs.lua puts its own directory first again.
-- Should anything here fail, PATH stays as Omarchy set it.
pcall(function()
  local dir = "/usr/local/lib/screenrig-splash/bin"
  local launcher = io.open(dir .. "/omarchy-launch-shell", "r")
  if not launcher then
    return
  end
  launcher:close()

  -- As envs.lua finds it: an unset or empty OMARCHY_PATH is the package's.
  local omarchy_path = os.getenv("OMARCHY_PATH")
  if omarchy_path == nil or omarchy_path == "" then
    omarchy_path = "/usr/share/omarchy"
  end
  local omarchy_bin = omarchy_path .. "/bin"

  local path = { dir, omarchy_bin }
  for entry in (os.getenv("PATH") or "/usr/local/bin:/usr/bin"):gmatch("[^:]+") do
    if entry ~= dir and entry ~= omarchy_bin then
      table.insert(path, entry)
    end
  end
  hl.env("PATH", table.concat(path, ":"))
end)
