function Get-Char0([int]$m) {
    if ($m -lt 10) { return [char](48 + $m) }
    if ($m -lt 36) { return [char](55 + $m) }
    return [char](61 + $m)
}

function Get-Char1([int]$m) {
    if ($m -lt 10) { return [char](48 + $m) }
    if ($m -lt 36) { return [char](87 + $m) }
    return [char](29 + $m)
}

$IMEI = "862624055623767"
$MAC_RAW = "D842F7B23A8C"
$MAC_FORMATTED = "D8:42:F7:B2:3A:8C"
$MAC_LOWER = "d842f7b23a8c"
$MAC_FORMATTED_LOWER = "d8:42:f7:b2:3a:8c"
$TARGET = "dA5nzSYa"

# Let me try the SN (Serial Number) concept - maybe this uses SN, not IMEI
# Also try IMEI parts: TAC (8), SN (6), check digit (1)
$IMEI_TAC = $IMEI.Substring(0, 8)   # 86262405
$IMEI_SN = $IMEI.Substring(8, 6)    # 562376
$IMEI_CD = $IMEI.Substring(14, 1)   # 7
$IMEI_LAST8 = $IMEI.Substring(7, 8) # 55623767
$IMEI_MIDDLE = $IMEI.Substring(4, 8) # 24055623

Write-Host "Target: $TARGET" -ForegroundColor Cyan
Write-Host "IMEI TAC: $IMEI_TAC"
Write-Host "IMEI SN: $IMEI_SN"
Write-Host "IMEI LAST8: $IMEI_LAST8"
Write-Host ""

# Try using MAC hex byte values (not ASCII of hex chars, but actual byte values)
$macBytes = @()
for ($i = 0; $i -lt $MAC_RAW.Length; $i += 2) {
    $macBytes += [Convert]::ToByte($MAC_RAW.Substring($i, 2), 16)
}
Write-Host "MAC hex bytes: $($macBytes -join ', ')"

$imeiAscii = [System.Text.Encoding]::ASCII.GetBytes($IMEI)

# Build combined arrays with MAC as raw hex bytes
$imeiPlusMacHex = $imeiAscii + $macBytes
$macHexPlusImei = $macBytes + $imeiAscii

# Also try IMEI digits (numeric values 0-9 instead of ASCII 48-57)
$imeiDigits = @()
foreach ($ch in $IMEI.ToCharArray()) { $imeiDigits += [int]::Parse([string]$ch) }

function Test-Gen($data, $mod, $seedStart, $charFunc) {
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
        $out[$i] = & $charFunc ($seed % $mod)
    }
    return -join $out
}

# Test with MAC hex bytes
$map0 = { param($m) Get-Char0 $m }
$map1 = { param($m) Get-Char1 $m }

$specialInputs = @(
    @{ name="MAC_HEX_BYTES"; data=$macBytes },
    @{ name="IMEI_ASCII+MAC_HEX"; data=$imeiPlusMacHex },
    @{ name="MAC_HEX+IMEI_ASCII"; data=$macHexPlusImei },
    @{ name="IMEI_DIGITS"; data=$imeiDigits },
    @{ name="IMEI_TAC"; data=[System.Text.Encoding]::ASCII.GetBytes($IMEI_TAC) },
    @{ name="IMEI_SN"; data=[System.Text.Encoding]::ASCII.GetBytes($IMEI_SN) },
    @{ name="IMEI_LAST8"; data=[System.Text.Encoding]::ASCII.GetBytes($IMEI_LAST8) },
    @{ name="IMEI_MIDDLE"; data=[System.Text.Encoding]::ASCII.GetBytes($IMEI_MIDDLE) }
)

$found = $false
$mods = @(52, 62)
$seeds = @(0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10)

foreach ($input in $specialInputs) {
    foreach ($mod in $mods) {
        foreach ($s in $seeds) {
            $res = Test-Gen $input.data $mod $s $map0
            if ($res -eq $TARGET) {
                Write-Host "FOUND! Input: $($input.name), Mod: $mod, Seed: $s, Mapper: 0" -ForegroundColor Green
                $found = $true
            }
            $res = Test-Gen $input.data $mod $s $map1
            if ($res -eq $TARGET) {
                Write-Host "FOUND! Input: $($input.name), Mod: $mod, Seed: $s, Mapper: 1" -ForegroundColor Green
                $found = $true
            }
        }
    }
}

# Try different product formulas
Write-Host ""
Write-Host "Testing different product formulas..." -ForegroundColor Yellow

function Test-GenVariant($data, $mod, $seedStart, $charFunc, $productFunc) {
    $len = $data.Count
    $out = New-Object char[] 8
    for ($i = 0; $i -lt 8; $i++) {
        [long]$seed = $seedStart
        for ($j = 0; $j -lt $len; $j++) {
            while ($seed -gt 0xffffff) { $seed = (-bnot $seed) -band 0xffffff }
            $idx = ($i + $j) % $len
            $product = & $productFunc $i $j
            $seed = $seed + [long]$data[$idx] * $product
        }
        while ($seed -gt 0xffffff) { $seed = (-bnot $seed) -band 0xffffff }
        $out[$i] = & $charFunc ($seed % $mod)
    }
    return -join $out
}

