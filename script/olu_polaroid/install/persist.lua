-- Insert immediately after the Inventory.Save definition in ox_inventory/modules/inventory/server.lua.
exports('PersistFilmInventory', function(playerId)
    if GetInvokingResource() ~= 'olu_polaroid' then return false end
    local inventory = Inventory(playerId)
    if not inventory or not inventory.player then return false end
    local ok, saved = pcall(Inventory.Save, inventory)
    if not ok or saved == false then
        inventory.changed = true
        print(('[ox_inventory] Could not persist camera inventory %s'):format(playerId))
        return false
    end
    return true
end)
