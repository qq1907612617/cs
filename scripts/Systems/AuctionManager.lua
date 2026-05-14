-- AuctionManager.lua - 拍卖行：公示期/竞价/一口价/流拍/手续费/搜索
local AuctionData = require "Config.AuctionData"
local PlayerData = require "Core.PlayerData"
local InventoryManager = require "Systems.InventoryManager"
local M = {}

local PUBLIC_SECONDS = 10 * 60
function M.InitNewCharacter(p) if not p then return end; p.auctionData=p.auctionData or {listings={},history={},bids={},mailbox={}} end
function M.EnsureData(p) if p then p.money=p.money or {}; M.InitNewCharacter(p) end end
local function now() return os.time() end
local function getSlotItem(slot) return slot and (slot.item or slot) end
local function clone(t) local r={}; for k,v in pairs(t or {}) do r[k]=type(v)=="table" and clone(v) or v end; return r end
function M.ProcessExpired(p)
    if not p then p=PlayerData.GetPlayer() end; if not p then return end; M.EnsureData(p); local changed=false
    for i=#p.auctionData.listings,1,-1 do local l=p.auctionData.listings[i]; if l.status=="active" and now()>l.expireAt then l.status="expired"; if l.highestBidder then l.status="sold"; p.money.silver=(p.money.silver or 0)+math.floor(l.currentBid*(1-AuctionData.TAX_RATE)); table.insert(p.auctionData.history,{type="bid_sold",listingId=l.id,price=l.currentBid,tax=math.floor(l.currentBid*AuctionData.TAX_RATE),time=now()}) else InventoryManager.AddItem(l.itemData,l.qty or 1); table.insert(p.auctionData.history,{type="expired",listingId=l.id,time=now()}) end; changed=true end end
    if changed then PlayerData.Save() end