$productFuncs = @(
    @{ name="(i+1)*(j+1)&0xff"; fn={ param($i,$j) (($i+1)*($j+1)) -band 0xff } },
    @{ name="(i+j+1)&0xff"; fn={ param($i,$j) ($i+$j+1) -band 0xff } },
    @{ name="(i*j+1)&0xff"; fn={ param($i,$j) ($i*$j+1) -band 0xff } },
    @{ name="(i+1)^(j+1)&0xff"; fn={ param($i,$j) (($i+1) -bxor ($j+1)) -band 0xff } },
    @{ name="(j+1)&0xff"; fn={ param($i,$j) ($j+1) -band 0xff } },
    @{ name="(i+1)&0xff"; fn={ param($i,$j) ($i+1) -band 0xff } },
    @{ name="1"; fn={ param($i,$j) 1 } }
)

$imeiData = [System.Text.Encoding]::ASCII.GetBytes($IMEI)
$macData = [System.Text.Encoding]::ASCII.GetBytes($MAC_RAW)
$macLowerData = [System.Text.Encoding]::ASCII.GetBytes($MAC_LOWER)

$dataInputs = @(
    @{ name="IMEI"; data=$imeiData },
    @{ name="MAC_RAW"; data=$macData },
    @{ name="MAC_LOWER"; data=$macLowerData },
    @{ name="MAC_HEX"; data=$macBytes },
    @{ name="IMEI+MAC_HEX"; data=$imeiPlusMacHex },
    @{ name="MAC_HEX+IMEI"; data=$macHexPlusImei }
)

foreach ($input in $dataInputs) {
    foreach ($pf in $productFuncs) {
        foreach ($mod in $mods) {
            foreach ($s in @(0, 1)) {
                $res = Test-GenVariant $input.data $mod $s $map0 $pf.fn
                if ($res -eq $TARGET) {
                    Write-Host "FOUND! Input: $($input.name), Product: $($pf.name), Mod: $mod, Seed: $s, Mapper: 0" -ForegroundColor Green
                    $found = $true
                }
                $res = Test-GenVariant $input.data $mod $s $map1 $pf.fn
                if ($res -eq $TARGET) {
                    Write-Host "FOUND! Input: $($input.name), Product: $($pf.name), Mod: $mod, Seed: $s, Mapper: 1" -ForegroundColor Green
                    $found = $true
                }
            }
        }
    }
}

# Try entirely different approach: maybe it uses MD5 or SHA-based truncation
Write-Host ""
Write-Host "Testing hash-based approaches..." -ForegroundColor Yellow

function Hash-Based($inputStr, $algo) {
    $hasher = [System.Security.Cryptography.HashAlgorithm]::Create($algo)
    $bytes = [System.Text.Encoding]::ASCII.GetBytes($inputStr)
    $hash = $hasher.ComputeHash($bytes)
    return $hash
}

$hashInputs = @($IMEI, $MAC_RAW, $MAC_LOWER, $MAC_FORMATTED, "$IMEI$MAC_RAW", "$IMEI$MAC_LOWER", 
    "$MAC_RAW$IMEI", "$MAC_LOWER$IMEI", "$IMEI$MAC_FORMATTED", "$MAC_FORMATTED$IMEI")

foreach ($inp in $hashInputs) {
    foreach ($algo in @("MD5", "SHA1", "SHA256")) {
        $hash = Hash-Based $inp $algo
        $hexHash = ($hash | ForEach-Object { $_.ToString("x2") }) -join ""
        
        # Check if first 8 chars of hex hash match
        $first8 = $hexHash.Substring(0, 8)
        if ($first8 -eq $TARGET) {
            Write-Host "FOUND (hash hex)! Input: $inp, Algo: $algo" -ForegroundColor Green
            $found = $true
        }
        
        # Check base64 of hash
        $b64 = [Convert]::ToBase64String($hash)
        $b64First8 = $b64.Substring(0, [Math]::Min(8, $b64.Length))
        if ($b64First8 -eq $TARGET) {
            Write-Host "FOUND (hash base64)! Input: $inp, Algo: $algo" -ForegroundColor Green
            $found = $true
        }
        
        # Feed hash bytes into generateFrom
        foreach ($mod in $mods) {
            $res = Test-Gen $hash $mod 1 $map0
            if ($res -eq $TARGET) {
                Write-Host "FOUND (hash->gen)! Input: $inp, Algo: $algo, Mod: $mod" -ForegroundColor Green
                $found = $true
            }
        }
    }
}

if (-not $found) {
    Write-Host ""
    Write-Host "Still no match found." -ForegroundColor Red
    Write-Host ""
    Write-Host "Results for reference:" -ForegroundColor Yellow
    Write-Host "IMEI mod 52 seed 1: $(Test-Gen $imeiData 52 1 $map0)"
    Write-Host "IMEI mod 62 seed 1: $(Test-Gen $imeiData 62 1 $map0)"
    Write-Host "IMEI mod 62 seed 1 mapper1: $(Test-Gen $imeiData 62 1 $map1)"
    Write-Host "IMEI+MAC_HEX mod 62 seed 1: $(Test-Gen $imeiPlusMacHex 62 1 $map0)"
    Write-Host "MAC_HEX+IMEI mod 62 seed 1: $(Test-Gen $macHexPlusImei 62 1 $map0)"
}
