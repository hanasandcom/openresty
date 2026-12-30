pcall(function() require("application_traffic")() end)

if ngx.var.uri == "/api/traffic" then
    return
end

local cjson = require "cjson"

local log_data = {
    ip = ngx.var.remote_addr or "unknown",
    user_agent = ngx.var.http_user_agent or "unknown",
    domain = ngx.var.host or "unknown",
    path = ngx.var.uri or "/",
    method = ngx.var.request_method or "GET",
    referer = ngx.var.http_referer or "none",
    timestamp = math.floor(ngx.now() * 1000),
    request_time = (tonumber(ngx.var.request_time) or 0) * 1000,
    status = tonumber(ngx.var.status) or 0
}

local function post_traffic(premature, data)
    if premature then
        return
    end

    local http = require "resty.http"
    local httpc = http.new()
    httpc:set_timeout(1000)

    local options = {
        method = "POST",
        body = cjson.encode(data),
        headers = {
            ["Content-Type"] = "application/json",
            ["User-Agent"] = "Hanasand Traffic Logger 1.0",
        },
    }
    -- Only retry explicit queue refusals. A timed-out write may have committed.
    local res, err
    for attempt = 1, 3 do
        res, err = httpc:request_uri("http://127.0.0.1:4004/api/traffic", options)
        if not res or res.status ~= 503 or res.headers["Retry-After"] ~= "1" or attempt == 3 then
            break
        end
        ngx.sleep(1 + math.random() * 0.5)
    end
    if not res then
        ngx.log(ngx.DEBUG, "Traffic logger skipped: ", err)
    elseif res.status >= 400 then
        ngx.log(ngx.DEBUG, "Traffic logger upstream status ", res.status)
    end
end

local ok, err = ngx.timer.at(0, post_traffic, log_data)
if not ok then
    ngx.log(ngx.ERR, "Failed to schedule traffic logger: ", err)
end
