--[[
	LootMaster History Tracking Module
	Tracks all loot distributions made through the addon
]]--

local LootMaster = LibStub("AceAddon-3.0"):GetAddon("LootMaster")
local isRu = (GetLocale and GetLocale() == "ruRU")

-- Initialize history storage in SavedVariables
function LootMaster:InitializeHistory()
	if not self.db.profile.lootHistory then
		self.db.profile.lootHistory = {}
	end
end

-- Save a loot distribution to history
function LootMaster:SaveLootHistory(itemLink, recipient, lootType, gp, looterName)
	if not self.db or not self.db.profile then
		return -- DB not initialized yet
	end
	
	if not self.db.profile.lootHistory then
		self:InitializeHistory()
	end
	
	-- Extract item info from link
	local itemName = itemLink:match("%[(.-)%]") or itemLink
	local itemLevel = 0
	
	-- Try to get item info if available
	local itemInfoName, _, _, itemInfoLevel = GetItemInfo(itemLink)
	if itemInfoName then
		itemName = itemInfoName
		itemLevel = itemInfoLevel or 0
	end
	
	-- Get recipient guild rank
	local recipientRank = ""
	if LootMasterML and LootMasterML.guildInfo and LootMasterML.guildInfo[recipient] then
		recipientRank = LootMasterML.guildInfo[recipient].rank or ""
	elseif self.guildInfo and self.guildInfo[recipient] then
		recipientRank = self.guildInfo[recipient].rank or ""
	end
	
	-- Detect current zone/instance
	local zoneName = GetRealZoneText() or GetZoneText() or ""
	
	-- Try to get instance info (WotLK 3.3.5a compatible)
	local inInstance, instanceType = IsInInstance()
	if inInstance and zoneName ~= "" then
		-- Try to detect raid size and difficulty
		if instanceType == "raid" then
			local raidSize = 0
			local numRaid = GetNumRaidMembers()
			if numRaid > 0 then
				raidSize = (numRaid <= 10) and 10 or 25
			elseif GetNumPartyMembers() > 0 then
				raidSize = 10
			end
			
			-- Try to detect difficulty (WotLK uses GetInstanceDifficulty)
			local difficulty = GetInstanceDifficulty()
			local difficultyStr = ""
			if difficulty == 1 then
				difficultyStr = "Normal"
			elseif difficulty == 2 then
				difficultyStr = "Heroic"
			end
			
			-- Format: "ZoneName 25" or "ZoneName 10 Heroic"
			if raidSize > 0 then
				if difficultyStr ~= "" then
					zoneName = format("%s %d %s", zoneName, raidSize, difficultyStr)
				else
					zoneName = format("%s %d", zoneName, raidSize)
				end
			elseif difficultyStr ~= "" then
				zoneName = format("%s %s", zoneName, difficultyStr)
			end
		elseif instanceType == "party" then
			-- 5-man instance
			local difficulty = GetInstanceDifficulty()
			if difficulty == 2 then
				zoneName = zoneName .. " Heroic"
			end
		end
	end
	
	-- Get current date/time
	-- WoW provides date() function, GetTime() returns seconds since epoch
	local timestamp = GetTime()
	local dateStr = date("%Y-%m-%d %H:%M:%S") or format("%d", timestamp)
	
	-- Get master looter name (who distributed the item)
	local mlName = looterName or UnitName("player")
	
	-- Create history entry
	local entry = {
		itemLink = itemLink,
		itemName = itemName,
		itemLevel = itemLevel or 0,
		recipient = recipient,
		recipientRank = recipientRank,
		zoneName = zoneName,
		dateStr = dateStr,
		timestamp = timestamp,
		mlName = mlName,
		lootType = lootType or LootMaster.LOOTTYPE.UNKNOWN,
		gp = gp or 0
	}
	
	table.insert(self.db.profile.lootHistory, entry)
	
	-- Keep only last 1000 entries to prevent memory issues
	if #self.db.profile.lootHistory > 1000 then
		table.remove(self.db.profile.lootHistory, 1)
	end
	
	self:Debug(format("Saved loot history: %s -> %s in %s", itemName or itemLink, recipient, zoneName))
end

-- Get filtered history
function LootMaster:GetFilteredHistory(filterRecipient, filterItem, filterZone, filterDate, filterLooter)
	local history = self.db.profile.lootHistory or {}
	local filtered = {}
	
	for i, entry in ipairs(history) do
		local match = true
		
		-- Filter by recipient (AND logic)
		if filterRecipient and filterRecipient ~= "" then
			if not entry.recipient:lower():find(filterRecipient:lower(), 1, true) then
				match = false
			end
		end
		
		-- Filter by item (AND logic)
		if match and filterItem and filterItem ~= "" then
			local itemNameLower = (entry.itemName or ""):lower()
			local itemLinkLower = (entry.itemLink or ""):lower()
			local filterLower = filterItem:lower()
			if not itemNameLower:find(filterLower, 1, true) and not itemLinkLower:find(filterLower, 1, true) then
				match = false
			end
		end
		
		-- Filter by zone/raid (AND logic)
		if match and filterZone and filterZone ~= "" then
			if not entry.zoneName:lower():find(filterZone:lower(), 1, true) then
				match = false
			end
		end
		
		-- Filter by date (AND logic)
		if match and filterDate and filterDate ~= "" then
			if not entry.dateStr:find(filterDate, 1, true) then
				match = false
			end
		end
		
		-- Filter by looter/master looter (AND logic)
		if match and filterLooter and filterLooter ~= "" then
			if not (entry.mlName or ""):lower():find(filterLooter:lower(), 1, true) then
				match = false
			end
		end
		
		-- Only add entry if all filters match (AND operation)
		if match then
			table.insert(filtered, entry)
		end
	end
	
	return filtered
end

-- Delete history entry by index
function LootMaster:DeleteHistoryEntry(index)
	if self.db.profile.lootHistory and self.db.profile.lootHistory[index] then
		table.remove(self.db.profile.lootHistory, index)
		return true
	end
	return false
end

-- Clear all history
function LootMaster:ClearHistory()
	self.db.profile.lootHistory = {}
end
