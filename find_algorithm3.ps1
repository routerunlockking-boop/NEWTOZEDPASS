# Deep search for S50 new operator password algorithm
# IMEI: 862624055623767, MAC: D842F7B23A8C, Target: dA5nzSYa

$IMEI = "862624055623767"
$MAC = "D842F7B23A8C"
$MAC_LOWER = "d842f7b23a8c"
$MAC_COLON = "D8:42:F7:B2:3A:8C"
$MAC_COLON_LOWER = "d8:42:f7:b2:3a:8c"
$TARGET = "dA5nzSYa"

Write-Host "=== DEEP SEARCH ===" -ForegroundColor Cyan
Write-Host "Target: $TARGET"
Write-Host ""

$charset62 = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
$charset62_alt = "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
$charsetBase64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

# Approach 1: HMAC-based
function Try-HMAC($key, $data, $algo) {
    $hmac = switch ($algo) {
        "SHA1" { New-Object System.Security.Cryptography.HMACSHA1 }
        "SHA256" { New-Object System.Security.Cryptography.HMACSHA256 }
        "MD5" { New-Object System.Security.Cryptography.HMACMD5 }
    }
    $hmac.Key = [System.Text.Encoding]::ASCII.GetBytes($key)
    $hash = $hmac.ComputeHash([System.Text.Encoding]::ASCII.GetBytes($data))
    return $hash
}

Write-Host "Testing HMAC approaches..." -ForegroundColor Yellow
$keys = @($IMEI, $MAC, $MAC_LOWER, $MAC_COLON, "admin", "tozed", "dialog", "s50", "ZLT", "operator")
$datas = @($IMEI, $MAC, $MAC_LOWER, $MAC_COLON, "$IMEI$MAC", "$MAC$IMEI", "$IMEI$MAC_LOWER", "$MAC_LOWER$IMEI")

foreach ($key in $keys) {
    foreach ($data in $datas) {
        foreach ($algo in @("SHA256", "SHA1", "MD5")) {
            $hash = Try-HMAC $key $data $algo
            
            # Method 1: Take first 8 bytes, mod into charset
            $pw = ""
            for ($i = 0; $i -lt 8; $i++) {
                $pw += $charset62[$hash[$i] % 62]
            }
            if ($pw -eq $TARGET) {
                Write-Host "FOUND (HMAC mod62)! Key: $key, Data: $data, Algo: $algo" -ForegroundColor Green
            }
            
            # Method 2: same with alt charset
            $pw = ""
            for ($i = 0; $i -lt 8; $i++) {
                $pw += $charset62_alt[$hash[$i] % 62]
            }
            if ($pw -eq $TARGET) {
                Write-Host "FOUND (HMAC mod62 alt)! Key: $key, Data: $data, Algo: $algo" -ForegroundColor Green
            }
            
            # Method 3: Base64-like encoding
            $b64 = [Convert]::ToBase64String($hash)
            if ($b64.Length -ge 8 -and $b64.Substring(0, 8) -eq $TARGET) {
                Write-Host "FOUND (HMAC base64)! Key: $key, Data: $data, Algo: $algo" -ForegroundColor Green
            }
        }
    }
}

# Approach 2: Simple hash with different charsets
Write-Host ""
Write-Host "Testing simple hash approaches..." -ForegroundColor Yellow

$inputs = @($IMEI, $MAC, $MAC_LOWER, $MAC_COLON, $MAC_COLON_LOWER,
    "$IMEI$MAC", "$MAC$IMEI", "$IMEI$MAC_LOWER", "$MAC_LOWER$IMEI",
    "$IMEI$MAC_COLON", "$MAC_COLON$IMEI", "$IMEI$MAC_COLON_LOWER", "$MAC_COLON_LOWER$IMEI")

