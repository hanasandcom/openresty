local encoded, callback, response
local previous = os.getenv
os.getenv = function(name)
    if name == "VM_PORT_ROUTE_TOKEN" then return "fixture" end
    return previous(name)
end
package.loaded["cjson.safe"] = {encode=function(batch) encoded=batch; return "payload" end}
package.loaded["resty.http"] = {new=function() return {
    set_timeout=function(_,timeout) assert(timeout == 1500) end,
    request_uri=function(_,url,opts)
        assert(url == "http://127.0.0.1:3001/api/vms/internal/application-traffic")
        assert(opts.headers.Authorization == "Bearer fixture")
        response=opts
        return {status=204}
    end
} end}
local inputs, clock = {}, 1767225600
ngx = {
    timer={at=function(_,cb) assert(not callback); callback=cb; return true end},
    shared={vm_http_routes={get=function(_,host)
        if host=="shop.hanasand.com" then return "http://10.2.3.4:8080" end
    end}},
    now=function() return clock end,
    hmac_sha1=function(token,input)
        assert(token=="fixture")
        inputs[#inputs+1]=input
        return string.rep("a",20)
    end,
    var={host="missing.hanasand.com", remote_addr="192.0.2.1", request_time="0.123", status="503", body_bytes_sent="1536",
        upstream_addr="10.2.3.4:8080",uri="/private/path", http_user_agent="sensitive"}
}
local collect=dofile("nginx/lua/application_traffic.lua")
collect()
assert(not callback)
ngx.var.host="shop.hanasand.com"
ngx.var.upstream_addr="10.2.3.4:9090"
collect()
assert(not callback)
ngx.var.upstream_addr="10.2.3.4:8080"
collect()
clock=clock+86400
for i=1,200 do collect() end
assert(callback and not encoded and inputs[1]~=inputs[2])
callback(false)
assert(#encoded==100 and response.body=="payload")
local item=encoded[1]
assert(item.host=="shop.hanasand.com" and item.backend=="10.2.3.4:8080")
assert(item.bytes==1536 and item.ms==123 and item.status==503)
assert(#item.visitor==40 and not item.ip and not item.uri and not item.path and not item.user_agent)
