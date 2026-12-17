local _, ns = ...
local EDGE_ATLAS = 'spellbook-Tab-Frame-glow-gradient-C60'
local DEFAULT_SLICE_LEFT, DEFAULT_SLICE_RIGHT = 28, 28
local VARIANTS = {
    {key = 'small', maxHeight = 36, width = 169, height = 33,
        normal = 'common-button-list-small', hover = 'common-button-list-small-hover',
        selected = 'common-button-list-small-selected'},
    {key = 'mid', maxHeight = 44, width = 169, height = 39,
        normal = 'common-button-list-mid', hover = 'common-button-list-mid-hover',
        selected = 'common-button-list-mid-selected'},
    {key = 'mid2', maxHeight = 59, width = 169, height = 49,
        normal = 'common-button-list-mid2', hover = 'common-button-list-mid2-hover',
        selected = 'common-button-list-mid2-selected'},
    {key = 'large', width = 169, height = 69,
        normal = 'common-button-list-large', hover = 'common-button-list-large-hover',
        selected = 'common-button-list-large-selected'},
}
local atlasInfoCache = {}
local Artwork = {}
ns.CardArtwork = Artwork

local function VariantForHeight(height)
    height = tonumber(height) or VARIANTS[1].height
    for _, variant in ipairs(VARIANTS) do
        if not variant.maxHeight or height <= variant.maxHeight then return variant end
    end
    return VARIANTS[#VARIANTS]
end

local function VariantForKey(key)
    for _, variant in ipairs(VARIANTS) do
        if variant.key == key then return variant end
    end
    return VARIANTS[1]
end

local function GetAtlasInfo(atlas)
    local info = atlasInfoCache[atlas]
    if info == nil then
        info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) or false
        atlasInfoCache[atlas] = info
    end
    return info or nil
end

local function GetSlice(variant)
    -- Resolve the shared margins from the normal texture, then use them for all
    -- three states. This keeps the corners aligned even if another state's
    -- metadata is malformed (the selected atlas has been reported as 282 px).
    local info = GetAtlasInfo(variant.normal)
    local slice = info and info.sliceData
    local left = slice and tonumber(slice.marginLeft)
    local right = slice and tonumber(slice.marginRight)
    local top = slice and tonumber(slice.marginTop) or 0
    local bottom = slice and tonumber(slice.marginBottom) or 0
    if not left or not right or left <= 0 or right <= 0 or left + right >= variant.width then
        left, right, top, bottom = DEFAULT_SLICE_LEFT, DEFAULT_SLICE_RIGHT, 0, 0
    end
    local mode = slice and slice.sliceMode
    if mode == nil then
        mode = Enum and Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched or 0
    end
    return left, top, right, bottom, mode
end

local function ApplyAtlas(region, atlas, variant)
    if region.ztListArtworkAtlas ~= atlas then
        region:SetAtlas(atlas, false)
        region.ztListArtworkAtlas = atlas
    end
    if region.ztListArtworkVariant ~= variant.key then
        local left, top, right, bottom, mode = GetSlice(variant)
        if region.SetTextureSliceMargins then region:SetTextureSliceMargins(left, top, right, bottom) end
        if region.SetTextureSliceMode then region:SetTextureSliceMode(mode) end
        if region.SetSnapToPixelGrid then region:SetSnapToPixelGrid(true) end
        region.ztListArtworkVariant = variant.key
    end
end

function Artwork.GetVariant(height)
    return VariantForHeight(height).key
end

function Artwork.CreateCard(row, insetX, insetY, artworkHeight)
    local variant = VariantForHeight(artworkHeight or row:GetHeight() - (insetY or 0) * 2)
    local card = row:CreateTexture(nil, 'BACKGROUND', nil, -2)
    card:SetBlendMode('BLEND')
    card:SetAlpha(1)
    card:SetRotation(0)
    card:SetPoint('TOPLEFT', row, 'TOPLEFT', insetX, -insetY)
    card:SetPoint('BOTTOMRIGHT', row, 'BOTTOMRIGHT', -insetX, insetY)
    ApplyAtlas(card, variant.normal, variant)

    local mask = row:CreateMaskTexture()
    mask:SetRotation(0)
    mask:SetAllPoints(card)
    ApplyAtlas(mask, variant.normal, variant)
    card.ztListArtworkVariant = variant.key
    return card, mask
end

function Artwork.CreateHover(row, card, alpha, useSelectedArtwork)
    local variant = VariantForKey(card.ztListArtworkVariant)
    local hover = row:CreateTexture(nil, 'BACKGROUND', nil, 2)
    hover:SetBlendMode('BLEND')
    hover:SetAlpha(alpha)
    hover:SetAllPoints(card)
    hover.ztListArtworkUsesSelected = useSelectedArtwork == true
    ApplyAtlas(hover, useSelectedArtwork and variant.selected or variant.hover, variant)
    hover:Hide()
    return hover
end

function Artwork.CreateSelected(row, card)
    local variant = VariantForKey(card.ztListArtworkVariant)
    local selected = row:CreateTexture(nil, 'BACKGROUND', nil, 1)
    selected:SetBlendMode('BLEND')
    selected:SetAllPoints(card)
    ApplyAtlas(selected, variant.selected, variant)
    selected:Hide()
    return selected
end

function Artwork.UpdateVariant(card, mask, hover, selected, height)
    local variant = VariantForHeight(height)
    if card.ztListArtworkVariant == variant.key then return false end
    ApplyAtlas(card, variant.normal, variant)
    ApplyAtlas(mask, variant.normal, variant)
    if hover then
        ApplyAtlas(hover, hover.ztListArtworkUsesSelected and variant.selected or variant.hover, variant)
    end
    if selected then ApplyAtlas(selected, variant.selected, variant) end
    card.ztListArtworkVariant = variant.key
    return true
end

function Artwork.CreateEdgeGlow(row, cardMask)
    local glow = row:CreateTexture(nil, 'BACKGROUND', nil, 3)
    local fade = row:CreateMaskTexture()
    fade:SetAtlas(EDGE_ATLAS, false)
    fade:SetRotation(math.pi / 2)
    fade:SetAllPoints(glow)
    glow:AddMaskTexture(fade)
    glow:AddMaskTexture(cardMask)
    glow:Hide()
    return glow
end