foreach ($inp in $inputs) {
    foreach ($algo in @("MD5", "SHA1", "SHA256")) {
        $hasher = [System.Security.Cryptography.HashAlgorithm]::Create($algo)
        $hash = $hasher.ComputeHash([System.Text.Encoding]::ASCII.GetBytes($inp))
        
        $pw = ""
        for ($i = 0; $i -lt 8; $i++) {
            $pw += $charset62[$hash[$i] % 62]
        }
        if ($pw -eq $TARGET) {
            Write-Host "FOUND (hash mod62)! Input: $inp, Algo: $algo" -ForegroundColor Green
        }
        
        $pw = ""
        for ($i = 0; $i -lt 8; $i++) {
            $pw += $charset62_alt[$hash[$i] % 62]
        }
        if ($pw -eq $TARGET) {
            Write-Host "FOUND (hash mod62 alt)! Input: $inp, Algo: $algo" -ForegroundColor Green
        }
    }
}

# Approach 3: Double hashing (hash of hash)
Write-Host ""
Write-Host "Testing double hash..." -ForegroundColor Yellow

foreach ($inp in $inputs) {
    $md5 = [System.Security.Cryptography.MD5]::Create()
    $hash1 = $md5.ComputeHash([System.Text.Encoding]::ASCII.GetBytes($inp))
    $hex1 = ($hash1 | ForEach-Object { $_.ToString("x2") }) -join ""
    $hash2 = $md5.ComputeHash([System.Text.Encoding]::ASCII.GetBytes($hex1))
    
    $pw = ""
    for ($i = 0; $i -lt 8; $i++) {
        $pw += $charset62[$hash2[$i] % 62]
    }
    if ($pw -eq $TARGET) {
        Write-Host "FOUND (double MD5 mod62)! Input: $inp" -ForegroundColor Green
    }
}

# Approach 4: CRC32 based
Write-Host ""
Write-Host "Testing CRC variants..." -ForegroundColor Yellow

# Approach 5: Custom seed algorithms with different overflow behaviors (use BigInteger)
Write-Host ""
Write-Host "Testing seed algorithm with 32-bit wrapping..." -ForegroundColor Yellow

function Gen-32bit($dataStr, $mod, $seedStart, $charset) {
    $data = [System.Text.Encoding]::ASCII.GetBytes($dataStr)
    $len = $data.Count
    $out = New-Object char[] 8
    for ($i = 0; $i -lt 8; $i++) {
        [uint32]$seed = $seedStart
        for ($j = 0; $j -lt $len; $j++) {
            $idx = ($i + $j) % $len
            $product = [uint32]((($i + 1) * ($j + 1)) -band 0xff)
            $seed = ($seed + [uint32]$data[$idx] * $product) -band 0xFFFFFFFF
        }
        $out[$i] = $charset[$seed % $mod]
    }
    return -join $out
}

function Gen-32bit-Wrap($dataStr, $mod, $seedStart, $charset) {
    $data = [System.Text.Encoding]::ASCII.GetBytes($dataStr)
    $len = $data.Count
    $out = New-Object char[] 8
    for ($i = 0; $i -lt 8; $i++) {
        [uint32]$seed = $seedStart
        for ($j = 0; $j -lt $len; $j++) {
            $idx = ($i + $j) % $len
            $product = [uint32]((($i + 1) * ($j + 1)) -band 0xff)
            # Different overflow: modular arithmetic on uint32
            $seed = [uint32](([uint64]$seed + [uint64]$data[$idx] * [uint64]$product) -band 0xFFFFFFFF)
        }
        $out[$i] = $charset[$seed % $mod]
    }
    return -join $out
}

$testInputs = @($IMEI, $MAC, $MAC_LOWER, "$IMEI$MAC", "$IMEI$MAC_LOWER", "$MAC$IMEI", "$MAC_LOWER$IMEI",
    "$IMEI$MAC_COLON", "$MAC_COLON$IMEI", "$IMEI$MAC_COLON_LOWER", "$MAC_COLON_LOWER$IMEI")

