AuctionatorListExportFrameMixin = {}

function AuctionatorListExportFrameMixin:OnLoad()
  Auctionator.Debug.Message("AuctionatorListExportFrameMixin:OnLoad()")

  self:InitializeCheckBoxes()
  self.copyTextDialog = CreateFrame("Frame", "AuctionatorCopyTextFrame", self:GetParent(), "AuctionatorExportTextFrame")
  self.copyTextDialog:SetPoint("CENTER")

  -- self.ExportOption:SetOnChange(function(selectedValue)
  --   if selectedValue == Auctionator.Constants.EXPORT_TYPES.WHISPER then
  --     self.Recipient:Show()
  --     self.Recipient:SetFocus()
  --   else
  --     self.Recipient:Hide()
  --   end
  -- end)
  -- self.ExportOption:SetSelectedValue(Auctionator.Constants.EXPORT_TYPES.STRING)
end

function AuctionatorListExportFrameMixin:OnShow()
  Auctionator.Debug.Message("AuctionatorListExportFrameMixin:OnShow()")

  self:RefreshLists()

  Auctionator.EventBus
    :RegisterSource(self, "lists export dialog 1")
    :Fire(self, Auctionator.ShoppingLists.Events.DialogOpened)
    :UnregisterSource(self)
end

function AuctionatorListExportFrameMixin:OnHide()
  self:Hide()

  Auctionator.EventBus
    :RegisterSource(self, "lists export dialog 1")
    :Fire(self, Auctionator.ShoppingLists.Events.DialogClosed)
    :UnregisterSource(self)
end

function AuctionatorListExportFrameMixin:InitializeCheckBoxes()
  self.checkBoxPool = {}
  -- Create enough frames for current number of lists
  for _, _ in ipairs(Auctionator.ShoppingLists.Lists) do
    self:AddToPool()
  end
end

function AuctionatorListExportFrameMixin:AddToPool()
  local newIndex = #self.checkBoxPool + 1

  table.insert(self.checkBoxPool, CreateFrame(
      "FRAME",
      "ExportListCheckbox" .. newIndex,
      self.ScrollFrame.ListListingFrame,
      "AuctionatorConfigurationCheckbox"
    )
  )

  self.checkBoxPool[newIndex]:SetHeight( self.checkBoxPool[newIndex]:GetHeight() / 2 )

  if newIndex == 1 then
    self.checkBoxPool[newIndex]:SetPoint("TOPLEFT", self.ScrollFrame.ListListingFrame, "TOPLEFT", 0, 0)
    self.checkBoxPool[newIndex]:SetPoint("TOPRIGHT", self.ScrollFrame.ListListingFrame, "TOPRIGHT", 0, 0)
  else
    self.checkBoxPool[newIndex]:SetPoint("TOPLEFT", self.checkBoxPool[newIndex - 1], "BOTTOMLEFT", 0, -3)
    self.checkBoxPool[newIndex]:SetPoint("TOPRIGHT", self.checkBoxPool[newIndex - 1], "BOTTOMRIGHT", 0, -3)
  end

end

function AuctionatorListExportFrameMixin:RefreshLists()
  Auctionator.Debug.Message("AuctionatorListExportFrameMixin:RefreshLists()")

  local height = 0

  for _, checkbox in ipairs(self.checkBoxPool) do
    checkbox:Hide()
  end

  for index, list in ipairs(Auctionator.ShoppingLists.Lists) do
    if not self.checkBoxPool[index] then self:AddToPool() end
    local checkbox = self.checkBoxPool[index]
    if checkbox.list ~= list then checkbox:SetChecked(false) end
    checkbox.list = list
    checkbox:SetText(list.name)
    checkbox:Show()

    -- The 3 is for the padding adding when setting point for the checkbox
    height = height + self.checkBoxPool[index]:GetHeight() + 3
  end

  self.ScrollFrame.ListListingFrame:SetSize(340, height)
end

function AuctionatorListExportFrameMixin:OnCloseDialogClicked()
  self:Hide()
end

function AuctionatorListExportFrameMixin:OnSelectAllClicked()
  for _, checkbox in ipairs(self.checkBoxPool) do
    checkbox:SetChecked(true)
  end
end

function AuctionatorListExportFrameMixin:OnUnselectAllClicked()
  for _, checkbox in ipairs(self.checkBoxPool) do
    checkbox:SetChecked(false)
  end
end

function AuctionatorListExportFrameMixin:OnExportClicked()
  local exportString = ""

  for _, checkbox in ipairs(self.checkBoxPool) do
    local list = checkbox.list
    if checkbox:IsVisible() and checkbox:GetChecked() and list
        and Auctionator.ShoppingLists.Lists[Auctionator.ShoppingLists.ListIndex(list.name)] == list then
      exportString = exportString .. Auctionator.ShoppingLists.GetBatchExportString(list.name) .. "\n"
    end
  end

  -- if self.ExportOption:GetValue() == 0 then
    self:Hide()
    self.copyTextDialog:SetExportString(exportString)
    self.copyTextDialog:Show()
  -- else
    -- Addon messages can not exceed 254 characters, so do lists one by one?
    -- for _, checkbox in ipairs(self.checkBoxPool) do
    --   if checkbox:IsVisible() and checkbox:GetChecked() then
    --     C_ChatInfo.SendAddonMessage( "Auctionator", Auctionator.ShoppingLists.GetBatchExportString(checkbox:GetText()), "WHISPER", self.Recipient:GetText())
    --   end
    -- end
    -- C_ChatInfo.SendAddonMessage( "Auctionator", exportString, "WHISPER", self.Recipient:GetText())
  -- end

end
