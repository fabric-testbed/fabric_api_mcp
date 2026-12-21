-- Admit a Vouch-authenticated user to Grafana only when their FABRIC Core API roles include
-- one of ALLOWED_ROLES. Runs after auth_request /validate, so the vouch cookie is valid.
-- Decisions are cached per cookie: allow/no-role for 5 minutes, Core API failures for 1 minute.
--
-- Copied from fabric-mcp-common/examples/grafana-behind-cilogon. Change it there first;
-- ALLOWED_ROLES is the one line a deployment is expected to edit.

local ALLOWED_ROLES = {
    ["facility-operators"] = true,
    ["facility-viewers"] = true,
}

local cookie = ngx.var.http_cookie or ""
if cookie == "" then
    return ngx.exit(ngx.HTTP_FORBIDDEN)
end

local cache = ngx.shared.role_cache
local cache_key = "role:" .. ngx.md5(cookie)
local cached = cache:get(cache_key)
if cached == "allow" then
    return
elseif cached == "deny" then
    return ngx.exit(ngx.HTTP_FORBIDDEN)
end

local cjson = require("cjson.safe")

local function deny(ttl, ...)
    ngx.log(ngx.WARN, "grafana role check denied: ", ...)
    cache:set(cache_key, "deny", ttl)
    return ngx.exit(ngx.HTTP_FORBIDDEN)
end

-- 1. Who is this? (the vouch cookie is forwarded to the Core API)
local res = ngx.location.capture("/_core_api_whoami")
if not res or res.status ~= 200 then
    return deny(60, "/whoami status=", res and res.status or "nil")
end
local whoami = cjson.decode(res.body)
local uuid = whoami and whoami.results and whoami.results[1] and whoami.results[1].uuid
if not uuid then
    return deny(60, "/whoami returned no uuid")
end

-- 2. Their roles.
local res2 = ngx.location.capture("/_core_api_people/" .. uuid .. "?as_self=true")
if not res2 or res2.status ~= 200 then
    return deny(60, "/people/", uuid, " status=", res2 and res2.status or "nil")
end
local people = cjson.decode(res2.body)
local person = people and people.results and people.results[1]
local roles = person and person.roles
if type(roles) ~= "table" then
    return deny(300, "no roles for ", uuid)
end

for _, role in ipairs(roles) do
    local name = type(role) == "table" and role.name or role
    if type(name) == "string" and ALLOWED_ROLES[name] then
        cache:set(cache_key, "allow", 300)
        return
    end
end

return deny(300, "user ", uuid, " has no allowed role")