foreach ($inp in $testInputs) {
    foreach ($s in @(0, 1)) {
        $res = Gen-32bit $inp 62 $s $charset62
        if ($res -eq $TARGET) { Write-Host "FOUND (32bit)! Input: $inp, Seed: $s, charset: std" -ForegroundColor Green }
        $res = Gen-32bit $inp 62 $s $charset62_alt
        if ($res -eq $TARGET) { Write-Host "FOUND (32bit)! Input: $inp, Seed: $s, charset: alt" -ForegroundColor Green }
        $res = Gen-32bit-Wrap $inp 62 $s $charset62
        if ($res -eq $TARGET) { Write-Host "FOUND (32bit-wrap)! Input: $inp, Seed: $s, charset: std" -ForegroundColor Green }
        $res = Gen-32bit-Wrap $inp 62 $s $charset62_alt
        if ($res -eq $TARGET) { Write-Host "FOUND (32bit-wrap)! Input: $inp, Seed: $s, charset: alt" -ForegroundColor Green }
    }
}

# Approach 6: Using seed that XORs between iterations
Write-Host ""
Write-Host "Testing XOR accumulation..." -ForegroundColor Yellow

function Gen-XorAccum($dataStr, $mod, $charset) {
    $data = [System.Text.Encoding]::ASCII.GetBytes($dataStr)
    $len = $data.Count
    $out = New-Object char[] 8
    for ($i = 0; $i -lt 8; $i++) {
        [long]$seed = 0
        for ($j = 0; $j -lt $len; $j++) {
            $idx = ($i + $j) % $len
            $seed = $seed -bxor ([long]$data[$idx] * (($j + 1) -band 0xff))
            $seed = $seed -band 0xFFFFFF
        }
        $out[$i] = $charset[$seed % $mod]
    }
    return -join $out
}

foreach ($inp in $testInputs) {
    $res = Gen-XorAccum $inp 62 $charset62
    if ($res -eq $TARGET) { Write-Host "FOUND (xor accum)! Input: $inp, charset: std" -ForegroundColor Green }
    $res = Gen-XorAccum $inp 62 $charset62_alt
    if ($res -eq $TARGET) { Write-Host "FOUND (xor accum)! Input: $inp, charset: alt" -ForegroundColor Green }
}

# Approach 7: Maybe the target password is derived from BOTH IMEI AND MAC together
# using separate contributions - e.g. IMEI for some chars, MAC for others
Write-Host ""
Write-Host "Testing interleaved IMEI/MAC..." -ForegroundColor Yellow

function Gen-Interleaved($imei, $mac, $mod, $charset) {
    $imeiB = [System.Text.Encoding]::ASCII.GetBytes($imei)
    $macB = [System.Text.Encoding]::ASCII.GetBytes($mac)
    $out = New-Object char[] 8
    for ($i = 0; $i -lt 8; $i++) {
        [long]$seed = 1
        $data = if ($i % 2 -eq 0) { $imeiB } else { $macB }
        $len = $data.Count
        for ($j = 0; $j -lt $len; $j++) {
            while ($seed -gt 0xffffff) { $seed = (-bnot $seed) -band 0xffffff }
            $idx = ($i + $j) % $len
            $product = (($i + 1) * ($j + 1)) -band 0xff
            $seed = $seed + [long]$data[$idx] * $product
        }
        while ($seed -gt 0xffffff) { $seed = (-bnot $seed) -band 0xffffff }
        $out[$i] = $charset[$seed % $mod]
    }
    return -join $out
}

$macVariants = @($MAC, $MAC_LOWER, $MAC_COLON, $MAC_COLON_LOWER)
foreach ($mv in $macVariants) {
    $res = Gen-Interleaved $IMEI $mv 62 $charset62
    if ($res -eq $TARGET) { Write-Host "FOUND (interleaved)! MAC: $mv, charset: std" -ForegroundColor Green }
    $res = Gen-Interleaved $IMEI $mv 62 $charset62_alt
    if ($res -eq $TARGET) { Write-Host "FOUND (interleaved)! MAC: $mv, charset: alt" -ForegroundColor Green }
}

Write-Host ""
Write-Host "=== Search complete ===" -ForegroundColor Cyan

# Let's also analyze what characters the target password maps to
Write-Host ""
Write-Host "Analyzing target password character positions:" -ForegroundColor Yellow
foreach ($ch in $TARGET.ToCharArray()) {
    $idx62 = $charset62.IndexOf($ch)
    $idx62alt = $charset62_alt.IndexOf($ch)
    Write-Host "  '$ch' -> charset62 idx: $idx62, charset62_alt idx: $idx62alt"
}
