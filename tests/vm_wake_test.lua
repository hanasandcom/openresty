local state, connections, ready = 'starting', 0, false
local page
local vars = {host='demo.hanasand.com', vm_target='http://10.0.0.1:80', http_sec_fetch_dest='document', http_sec_fetch_mode='navigate'}
ngx = {var=vars, header={}, shared={vm_http_routes={get=function() return '1' end}}, HTTP_OK=200,
    req={get_method=function() return 'GET' end}, socket={tcp=function() return {
        settimeout=function() end, connect=function() return ready end, close=function() end
    } end}, say=function(value) page=page..value end, exit=function(code) assert(code==200) end}
package.loaded['cjson.safe']={encode=function() return '{}' end,decode=function() return {state=state} end}
package.loaded['resty.http']={new=function() return {set_timeout=function() end,request_uri=function()
    connections=connections+1
    return {status=200,body='{}'}
end} end}
local function check()
    page=''
    dofile('nginx/lua/vm_wake.lua')
    return page
end
vars.http_sec_fetch_dest='empty'
assert(check()=='' and connections==0)
vars.http_sec_fetch_dest='document'
ready=true
assert(check()=='' and connections==0)
ready=false
assert(check():find('Starting the instance') and ngx.status==503)
state='connecting'
assert(check():find('Connecting to the website'))
vars.cookie_hanasand_wake='20'
assert(not check():find('http%-equiv'))
state='unavailable'
assert(check()=='')
