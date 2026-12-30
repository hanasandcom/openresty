-- At most one in-flight and one queued batch per worker. Never block the
-- original response, persist request paths, or replay an uncertain write.
local json = require "cjson.safe"
local http = require "resty.http"
local token = os.getenv("VM_PORT_ROUTE_TOKEN") or ""
local endpoint = "http://127.0.0.1:3001/api/vms/internal/application-traffic"
local queue, scheduled = {}, false
local flush
local function schedule()
    if scheduled or #queue == 0 then return end
    scheduled = true
    if not ngx.timer.at(1, flush) then
        scheduled, queue = false, {}
    end
end
local function send(batch)
    local client = http.new()
    client:set_timeout(1500)
    local response = client:request_uri(endpoint, {
        method = "POST", body = json.encode(batch),
        headers = {Authorization = "Bearer " .. token, ["Content-Type"] = "application/json"}
    })
    if not response or response.status ~= 204 then ngx.log(ngx.WARN, "Application traffic batch unavailable") end
end
flush = function(premature)
    if premature then return end
    local batch = queue
    queue = {}
    pcall(send, batch)
    scheduled = false
    schedule()
end
local function hex(c) return string.format("%02x", string.byte(c)) end
local function visitor(host, at)
    local addr = ngx.var.remote_addr
    if not addr or addr == "" or addr == "127.0.0.1" or addr == "::1" then return json.null end
    local scope = "app-visitor:" .. math.floor(at / 86400000) .. ":" .. host .. ":"
    return (ngx.hmac_sha1(token, scope .. addr):gsub(".", hex))
end
return function()
    if token == "" or #queue >= 100 then return end
    local host = ngx.var.host
    if not host or not host:match("^[a-z0-9%-]+%.hanasand%.com$") then return end
    local backend = ngx.var.upstream_addr
    if not backend or not backend:match("^%d+%.%d+%.%d+%.%d+:%d+$")
        or ngx.shared.vm_http_routes:get(host) ~= "http://" .. backend then return end
    local at = math.floor(ngx.now() * 1000)
    local status = tonumber(ngx.var.status)
    local ms = math.floor((tonumber(ngx.var.request_time) or 0) * 1000 + 0.5)
    if not status or status < 100 or status > 599 or ms > 86400000 then return end
    queue[#queue+1] = {
        host = host, backend = backend, at = at, ms = ms, status = status,
        bytes = tonumber(ngx.var.body_bytes_sent) or 0, visitor = visitor(host, at)
    }
    schedule()
end
