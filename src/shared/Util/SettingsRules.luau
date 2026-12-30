--!strict
-- Checks settings, whether they come from a client or from a save.

local SettingsCatalog = require("../Config/SettingsCatalog")

local SettingsRules = {}

function SettingsRules.get(id: any): SettingsCatalog.Setting?
	for _, setting in SettingsCatalog do
		if setting.id == id then
			return setting
		end
	end
	return nil
end

function SettingsRules.isValid(id: any, value: any): boolean
	local setting = SettingsRules.get(id)
	if not setting then
		return false
	end
	if not setting.choices then
		return type(value) == "boolean"
	end
	for _, choice in setting.choices do
		if choice.value == value then
			return true
		end
	end
	return false
end

-- The saved value, or the default when there is none or it is no longer a choice.
function SettingsRules.read(
	saved: { [string]: SettingsCatalog.Value },
	id: string
): SettingsCatalog.Value
	local value = saved[id]
	if SettingsRules.isValid(id, value) then
		return value
	end
	return (SettingsRules.get(id) :: SettingsCatalog.Setting).default
end

return SettingsRules