end
function M.NormalizeListing(l,p) return {id=l.id,seller=l.seller or (p and p.name) or "玩家",itemName=l.itemName,itemType=l.itemType,category=l.category or l.itemType,price=l.buyoutPrice or l.startPrice,currentBid=l.currentBid or 0,highestBidder=l.highestBidder,quality=l.quality or "white",level=l.level or 1,status=l.status,publicUntil=l.publicUntil,expireAt=l.expireAt,_ref=l} end
function M.GetGlobalListings(category,page,pageSize,query,sortKey)
    page=page or 1; pageSize=pageSize or 20; local all={}
    for _,n in ipairs(AuctionData.NPC_LISTINGS or {}) do if (not category or category=="all" or n.category==category) and (not query or n.name:find(query,1,true)) then table.insert(all,{id=n.id,seller="系统",itemName=n.name,itemType=n.type,category=n.category,price=n.price,buyoutPrice=n.price,currentBid=0,quality=n.quality or "white",level=n.level,status="npc"}) end end
    local p=PlayerData.GetPlayer(); if p then M.ProcessExpired(p); for _,l in ipairs((p.auctionData or {}).listings or {}) do if l.status=="active" and (not category or category=="all" or l.category==category or l.itemType==category) and (not query or (l.itemName or ""):find(query,1,true)) then table.insert(all,M.NormalizeListing(l,p)) end end end
    local qr={orange=5,purple=4,blue=3,green=2,white=1}; table.sort(all,function(a,b) if sortKey=="price_asc" then return (a.price or 0)<(b.price or 0) elseif sortKey=="price_desc" then return (a.price or 0)>(b.price or 0) elseif sortKey=="time" then return (a.expireAt or math.huge)<(b.expireAt or math.huge) end; return (qr[a.quality] or 0)>(qr[b.quality] or 0) end)
    local out={}; for i=(page-1)*pageSize+1,math.min(page*pageSize,#all) do table.insert(out,all[i]) end; return out,math.ceil(#all/pageSize),#all
end
function M.ListItem(bagIndex,startPrice,buyoutPrice,durationHours)
    local p=PlayerData.GetPlayer(); if not p then return false,"无角色数据" end; M.EnsureData(p); startPrice=startPrice or buyoutPrice
    if (startPrice or 0)<AuctionData.MIN_PRICE then return false,"最低定价"..AuctionData.MIN_PRICE end
    if buyoutPrice and buyoutPrice<startPrice then return false,"一口价不能低于起拍价" end
    local active=0; for _,l in ipairs(p.auctionData.listings) do if l.status=="active" then active=active+1 end end; if active>=AuctionData.MAX_LISTINGS then return false,"上架已达上限("..AuctionData.MAX_LISTINGS..")" end
    if (p.money.silver or 0)<AuctionData.LIST_FEE then return false,"银元宝不足，需上架费"..AuctionData.LIST_FEE end
    local slot=p.bag[bagIndex]; local item=getSlotItem(slot); if not item then return false,"物品不存在" end; local qty=slot.qty or item.count or 1; table.remove(p.bag,bagIndex); p.money.silver=(p.money.silver or 0)-AuctionData.LIST_FEE
    local id="auc_"..now().."_"..math.random(1000,9999); table.insert(p.auctionData.listings,{id=id,seller=p.name,itemData=clone(item),qty=qty,itemName=item.name or item.id or "未知",itemType=item.type or "other",category=item.category or item.type or "other",startPrice=startPrice,buyoutPrice=buyoutPrice,currentBid=0,highestBidder=nil,quality=item.quality or "white",level=item.level or 1,status="active",listedAt=now(),publicUntil=now()+PUBLIC_SECONDS,expireAt=now()+(durationHours or AuctionData.LISTING_DURATION)*3600,bids={}})
    PlayerData.Save(); return true,"上架成功，公示期"..math.floor(PUBLIC_SECONDS/60).."分钟"
end
function M.FindListing(id) local p=PlayerData.GetPlayer(); if not p then return nil,nil end; M.EnsureData(p); for i,l in ipairs(p.auctionData.listings) do if l.id==id or "player_"..l.id==id then return l,p,i end end end
function M.UnlistItem(id) local l,p,i=M.FindListing(id); if not l then return false,"未找到该上架记录" end; if l.status~="active" then return false,"该物品不可下架" end; if l.currentBid and l.currentBid>0 then return false,"已有竞价，不能下架" end; InventoryManager.AddItem(l.itemData,l.qty or 1); table.remove(p.auctionData.listings,i); PlayerData.Save(); return true,"下架成功！物品已返回背包" end
function M.GetMinNextBid(l) return math.max((l.currentBid and l.currentBid>0) and l.currentBid or l.startPrice, ((l.currentBid or l.startPrice) + math.max(AuctionData.MIN_BID_RAISE,math.floor((l.currentBid or l.startPrice)*AuctionData.MIN_BID_RAISE_RATE)))) end
function M.BidItem(id,amount,bidderName)
    local l,p=M.FindListing(id); if not l then return false,"拍品不存在" end; if l.status~="active" then return false,"拍品已结束" end; if now()<l.publicUntil then return false,"公示期内不可竞价" end; if now()>l.expireAt then M.ProcessExpired(p); return false,"拍品已流拍" end
    amount=math.floor(amount or 0); if amount<M.GetMinNextBid(l) then return false,"出价不足，至少"..M.GetMinNextBid(l) end; if (p.money.silver or 0)<amount then return false,"银元宝不足" end
    if l.highestBidder then p.money.silver=(p.money.silver or 0)+(l.currentBid or 0); table.insert(p.auctionData.history,{type="refund_bid",listingId=l.id,price=l.currentBid,bidder=l.highestBidder,time=now()}) end
    p.money.silver=p.money.silver-amount; l.currentBid=amount; l.highestBidder=bidderName or p.name; table.insert(l.bids,{bidder=l.highestBidder,price=amount,time=now()}); PlayerData.Save(); return true,"竞价成功"
end
function M.BuyItem(ref)
    local id=type(ref)=="table" and (ref.id or (ref._ref and ref._ref.id)) or ref; local l,p=M.FindListing(id)
    if not l and type(ref)=="table" and not ref._ref then l=ref; p=PlayerData.GetPlayer() end; if not p then return false,"无角色数据" end; M.EnsureData(p)
    if not l then return false,"物品已售出" end; local price=l.buyoutPrice or l.price; if not price then return false,"该拍品未设置一口价" end; if l.status and l.status~="active" and l.status~="npc" then return false,"拍品已结束" end; if l.publicUntil and now()<l.publicUntil then return false,"公示期内不可购买" end
    if (p.money.silver or 0)<price then return false,"银元宝不足" end; p.money.silver=(p.money.silver or 0)-price
    local item=l.itemData or {id="bought_"..now(),name=l.itemName,type=l.itemType,count=1,quality=l.quality}; local ok,msg=InventoryManager.AddItem(item,l.qty or 1); if not ok then p.money.silver=(p.money.silver or 0)+price; return false,msg or "背包已满" end
    if l.id and l.status=="active" then l.status="sold"; l.soldAt=now(); l.soldPrice=price; local tax=math.floor(price*AuctionData.TAX_RATE); table.insert(p.auctionData.history,{type="buyout",listingId=l.id,price=price,tax=tax,time=now()}) end; PlayerData.Save(); return true,"购买成功！花费"..price.."银元宝"
end
function M.Search(query,category,page,pageSize) return M.GetGlobalListings(category,page,pageSize,query) end
return M
