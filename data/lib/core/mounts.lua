local function readMountsXml()
    local filePath = "data/XML/mounts.xml"
    local file = io.open(filePath, "r")
    if not file then
        print("Error opening the file: " .. filePath)
        return nil
    end
    local content = file:read("*a")
    file:close()
    return content
end

function Game.getMountIdByClientId(clientId)
    local content = readMountsXml()
    if not content then
        return nil
    end
    
    for id, xmlClientId in content:gmatch('<mount id="(%d+)" clientid="(%d+)"') do
        if tonumber(xmlClientId) == clientId then
            return tonumber(id)
        end
    end
    
    return nil
end