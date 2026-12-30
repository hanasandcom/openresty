local http = require "resty.http"
local json = require "cjson.safe"
local targets = ngx.shared.vm_route_targets
local mcTargets = ngx.shared.vm_mc_route_targets
local apiUrl = os.getenv("VM_PORT_ROUTES_API_URL")
-- A graceful reload inherits the previous container's loopback default.
if not apiUrl or apiUrl == "http://127.0.0.1:8080/api/vms/internal/public-ports" then
    apiUrl = "http://127.0.0.1:3001/api/vms/internal/public-ports"
end
local syncToken = os.getenv("VM_PORT_ROUTE_TOKEN") or ""
local mcApiUrl = os.getenv("VM_MINECRAFT_ROUTER_API_URL") or "http://127.0.0.1:25567"
local resolver = require "vm_route_resolver"
local routeStore = require "vm_route_store"

local staticFile = io.open("/usr/local/openresty/nginx/conf/minecraft-routes-seed.json", "r")
local staticRoutes = staticFile and json.decode(staticFile:read("*a")) or nil
if staticFile then staticFile:close() end
local staticMinecraft = staticRoutes and staticRoutes.mappings or {}

local function request(uri, method, body)
    local client = http.new()
    client:set_timeout(1500)
    local response, err = client:request_uri(mcApiUrl .. uri, {
        method = method,
        body = body,
        headers = body and { ["Content-Type"] = "application/json" } or nil,
    })
    if not response then return nil, err end
    return response
end

local function updateMcRoute(hostname, backend, currentBackend)
    if currentBackend == nil then
        local existing, getErr = request("/routes", "GET")
        if not existing or existing.status ~= 200 then return nil, getErr or (existing and existing.status) end
        local routes = json.decode(existing.body)
        local route = type(routes) == "table" and routes[hostname] or nil
        currentBackend = type(route) == "table" and route.backend or nil
    end
    if currentBackend == backend then
        routeStore.safeSet(mcTargets, hostname, backend, "Minecraft cache", ngx.log)
        return true
    end
    if currentBackend then
        local deleted, deleteErr = request("/routes/" .. ngx.escape_uri(hostname), "DELETE")
        if not deleted or (deleted.status ~= 200 and deleted.status ~= 204 and deleted.status ~= 404) then
            return nil, deleteErr or (deleted and deleted.status)
        end
    end
    local response, err = request("/routes", "POST", json.encode({ serverAddress = hostname, backend = backend }))
    if not response or response.status < 200 or response.status >= 300 then
        return nil, err or (response and response.status)
    end
    routeStore.safeSet(mcTargets, hostname, backend, "Minecraft cache", ngx.log)
    return true
end

local function removeMcRoute(hostname)
    local response, err = request("/routes/" .. ngx.escape_uri(hostname), "DELETE")
    if not response or (response.status ~= 200 and response.status ~= 204 and response.status ~= 404) then
        ngx.log(ngx.WARN, "Unable to remove stale VM Minecraft route ", hostname, ": ", err or (response and response.status))
        return
    end
    mcTargets:delete(hostname)
end

local function reconcileMcRoutes(vmTargets, minecraftRoutes)
    local response, err = request("/routes", "GET")
    if not response or response.status ~= 200 then
        ngx.log(ngx.WARN, "Unable to inspect Minecraft routes for VM cleanup: ", err or (response and response.status))
        return
    end
    local routes = json.decode(response.body)
    if type(routes) ~= "table" then
        ngx.log(ngx.WARN, "Minecraft router returned invalid route data")
        return
    end
    for hostname, route in pairs(routes) do
        local host = type(hostname) == "string" and hostname:lower() or ""
        if host ~= "" and not staticMinecraft[host] then
            local portText, numericVmName = host:match("^(%d+)%-([a-z0-9][a-z0-9%-]*)%.hanasand%.com$")
            local expected = minecraftRoutes[host]
            if not expected and portText and vmTargets[numericVmName] then
                expected = vmTargets[numericVmName] .. ":" .. portText
            end
            local backend = type(route) == "table" and route.backend or nil
            if expected and backend ~= expected then
                local ok, updateErr = updateMcRoute(host, expected, backend)
                if not ok then ngx.log(ngx.WARN, "Unable to refresh VM Minecraft route ", host, ": ", updateErr) end
            elseif expected then
                routeStore.safeSet(mcTargets, host, expected, "Minecraft cache", ngx.log)
            elseif mcTargets:get(host) then
                removeMcRoute(host)
            end
        end
    end
    for hostname, backend in pairs(minecraftRoutes) do
        if not staticMinecraft[hostname] and not routes[hostname] then
            local ok, updateErr = updateMcRoute(hostname, backend, false)
            if not ok then
                ngx.log(ngx.WARN, "Unable to create VM Minecraft route ", hostname, ": ", updateErr)
            end
        end
    end
