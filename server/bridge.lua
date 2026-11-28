Bridge = {}

local framework = Config.Framework
local ESX, QBCore

local function started(res)
    local s = GetResourceState(res)
    return s == 'started' or s == 'starting'
end

if framework == 'auto' then
    if started('qbx_core') then
        framework = 'qbx'
    elseif started('qb-core') then
        framework = 'qb'
    elseif started('es_extended') then
        framework = 'esx'
    else
        framework = 'standalone'
    end
end

Bridge.Framework = framework

if framework == 'esx' then
    ESX = exports['es_extended']:getSharedObject()
elseif framework == 'qb' then
    QBCore = exports['qb-core']:GetCoreObject()
end

local function getPlayer(src)
    if framework == 'esx' then
        return ESX.GetPlayerFromId(src)
    elseif framework == 'qbx' then
        return exports.qbx_core:GetPlayer(src)
    elseif framework == 'qb' then
        return QBCore.Functions.GetPlayer(src)
    end
end
Bridge.GetPlayer = getPlayer

local function getLicense(src)
    for _, id in ipairs(GetPlayerIdentifiers(src)) do
        if id:sub(1, 8) == 'license:' then return id end
    end
end

function Bridge.GetIdentifier(src)
    if framework == 'standalone' then return getLicense(src) end
    local p = getPlayer(src)
    if not p then return nil end
    if framework == 'esx' then return p.identifier end
    return p.PlayerData.citizenid
end

function Bridge.GetLicense(src)
    if framework == 'qb' or framework == 'qbx' then
        local p = getPlayer(src)
        if p and p.PlayerData.license then return p.PlayerData.license end
    end
    return getLicense(src)
end

function Bridge.GetSourceFromIdentifier(identifier)
    for _, sid in ipairs(GetPlayers()) do
        local src = tonumber(sid)
        if Bridge.GetIdentifier(src) == identifier then return src end
    end
end

function Bridge.GetJob(src)
    local p = getPlayer(src)
    if not p then return nil end
    if framework == 'esx' then return p.job and p.job.name end
    return p.PlayerData.job and p.PlayerData.job.name
end

function Bridge.GetMoney(src, account)
    local p = getPlayer(src)
    if not p then return 0 end
    if framework == 'esx' then
        if account == 'cash' then account = 'money' end
        local acc = p.getAccount(account)
        return acc and acc.money or 0
    end
    return p.PlayerData.money[account] or 0
end

local function removeFrom(src, p, account, amount)
    if framework == 'esx' then
        local acc = account == 'cash' and 'money' or account
        if (p.getAccount(acc) or { money = 0 }).money >= amount then
            p.removeAccountMoney(acc, amount, 'bs_garage')
            return true
        end
        return false
    end
    if (p.PlayerData.money[account] or 0) >= amount then
        return p.Functions.RemoveMoney(account, amount, 'bs_garage') ~= false
    end
    return false
end

function Bridge.RemoveMoney(src, amount)
    if amount <= 0 then return true end
    if framework == 'standalone' then return true end
    local p = getPlayer(src)
    if not p then return false end
    if removeFrom(src, p, Config.PayAccount, amount) then return true end
    if Config.PayFallbackCash and Config.PayAccount ~= 'cash' then
        return removeFrom(src, p, 'cash', amount)
    end
    return false
end

function Bridge.Notify(src, msg, ntype)
    TriggerClientEvent('bs_garage:notify', src, msg, ntype or 'info')
end
