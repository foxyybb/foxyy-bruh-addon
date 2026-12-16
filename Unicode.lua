local _, Bruh = ...

Bruh.MAX_TRIGGER_BYTES = 255

local character = "[%z\1-\127\194-\244][\128-\191]*"
local latin = {}
-- Canonical Latin decompositions keep accents significant while folding case.
local mappings = [[
Àà=à Áá=á Ââ=â Ãã=ã Ää=ä ÅåÅ=å Æ=æ Çç=ç
Èè=è Éé=é Êê=ê Ëë=ë Ìì=ì Íí=í Îî=î Ïï=ï
Ð=ð Ññ=ñ Òò=ò Óó=ó Ôô=ô Õõ=õ Öö=ö Ø=ø
Ùù=ù Úú=ú Ûû=û Üü=ü Ýý=ý Þ=þ ÿŸ=ÿ Āā=ā
Ăă=ă Ąą=ą Ćć=ć Ĉĉ=ĉ Ċċ=ċ Čč=č Ďď=ď Đ=đ
Ēē=ē Ĕĕ=ĕ Ėė=ė Ęę=ę Ěě=ě Ĝĝ=ĝ Ğğ=ğ Ġġ=ġ
Ģģ=ģ Ĥĥ=ĥ Ħ=ħ Ĩĩ=ĩ Īī=ī Ĭĭ=ĭ Įį=į İ=i̇
Ĳ=ĳ Ĵĵ=ĵ Ķķ=ķ Ĺĺ=ĺ Ļļ=ļ Ľľ=ľ Ŀ=ŀ Ł=ł
Ńń=ń Ņņ=ņ Ňň=ň Ŋ=ŋ Ōō=ō Ŏŏ=ŏ Őő=ő Œ=œ
Ŕŕ=ŕ Ŗŗ=ŗ Řř=ř Śś=ś Ŝŝ=ŝ Şş=ş Šš=š Ţţ=ţ
Ťť=ť Ŧ=ŧ Ũũ=ũ Ūū=ū Ŭŭ=ŭ Ůů=ů Űű=ű Ųų=ų
Ŵŵ=ŵ Ŷŷ=ŷ Źź=ź Żż=ż Žž=ž Ɓ=ɓ Ƃ=ƃ Ƅ=ƅ
Ɔ=ɔ Ƈ=ƈ Ɖ=ɖ Ɗ=ɗ Ƌ=ƌ Ǝ=ǝ Ə=ə Ɛ=ɛ
Ƒ=ƒ Ɠ=ɠ Ɣ=ɣ Ɩ=ɩ Ɨ=ɨ Ƙ=ƙ Ɯ=ɯ Ɲ=ɲ
Ɵ=ɵ Ơơ=ơ Ƣ=ƣ Ƥ=ƥ Ʀ=ʀ Ƨ=ƨ Ʃ=ʃ Ƭ=ƭ
Ʈ=ʈ Ưư=ư Ʊ=ʊ Ʋ=ʋ Ƴ=ƴ Ƶ=ƶ Ʒ=ʒ Ƹ=ƹ
Ƽ=ƽ Ǆǅ=ǆ Ǉǈ=ǉ Ǌǋ=ǌ Ǎǎ=ǎ Ǐǐ=ǐ Ǒǒ=ǒ Ǔǔ=ǔ
Ǖǖ=ǖ Ǘǘ=ǘ Ǚǚ=ǚ Ǜǜ=ǜ Ǟǟ=ǟ Ǡǡ=ǡ Ǣǣ=ǣ Ǥ=ǥ
Ǧǧ=ǧ Ǩǩ=ǩ Ǫǫ=ǫ Ǭǭ=ǭ Ǯǯ=ǯ ǰ=ǰ Ǳǲ=ǳ Ǵǵ=ǵ
Ƕ=ƕ Ƿ=ƿ Ǹǹ=ǹ Ǻǻ=ǻ Ǽǽ=ǽ Ǿǿ=ǿ Ȁȁ=ȁ Ȃȃ=ȃ
Ȅȅ=ȅ Ȇȇ=ȇ Ȉȉ=ȉ Ȋȋ=ȋ Ȍȍ=ȍ Ȏȏ=ȏ Ȑȑ=ȑ Ȓȓ=ȓ
Ȕȕ=ȕ Ȗȗ=ȗ Șș=ș Țț=ț Ȝ=ȝ Ȟȟ=ȟ Ƞ=ƞ Ȣ=ȣ
Ȥ=ȥ Ȧȧ=ȧ Ȩȩ=ȩ Ȫȫ=ȫ Ȭȭ=ȭ Ȯȯ=ȯ Ȱȱ=ȱ Ȳȳ=ȳ
Ⱥ=ⱥ Ȼ=ȼ Ƚ=ƚ Ⱦ=ⱦ Ɂ=ɂ Ƀ=ƀ Ʉ=ʉ Ʌ=ʌ
Ɇ=ɇ Ɉ=ɉ Ɋ=ɋ Ɍ=ɍ Ɏ=ɏ Ḁḁ=ḁ Ḃḃ=ḃ Ḅḅ=ḅ
Ḇḇ=ḇ Ḉḉ=ḉ Ḋḋ=ḋ Ḍḍ=ḍ Ḏḏ=ḏ Ḑḑ=ḑ Ḓḓ=ḓ Ḕḕ=ḕ
Ḗḗ=ḗ Ḙḙ=ḙ Ḛḛ=ḛ Ḝḝ=ḝ Ḟḟ=ḟ Ḡḡ=ḡ Ḣḣ=ḣ Ḥḥ=ḥ
Ḧḧ=ḧ Ḩḩ=ḩ Ḫḫ=ḫ Ḭḭ=ḭ Ḯḯ=ḯ Ḱḱ=ḱ Ḳḳ=ḳ Ḵḵ=ḵ
Ḷḷ=ḷ Ḹḹ=ḹ Ḻḻ=ḻ Ḽḽ=ḽ Ḿḿ=ḿ Ṁṁ=ṁ Ṃṃ=ṃ Ṅṅ=ṅ
Ṇṇ=ṇ Ṉṉ=ṉ Ṋṋ=ṋ Ṍṍ=ṍ Ṏṏ=ṏ Ṑṑ=ṑ Ṓṓ=ṓ Ṕṕ=ṕ
Ṗṗ=ṗ Ṙṙ=ṙ Ṛṛ=ṛ Ṝṝ=ṝ Ṟṟ=ṟ Ṡṡ=ṡ Ṣṣ=ṣ Ṥṥ=ṥ
Ṧṧ=ṧ Ṩṩ=ṩ Ṫṫ=ṫ Ṭṭ=ṭ Ṯṯ=ṯ Ṱṱ=ṱ Ṳṳ=ṳ Ṵṵ=ṵ
Ṷṷ=ṷ Ṹṹ=ṹ Ṻṻ=ṻ Ṽṽ=ṽ Ṿṿ=ṿ Ẁẁ=ẁ Ẃẃ=ẃ Ẅẅ=ẅ
Ẇẇ=ẇ Ẉẉ=ẉ Ẋẋ=ẋ Ẍẍ=ẍ Ẏẏ=ẏ Ẑẑ=ẑ Ẓẓ=ẓ Ẕẕ=ẕ
ẖ=ẖ ẗ=ẗ ẘ=ẘ ẙ=ẙ ẚ=aʾ ẛ=ṡ ßẞ=ss ſ=s ŉ=ʼn Ạạ=ạ Ảả=ả
Ấấ=ấ Ầầ=ầ Ẩẩ=ẩ Ẫẫ=ẫ Ậậ=ậ Ắắ=ắ Ằằ=ằ Ẳẳ=ẳ
Ẵẵ=ẵ Ặặ=ặ Ẹẹ=ẹ Ẻẻ=ẻ Ẽẽ=ẽ Ếế=ế Ềề=ề Ểể=ể
Ễễ=ễ Ệệ=ệ Ỉỉ=ỉ Ịị=ị Ọọ=ọ Ỏỏ=ỏ Ốố=ố Ồồ=ồ
Ổổ=ổ Ỗỗ=ỗ Ộộ=ộ Ớớ=ớ Ờờ=ờ Ởở=ở Ỡỡ=ỡ Ợợ=ợ
Ụụ=ụ Ủủ=ủ Ứứ=ứ Ừừ=ừ Ửử=ử Ữữ=ữ Ựự=ự Ỳỳ=ỳ
Ỵỵ=ỵ Ỷỷ=ỷ Ỹỹ=ỹ Ỻ=ỻ Ỽ=ỽ Ỿ=ỿ ̀=̀ ́=́ ̓=̓ ̈́=̈́
]]
for letters, folded in mappings:gmatch("(%S+)=(%S+)") do
    for letter in letters:gmatch(character) do
        latin[letter] = folded
    end
