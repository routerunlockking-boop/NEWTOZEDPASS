# Final deep search - try EVERY possible combination of IMEI+MAC with various separators and transformations
$IMEI = "862624055623767"
$MAC = "D842F7B23A8C"
$TARGET = "dA5nzSYa"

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

Write-Host "Target: $TARGET" -ForegroundColor Cyan

# Generate ALL possible MAC formats
$macFormats = @(
    "D842F7B23A8C",             # raw upper
    "d842f7b23a8c",             # raw lower
    "D8:42:F7:B2:3A:8C",       # colon upper
    "d8:42:f7:b2:3a:8c",       # colon lower
    "D8-42-F7-B2-3A-8C",       # dash upper
    "d8-42-f7-b2-3a-8c",       # dash lower
    "D8.42.F7.B2.3A.8C",       # dot upper
    "D842.F7B2.3A8C",          # cisco-style
    "8CD842F7B23A",             # reversed pairs... no wait, reversed byte string
    "CA3A2B7F248D"              # fully reversed char string
)

# reversed MAC
$macRev = -join ($MAC.ToCharArray() | Select-Object -Last $MAC.Length | ForEach-Object { $_ })
$macRevChars = $MAC.ToCharArray()
[array]::Reverse($macRevChars)
$macRev = -join $macRevChars

$macFormats += $macRev
$macFormats += $macRev.ToLower()

$imeiFormats = @(
    $IMEI,
    (-join $IMEI[($IMEI.Length-1)..0]),   # reversed
    $IMEI.Substring(0, 14),               # without check digit
    $IMEI.Substring(0, 8),                # TAC
    $IMEI.Substring(8, 6),                # SN part
    $IMEI.Substring(7, 8)                 # digits 7-14
)

$found = $false

# Test every IMEI format + MAC format combination
$separators = @("", ":", "-", "_", " ", "+", "/", "|", ".", "#")

Write-Host "Testing all IMEI+MAC combinations with separators..." -ForegroundColor Yellow

foreach ($imeiF in $imeiFormats) {
    foreach ($macF in $macFormats) {
        foreach ($sep in $separators) {
            $combo1 = $imeiF + $sep + $macF
            $combo2 = $macF + $sep + $imeiF
            
            foreach ($combo in @($combo1, $combo2)) {
                $data = [System.Text.Encoding]::ASCII.GetBytes($combo)
                foreach ($mod in @(52, 62)) {
                    foreach ($s in @(0, 1)) {
                        $res = Gen $data $mod $s
                        if ($res -eq $TARGET) {
                            Write-Host "FOUND! '$combo', Mod: $mod, Seed: $s" -ForegroundColor Green
                            $found = $true
                        }
                    }
                }
            }
        }
    }
}

# Also test IMEI substring combinations with salts
Write-Host "Testing IMEI substrings with common salts..." -ForegroundColor Yellow

$salts = @("dialog", "Dialog", "DIALOG", "dialog@123", "Dialog@123", "tozed", "TOZED", "Tozed",
    "admin", "ADMIN", "operator", "OPERATOR", "zlt", "ZLT", "S50", "s50", "s50dialog",
    "DLG", "dlg", "D84", "D8", "42", "F7", "B2", "3A", "8C",
    "D842", "F7B2", "3A8C", "d842", "f7b2", "3a8c")

foreach ($imeiF in $imeiFormats) {
    foreach ($salt in $salts) {
        foreach ($pos in @("before", "after")) {
            $combo = if ($pos -eq "before") { $salt + $imeiF } else { $imeiF + $salt }
            $data = [System.Text.Encoding]::ASCII.GetBytes($combo)
            foreach ($mod in @(52, 62)) {
                $res = Gen $data $mod 1
                if ($res -eq $TARGET) {
                    Write-Host "FOUND! '$combo', Mod: $mod, Seed: 1" -ForegroundColor Green
                    $found = $true
                }
            }
        }
    }
}

# Try MAC bytes as salt applied to IMEI
Write-Host "Testing MAC bytes as salt on IMEI..." -ForegroundColor Yellow
$macBytes = @()
for ($i = 0; $i -lt $MAC.Length; $i += 2) {
    $macBytes += [Convert]::ToByte($MAC.Substring($i, 2), 16)
}

# XOR IMEI bytes with MAC bytes (cycling)
$imeiBytes = [System.Text.Encoding]::ASCII.GetBytes($IMEI)
$xorData = New-Object byte[] $imeiBytes.Length
for ($i = 0; $i -lt $imeiBytes.Length; $i++) {
    $xorData[$i] = $imeiBytes[$i] -bxor $macBytes[$i % $macBytes.Length]
}

$res = Gen $xorData 62 1
if ($res -eq $TARGET) {
    Write-Host "FOUND! IMEI XOR MAC bytes, Mod: 62, Seed: 1" -ForegroundColor Green
    $found = $true
}
$res = Gen $xorData 62 0
if ($res -eq $TARGET) {
    Write-Host "FOUND! IMEI XOR MAC bytes, Mod: 62, Seed: 0" -ForegroundColor Green
    $found = $true
}

# ADD IMEI bytes with MAC bytes
$addData = New-Object byte[] $imeiBytes.Length
for ($i = 0; $i -lt $imeiBytes.Length; $i++) {
    $addData[$i] = ($imeiBytes[$i] + $macBytes[$i % $macBytes.Length]) -band 0xFF
}

$res = Gen $addData 62 1
if ($res -eq $TARGET) {
    Write-Host "FOUND! IMEI ADD MAC bytes, Mod: 62, Seed: 1" -ForegroundColor Green
    $found = $true
}

# Try IMEI digits XOR with MAC values
$imeiDigits = @()
foreach ($ch in $IMEI.ToCharArray()) { $imeiDigits += [int]::Parse([string]$ch) }
$xorDigits = New-Object int[] $imeiDigits.Length
for ($i = 0; $i -lt $imeiDigits.Length; $i++) {
    $xorDigits[$i] = $imeiDigits[$i] -bxor $macBytes[$i % $macBytes.Length]
}

$res = Gen $xorDigits 62 1
if ($res -eq $TARGET) {
    Write-Host "FOUND! IMEI digits XOR MAC bytes, Mod: 62, Seed: 1" -ForegroundColor Green
    $found = $true
}

if (-not $found) {
    Write-Host ""
    Write-Host "No algorithmic match found." -ForegroundColor Red
    Write-Host "The S50 new firmware likely uses a completely different proprietary algorithm." -ForegroundColor Yellow
    Write-Host "Recommendation: Use a lookup table approach for known IMEI->password mappings." -ForegroundColor Yellow
}
