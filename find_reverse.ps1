# Reverse engineer: what seed values would produce each character of "dA5nzSYa"
# Given the generateFrom algorithm, what seed % 62 would give each char?

$charset = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
$target = "dA5nzSYa"

Write-Host "Target character decomposition:" -ForegroundColor Cyan
for ($i = 0; $i -lt 8; $i++) {
    $ch = $target[$i]
    $idx = $charset.IndexOf($ch)
    Write-Host ("  Position {0}: '{1}' = charset index {2} (seed mod 62 must equal {2})" -f $i, $ch, $idx)
}

# Required: seed[i] % 62 = [39, 10, 5, 49, 61, 28, 34, 36]
$required = @(39, 10, 5, 49, 61, 28, 34, 36)

Write-Host ""
Write-Host "Required seed % 62 values: $($required -join ', ')" -ForegroundColor Yellow

# Now let's work backwards from the algorithm
# For each position i, the seed after processing all data bytes should produce seed % 62 == required[i]
# The algorithm for position i is:
#   seed = seedStart
#   for j in 0..len-1:
#     while seed > 0xffffff: seed = ~seed & 0xffffff
#     idx = (i + j) % len
#     product = ((i+1) * (j+1)) & 0xff
#     seed = seed + data[idx] * product
#   while seed > 0xffffff: seed = ~seed & 0xffffff
#   result = seed % 62

# Let me try combining IMEI and MAC in different byte interleaving patterns
$IMEI = "862624055623767"
$MAC = "D842F7B23A8C"

function Get-Char0([int]$m) {
    if ($m -lt 10) { return [char](48 + $m) }
    if ($m -lt 36) { return [char](55 + $m) }
    return [char](61 + $m)
}

function Gen($data, $mod, $seedStart) {
    $len = $data.Count
    $out = New-Object char[] 8
    for ($i = 0; $i -lt 8; $i++) {
        [long]$seed = $seedStart
        for ($j = 0; $j -lt $len; $j++) {
            while ($seed -gt 0xffffff) { $seed = (-bnot $seed) -band 0xffffff }
            $idx = ($i + $j) % $len
            $product = (($i + 1) * ($j + 1)) -band 0xff
            $seed = $seed + [long]$data[$idx] * $product
        }
        while ($seed -gt 0xffffff) { $seed = (-bnot $seed) -band 0xffffff }
        $out[$i] = Get-Char0 ($seed % $mod)
    }
    return -join $out
}

# Try interleaving IMEI and MAC bytes in various patterns
$imeiBytes = [System.Text.Encoding]::ASCII.GetBytes($IMEI)
$macUpperBytes = [System.Text.Encoding]::ASCII.GetBytes($MAC)
$macColonBytes = [System.Text.Encoding]::ASCII.GetBytes("D8:42:F7:B2:3A:8C")
$macLowerBytes = [System.Text.Encoding]::ASCII.GetBytes("d842f7b23a8c")
$macColonLowerBytes = [System.Text.Encoding]::ASCII.GetBytes("d8:42:f7:b2:3a:8c")

# MAC as actual hex byte values
$macHexBytes = @()
for ($i = 0; $i -lt $MAC.Length; $i += 2) {
    $macHexBytes += [Convert]::ToByte($MAC.Substring($i, 2), 16)
}

Write-Host ""
Write-Host "Testing byte interleaving patterns..." -ForegroundColor Yellow

# Interleave: take 1 byte from IMEI, 1 from MAC, alternating
function Interleave($a, $b) {
    $result = @()
    $maxLen = [Math]::Max($a.Count, $b.Count)
    for ($i = 0; $i -lt $maxLen; $i++) {
        if ($i -lt $a.Count) { $result += $a[$i] }
        if ($i -lt $b.Count) { $result += $b[$i] }
    }
    return $result
}

$macVariants = @(
    @{ name="MAC upper"; bytes=$macUpperBytes },
    @{ name="MAC lower"; bytes=$macLowerBytes },
    @{ name="MAC colon"; bytes=$macColonBytes },
    @{ name="MAC colon lower"; bytes=$macColonLowerBytes },
    @{ name="MAC hex"; bytes=$macHexBytes }
)

$found = $false

foreach ($mv in $macVariants) {
    # IMEI first, MAC second interleave
    $interleaved1 = Interleave $imeiBytes $mv.bytes
    $interleaved2 = Interleave $mv.bytes $imeiBytes
    
    foreach ($s in @(0, 1)) {
        $res = Gen $interleaved1 62 $s
        if ($res -eq $target) {
            Write-Host "FOUND! Interleave(IMEI, $($mv.name)), Seed: $s" -ForegroundColor Green
            $found = $true
        }
        $res = Gen $interleaved2 62 $s
        if ($res -eq $target) {
            Write-Host "FOUND! Interleave($($mv.name), IMEI), Seed: $s" -ForegroundColor Green
            $found = $true
        }
    }
}

# Try XOR between IMEI ASCII bytes and MAC hex bytes (cycling)
$xorResult = @()
for ($i = 0; $i -lt $imeiBytes.Length; $i++) {
    $xorResult += ($imeiBytes[$i] -bxor $macHexBytes[$i % $macHexBytes.Length])
}

foreach ($s in @(0, 1)) {
    $res = Gen $xorResult 62 $s
    if ($res -eq $target) {
        Write-Host "FOUND! IMEI XOR MAC hex bytes, Seed: $s" -ForegroundColor Green
        $found = $true
    }
}

# Try XOR between IMEI ASCII and MAC ASCII (cycling)
foreach ($mv in $macVariants) {
    $xorResult = @()
    for ($i = 0; $i -lt $imeiBytes.Length; $i++) {
        $xorResult += ($imeiBytes[$i] -bxor $mv.bytes[$i % $mv.bytes.Length])
    }
    foreach ($s in @(0, 1)) {
        $res = Gen $xorResult 62 $s
        if ($res -eq $target) {
            Write-Host "FOUND! IMEI XOR $($mv.name), Seed: $s" -ForegroundColor Green
            $found = $true
        }
    }
}

if (-not $found) {
    Write-Host "No interleaving/XOR match found." -ForegroundColor Red
    
    # Show what some of these produce for reference
    Write-Host ""
    Write-Host "Reference outputs:" -ForegroundColor Yellow
    Write-Host "IMEI only (mod 52): $(Gen $imeiBytes 52 1)"
    Write-Host "IMEI only (mod 62): $(Gen $imeiBytes 62 1)"
    Write-Host "IMEI+MAC upper concat (mod 62): $(Gen ([System.Text.Encoding]::ASCII.GetBytes($IMEI + $MAC)) 62 1)"
    Write-Host "IMEI+MAC lower concat (mod 62): $(Gen ([System.Text.Encoding]::ASCII.GetBytes($IMEI + 'd842f7b23a8c')) 62 1)"
    Write-Host "IMEI+MAC colon concat (mod 62): $(Gen ([System.Text.Encoding]::ASCII.GetBytes($IMEI + 'D8:42:F7:B2:3A:8C')) 62 1)"
    Write-Host "Interleave(IMEI, MAC upper) (mod 62): $(Gen (Interleave $imeiBytes $macUpperBytes) 62 1)"
}