end

local combining = {}
for class, letters in pairs({
    [1] = "̴̵̶̷̸",
    [202] = "̡̢̧̨",
    [216] = "̛",
    [220] = "̖̗̘̙̜̝̞̟̠̣̤̥̦̩̪̫̬̭̮̯̰̱̲̳̹̺̻̼͇͈͉͍͎͓͔͕͖͙͚",
    [230] = "̀́̂̃̄̅̆̇̈̉̊̋̌̍̎̏̐̑̒̓̔̽̾̿̀́͂̓̈́͆͊͋͌͐͑͒͗͛ͣͤͥͦͧͨͩͪͫͬͭͮͯ",
    [232] = "̕̚͘",
    [233] = "͜͟͢",
    [234] = "͝͞͠͡",
    [240] = "ͅ",
}) do
    for letter in letters:gmatch(character) do
        combining[letter] = class
    end
end

local function codepoint(value, position)
    local first = value:byte(position)
    local length = first < 128 and 1 or first >= 194 and first <= 223 and 2
        or first >= 224 and first <= 239 and 3
        or first >= 240 and first <= 244 and 4
    if not length then
        return nil
    end
    local result = first % (length == 1 and 128 or 2 ^ (7 - length))
    for offset = 1, length - 1 do
        local byte = value:byte(position + offset)
        if not byte or byte < 128 or byte > 191 then
            return nil
        end
        result = result * 64 + byte - 128
    end
    if (length == 2 and result < 128) or (length == 3 and result < 2048)
        or (length == 4 and result < 65536) or result > 1114111
        or (result >= 55296 and result <= 57343) then
        return nil
    end
    return result, length
