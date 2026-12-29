local _, Project = ...
Project.Register("Retail", "NRF", function(_, NRF)
local B = NRF.Bars
function B.Profiles()
    local profiles = {}
    local library = B.Table(NRF.db.bars) and NRF.db.bars.library
    local shelf = B.Table(library) and library[NRF.RotationStore.Class()]
    if B.Table(shelf) then
        local current = NRF.RotationStore.Spec()
        for spec, profile in pairs(shelf) do
            if B.Number(spec) and B.Table(profile) and B.Table(profile.actions) then
                local label = B.Text(profile.specialization) and profile.specialization or tostring(spec)
                profiles[#profiles + 1] = {label = label, slots = profile.actions, spec = spec}
            end
        end
        table.sort(profiles, function(a, b)
            if a.spec == current then return b.spec ~= current end
            return b.spec ~= current and a.spec < b.spec
        end)
    end
    return profiles
end
end)
