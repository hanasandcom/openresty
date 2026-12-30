-- Only explicit document navigations on opted-in public HTTP service names.
local host = ngx.var.host:lower()
local route = ngx.shared.vm_http_routes:get("wake:" .. host)
if not route or ngx.req.get_method() ~= "GET" or ngx.var.http_sec_fetch_dest ~= "document"
    or ngx.var.http_sec_fetch_mode ~= "navigate" or ngx.var.http_purpose or ngx.var.http_sec_purpose then return end

local address, port = ngx.var.vm_target:match("^http://([%d%.]+):(%d+)$")
if not address then return end
local socket = ngx.socket.tcp()
socket:settimeout(400)
if socket:connect(address, tonumber(port)) then
    socket:close()
    return
end

local url = os.getenv("VM_PORT_ROUTES_API_URL")
if not url or url == "http://127.0.0.1:8080/api/vms/internal/public-ports" then
    url = "http://127.0.0.1:3001/api/vms/internal/public-ports"
end
local json = require "cjson.safe"
local client = require("resty.http").new()
client:set_timeout(3500)
local response = client:request_uri(url .. "/wake", {
    method = "POST", body = json.encode({ hostname = host, route = route }),
    headers = { Authorization = "Bearer " .. (os.getenv("VM_PORT_ROUTE_TOKEN") or ""), ["Content-Type"] = "application/json" }
})
if not response or response.status ~= 200 then return end
local state = (json.decode(response.body) or {}).state
if state ~= "starting" and state ~= "connecting" then return end

local count = tonumber(ngx.var.cookie_hanasand_wake) or 0
if count < 0 or count > 20 then count = 20 end
local timeout = count >= 20
local title = timeout and "Still waiting for the website" or
    (state == "starting" and "Starting the instance" or "Connecting to the website")
ngx.status = 503
ngx.header["Content-Type"] = "text/html; charset=utf-8"
ngx.header["Cache-Control"] = "no-store"
ngx.header["Retry-After"] = "3"
ngx.header["Set-Cookie"] = "hanasand_wake=" .. (count+1) .. "; Max-Age=12; Secure; HttpOnly; SameSite=Lax; Path=/"
ngx.header["Content-Security-Policy"] = "default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'"
ngx.say([[<!doctype html><html lang="en"><meta name="viewport" content="width=device-width,initial-scale=1">]])
if not timeout then ngx.say([[<meta http-equiv="refresh" content="3">]]) end
ngx.say("<title>" .. title .. "</title>")
ngx.say([[<style>
body{background:#0b0c0b;color:#f3f4ef;margin:0;display:grid;place-items:center;min-height:100svh;font:15px system-ui}
main{width:min(84vw,26rem)}small,p{color:#aab0aa}h1{letter-spacing:-.04em;font-size:clamp(23px,5vw,30px)}
ol{display:flex;gap:6px;padding:0;list-style:none}li{height:4px;flex:1;border-radius:5px;background:#292c29}
.done{background:#89c5a0}.active{background:#88bff6;animation:pulse 1.4s ease-in-out infinite alternate}
@keyframes pulse{to{opacity:.4}}@media(prefers-reduced-motion:reduce){.active{animation:none}}
</style><main><small>Hanasand</small><h1>]] .. title .. [[</h1>]])
if timeout then
    ngx.say("<p>Refresh in a minute. If this continues, contact the site owner.</p>")
else
    local steps = state == "starting" and '<li class="active"></li><li></li>' or '<li class="done"></li><li class="active"></li>'
    ngx.say('<ol aria-hidden="true">' .. steps .. '<li></li></ol><p>This page will open automatically when ready.</p>')
end
ngx.say("</main></html>")
return ngx.exit(ngx.HTTP_OK)