end

function Bruh:NormalizeWord(value)
    if type(value) ~= "string" or #value > 16384 then
        return nil
    end
    value = value:match("^%s*(.-)%s*$")
    local display, position = {}, 1
    while position <= #value do
        local code, length = codepoint(value, position)
        if not code or code == 124 or (code < 32 and code ~= 9)
            or code == 127 or (code >= 128 and code <= 159 and code ~= 133)
            or code == 8232 or code == 8233 then
            return nil
        end
        if code == 9 or code == 32 or code == 133 or code == 160 or code == 5760
            or (code >= 8192 and code <= 8202) or code == 8239 or code == 8287
            or code == 12288 then
            display[#display + 1] = " "
        elseif code ~= 8203 and code ~= 8288 and code ~= 65279 then
            display[#display + 1] = value:sub(position, position + length - 1)
        end
        position = position + length
    end
    local reply = table.concat(display):gsub(" +", " "):match("^ *(.-) *$")
    if reply == "" or #reply > self.MAX_TRIGGER_BYTES then
        return nil
    end
    local folded = {}
    for letter in reply:gmatch(character) do
        local normalized = latin[letter] or (#letter == 1 and letter:lower() or letter)
        for part in normalized:gmatch(character) do
            local class = combining[part] or 0
            local index = #folded + 1
            while class > 0 and index > 1 and (combining[folded[index - 1]] or 0) > class do
                folded[index] = folded[index - 1]
                index = index - 1
            end
            folded[index] = part
        end
    end
    return table.concat(folded), reply
end
