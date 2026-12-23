--!strict
-- Exactly-once developer product grants for MarketplaceService.ProcessReceipt.
-- The purchase id is recorded in the buyer's save in the same step as the grant (no yield
-- between them), so a retried receipt is recognised and never granted twice. Returns the
-- name of an Enum.ProductPurchaseDecision; the wiring maps it to the enum.

export type Receipt = { PurchaseId: string, PlayerId: number, ProductId: number }
export type Options = {
	-- ProductId -> product definition from the game spec.
	products: { [number]: any },
	-- The buyer's live save data, or nil if they are not in this server.
	getData: (userId: number) -> any,
	-- Applies the product to the save data without yielding. Returns false to retry later.
	grant: (userId: number, data: any, product: any) -> boolean,
	-- Optional: yields until the save holding `purchaseId` is persisted.
	confirmSaved: ((userId: number, purchaseId: string) -> boolean)?,
	historySize: number?,
}

local GRANTED, RETRY = "PurchaseGranted", "NotProcessedYet"

local Receipts = {}

function Receipts.new(options: Options): (receipt: Receipt) -> string
	local historySize = options.historySize or 100
	local inFlight: { [string]: boolean } = {}

	local function confirm(receipt: Receipt): string
		if
			options.confirmSaved and not options.confirmSaved(receipt.PlayerId, receipt.PurchaseId)
		then
			return RETRY
		end
		return GRANTED
	end

	local function process(receipt: Receipt): string
		local product = options.products[receipt.ProductId]
		local data = options.getData(receipt.PlayerId)
		if product == nil or data == nil then
			return RETRY
		end
		local history: { string } = data._purchases or {}
		data._purchases = history
		if table.find(history, receipt.PurchaseId) then
			return confirm(receipt)
		end
		if not options.grant(receipt.PlayerId, data, product) then
			return RETRY
		end
		table.insert(history, receipt.PurchaseId)
		while #history > historySize do
			table.remove(history, 1)
		end
		return confirm(receipt)
	end

	return function(receipt: Receipt): string
		-- Roblox can deliver the same receipt again while the first call is still yielding.
		if inFlight[receipt.PurchaseId] then
			return RETRY
		end
		inFlight[receipt.PurchaseId] = true
		local ok, result = pcall(process, receipt)
		inFlight[receipt.PurchaseId] = nil
		return if ok then result else RETRY
	end
end

return Receipts
