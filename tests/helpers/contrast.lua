-- WCAG 2 relative luminance, independent of the theme.
local function linear(color)
  local out = {}
  for i = 1, 3 do
    local v = tonumber(color:sub(2 * i, 2 * i + 1), 16) / 255
    out[i] = v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
  end
  return out
end

local function ratio(a, b)
  local function luminance(color)
    local c = linear(color)
    return 0.2126 * c[1] + 0.7152 * c[2] + 0.0722 * c[3]
  end
  local x, y = luminance(a), luminance(b)
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
end

return { linear = linear, ratio = ratio }