end

local function refresh(premature)
    if premature then return end
    local client = http.new()
    client:set_timeout(2500)
    local response, err = client:request_uri(apiUrl, {
        method = "GET",
        headers = { Authorization = "Bearer " .. syncToken },
    })
    if not response or response.status ~= 200 then
        ngx.log(ngx.WARN, "VM route refresh failed: ", err or (response and response.status))
        return
    end

    local routes = json.decode(response.body)
    if type(routes) ~= "table" then
        ngx.log(ngx.WARN, "VM route refresh returned invalid JSON")
        return
    end

    local nextTargets = {}
    local nextVmTargets = {}
    local nextMinecraftRoutes = {}
    local vmNames = {}
    for _, route in ipairs(routes) do
        local vmName = type(route.vmName) == "string" and route.vmName:lower() or ""
        local hostname = type(route.hostname) == "string" and route.hostname:lower() or ""
        if not route.type and vmName:match("^[a-z0-9][a-z0-9%-]*$") and hostname == vmName .. ".hanasand.com" then
            vmNames[vmName] = true
        end
    end
    for _, route in ipairs(routes) do
        if type(route) ~= "table" then
            ngx.log(ngx.WARN, "VM route refresh contained a non-object route; retaining last good map")
            return
        end
        local vmName = type(route.vmName) == "string" and route.vmName:lower() or ""
        local hostname = type(route.hostname) == "string" and route.hostname:lower() or ""
        local ip = type(route.vmIp) == "string" and route.vmIp or ""
        if not route.type then
            if not vmName:match("^[a-z0-9][a-z0-9%-]*$") or hostname ~= vmName .. ".hanasand.com" or not resolver.validIp(ip) then
                ngx.log(ngx.WARN, "VM route refresh contained an invalid VM route; retaining last good map")
                return
            end
            nextTargets[vmName] = ip
            nextVmTargets[vmName] = ip
        elseif route.type == "tls" or route.type == "minecraft-java" or route.type == "http" then
            local serviceName = type(route.name) == "string" and route.name:lower() or ""
            local key = resolver.serviceKey(hostname, route.type)
            local port = tonumber(route.port)
            if not key or hostname ~= serviceName .. ".hanasand.com" or vmNames[serviceName]
                or not resolver.validServiceName(serviceName) or not vmName:match("^[a-z0-9][a-z0-9%-]*$")
                or not resolver.validIp(ip) or not resolver.validPort(port) or route.hostname ~= hostname then
                ngx.log(ngx.WARN, "VM route refresh contained an invalid service route; retaining last good map")
                return
            end
            nextTargets[key] = ip .. ":" .. math.floor(port)
            if route.type == "http" and type(route.domains) == "table" then
                for _, host in ipairs(route.domains) do
                    if type(host) == "string" and #host <= 240 and host:match("^[a-z0-9][a-z0-9.%-]*%.[a-z]+$")
                        and host ~= "pengeflyt.com" and not host:match("%.pengeflyt%.com$")
                        and host ~= "hanasand.com" and not host:match("%.hanasand%.com$") then
                        nextTargets["custom:" .. host] = "127.0.0.1:24445"
                    end
                end
            end
            if route.type == "minecraft-java" then
                nextMinecraftRoutes[hostname] = ip .. ":" .. math.floor(port)
                if port == 25565 then nextMinecraftRoutes[vmName .. ".hanasand.com"] = ip .. ":25565" end
            end
        elseif route.type == "tcp" or route.type == "udp" then
            if not resolver.validGamePortRoute(route, vmNames) then
                ngx.log(ngx.WARN, "VM route refresh contained an invalid game port; retaining last good map")
                return
            end
        else
            ngx.log(ngx.WARN, "VM route refresh contained an unknown route type; retaining last good map")
            return
        end
    end

    if not routeStore.replace(targets, nextTargets, "stream", ngx.log) then return end
    reconcileMcRoutes(nextVmTargets, nextMinecraftRoutes)
end

if ngx.worker.id() == 0 then
    local started, startErr = ngx.timer.at(0, refresh)
    if not started then ngx.log(ngx.ERR, "Unable to start initial VM route sync: ", startErr) end
    local ok, err = ngx.timer.every(5, refresh)
    if not ok then ngx.log(ngx.ERR, "Unable to start VM route sync: ", err) end
end

return {
    resolve = function(hostname, defaultPort, routeType)
        if routeType == "tls" and type(hostname) == "string" and #hostname <= 240 then
            local custom = targets:get("custom:" .. hostname:lower())
            if custom == "127.0.0.1:24445" then return custom end
        end
        return resolver.resolve(hostname, defaultPort, targets, routeType)
    end,
    updateMcRoute = updateMcRoute,
}
