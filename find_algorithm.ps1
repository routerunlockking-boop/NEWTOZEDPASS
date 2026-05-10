function Get-Char0([int]$m) {
    # mapping 0: 0-9, A-Z, a-z
    if ($m -lt 10) { return [char](48 + $m) }
    if ($m -lt 36) { return [char](55 + $m) }
    return [char](61 + $m)
}

function Get-Char1([int]$m) {
    # mapping 1: 0-9, a-z, A-Z
    if ($m -lt 10) { return [char](48 + $m) }
    if ($m -lt 36) { return [char](87 + $m) }
    return [char](29 + $m)
}

function Generate-Standard($data, $mod, $seedStart, $mapper) {
    $len = $data.Count
    $out = New-Object char[] 8
    for ($i = 0; $i -lt 8; $i++) {
        [long]$seed = $seedStart
        for ($j = 0; $j -lt $len; $j++) {
            while ($seed -gt 0xffffff) { $seed = (-bnot $seed) -band 0xffffff }
            $idx = ($i + $j) % $len
            $product = (($i + 1) * ($j + 1)) -band 0xff
            $seed = $seed + $data[$idx] * $product
        }
        while ($seed -gt 0xffffff) { $seed = (-bnot $seed) -band 0xffffff }
        $out[$i] = & $mapper ($seed % $mod)
    }
    return -join $out
}

$IMEI = "862624055623767"
$MAC_RAW = "D842F7B23A8C"
$MAC_FORMATTED = "D8:42:F7:B2:3A:8C"
$MAC_LOWER = "d842f7b23a8c"
$MAC_FORMATTED_LOWER = "d8:42:f7:b2:3a:8c"
$TARGET = "dA5nzSYa"
$IMEI_REV = -join $IMEI[($IMEI.Length-1)..0]

Write-Host "Target: $TARGET" -ForegroundColor Cyan
Write-Host ""

$salts = @("", "zlt", "tozed", "dialog", "admin", "s50", "ZLT", "TOZED", "DIALOG", "ADMIN", "S50",
    "dialog@123", "Dialog", "Dialog@123", "SZ", "sz", "smartzone", "SMARTZONE", "operator", "OPERATOR")

$combos = @{}
$combos["IMEI"] = $IMEI
$combos["MAC_RAW"] = $MAC_RAW
$combos["MAC_FORMATTED"] = $MAC_FORMATTED
$combos["MAC_LOWER"] = $MAC_LOWER
$combos["MAC_FORMATTED_LOWER"] = $MAC_FORMATTED_LOWER
$combos["IMEI_REV"] = $IMEI_REV
$combos["MAC_RAW_REV"] = -join $MAC_RAW[($MAC_RAW.Length-1)..0]

# IMEI + MAC combos
$combos["IMEI+MAC_RAW"] = $IMEI + $MAC_RAW
$combos["MAC_RAW+IMEI"] = $MAC_RAW + $IMEI
$combos["IMEI+MAC_LOWER"] = $IMEI + $MAC_LOWER
$combos["MAC_LOWER+IMEI"] = $MAC_LOWER + $IMEI
$combos["IMEI+MAC_FORMATTED"] = $IMEI + $MAC_FORMATTED
$combos["MAC_FORMATTED+IMEI"] = $MAC_FORMATTED + $IMEI
$combos["IMEI+MAC_FORMATTED_LOWER"] = $IMEI + $MAC_FORMATTED_LOWER
$combos["MAC_FORMATTED_LOWER+IMEI"] = $MAC_FORMATTED_LOWER + $IMEI

foreach ($salt in $salts) {
    if (-not $salt) { continue }
    $combos["IMEI+$salt"] = $IMEI + $salt
    $combos["$salt+IMEI"] = $salt + $IMEI
    $combos["MAC_RAW+$salt"] = $MAC_RAW + $salt
    $combos["$salt+MAC_RAW"] = $salt + $MAC_RAW
    $combos["MAC_LOWER+$salt"] = $MAC_LOWER + $salt
    $combos["$salt+MAC_LOWER"] = $salt + $MAC_LOWER
    $combos["IMEI+MAC_RAW+$salt"] = $IMEI + $MAC_RAW + $salt
    $combos["$salt+IMEI+MAC_RAW"] = $salt + $IMEI + $MAC_RAW
    $combos["IMEI+MAC_LOWER+$salt"] = $IMEI + $MAC_LOWER + $salt
    $combos["$salt+IMEI+MAC_LOWER"] = $salt + $IMEI + $MAC_LOWER
    $combos["MAC_RAW+IMEI+$salt"] = $MAC_RAW + $IMEI + $salt
    $combos["MAC_LOWER+IMEI+$salt"] = $MAC_LOWER + $IMEI + $salt
    $combos["IMEI_REV+$salt"] = $IMEI_REV + $salt
    $combos["$salt+IMEI_REV"] = $salt + $IMEI_REV
}

Write-Host "Testing $(($combos.Keys).Count) input combinations..." -ForegroundColor Yellow

$found = $false
$mods = @(52, 62)
$seeds = @(0, 1, 2, 3, 4, 5)
$mappers = @(
    @{ name = "0-9,A-Z,a-z"; fn = { param($m) Get-Char0 $m } },
    @{ name = "0-9,a-z,A-Z"; fn = { param($m) Get-Char1 $m } }
)

foreach ($inputName in $combos.Keys) {
    $inputStr = $combos[$inputName]
    $data = [System.Text.Encoding]::ASCII.GetBytes($inputStr)
    foreach ($mod in $mods) {
        foreach ($seedVal in $seeds) {
            foreach ($mapper in $mappers) {
                $res = Generate-Standard $data $mod $seedVal $mapper.fn
                if ($res -eq $TARGET) {
                    Write-Host "FOUND! Input: $inputName = `"$inputStr`", Mod: $mod, Seed: $seedVal, Mapper: $($mapper.name)" -ForegroundColor Green
                    $found = $true
                }
            }
        }
    }
}

if (-not $found) {
    Write-Host ""
    Write-Host "No match found. Checking current outputs:" -ForegroundColor Yellow
    $d = [System.Text.Encoding]::ASCII.GetBytes($IMEI)
    $map0 = { param($m) Get-Char0 $m }
    Write-Host "IMEI mod 52 seed 1: $(Generate-Standard $d 52 1 $map0)"
    Write-Host "IMEI mod 62 seed 1: $(Generate-Standard $d 62 1 $map0)"
    $d2 = [System.Text.Encoding]::ASCII.GetBytes($IMEI + $MAC_RAW)
    Write-Host "IMEI+MAC_RAW mod 62 seed 1: $(Generate-Standard $d2 62 1 $map0)"
    $d3 = [System.Text.Encoding]::ASCII.GetBytes($IMEI + $MAC_LOWER)
    Write-Host "IMEI+MAC_LOWER mod 62 seed 1: $(Generate-Standard $d3 62 1 $map0)"
}
