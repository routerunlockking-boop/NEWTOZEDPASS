# Try HMAC-SHA256 with many key variations
# Also try SubtleCrypto-style approaches

$IMEI = "862624055623767"
$MAC = "D842F7B23A8C"
$MAC_LOWER = "d842f7b23a8c"
$MAC_COLON = "D8:42:F7:B2:3A:8C"
$TARGET = "dA5nzSYa"

$charset = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"

function Try-HMAC-SHA256($key, $data) {
    $hmac = New-Object System.Security.Cryptography.HMACSHA256
    $hmac.Key = [System.Text.Encoding]::UTF8.GetBytes($key)
    $hash = $hmac.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($data))
    
    # Method 1: mod 62 of each byte
    $pw = ""
    for ($i = 0; $i -lt 8; $i++) {
        $pw += $charset[$hash[$i] % 62]
    }
    if ($pw -eq $TARGET) { return "mod62-first8" }
    
    # Method 2: use pairs of bytes
    $pw = ""
    for ($i = 0; $i -lt 8; $i++) {
        $val = [uint16]$hash[$i*2] * 256 + [uint16]$hash[$i*2+1]
        $pw += $charset[$val % 62]
    }
    if ($pw -eq $TARGET) { return "pairs-mod62" }
    
    # Method 3: 4 bytes as uint32, mod 62^8, then base62 encode
    # Skip for now - unlikely
    
    return $null
}

# Extended keys including common firmware keys
$keys = @(
    "tozed", "TOZED", "Tozed", "dialog", "Dialog", "DIALOG",
    "admin", "ADMIN", "operator", "OPERATOR", "zlt", "ZLT",
    "s50", "S50", "password", "PASSWORD", "sztozed", "SZTOZED",
    "dialog@123", "Dialog@123", "tozed@123", "Tozed@123",
    "ZLT-S50", "zlt-s50", "ZLT_S50", "zlt_s50",
    "83583000", "44433618", "@l03e1t3", "Tozed@521",
    "dilu1212", "test", "debug", "root",
    "DialogBB", "DialogS50", "dialogbb", "dialogs50",
    $IMEI, $MAC, $MAC_LOWER, $MAC_COLON,
    "DefaultKey", "defaultkey", "secret", "SECRET",
    "TozedSecret", "ZLTSecret", "RouterKey", "FirmwareKey",
    "oper_Password", "admin_Password", "test_Password",
    "Tozed2023", "Tozed2024", "Tozed2025", "ZLT2023", "ZLT2024", "ZLT2025",
    "SZ", "sz", "smartzone", "SMARTZONE"
)

$datas = @(
    $IMEI, $MAC, $MAC_LOWER, $MAC_COLON,
    "$IMEI$MAC", "$IMEI$MAC_LOWER", "$IMEI$MAC_COLON",
    "$MAC$IMEI", "$MAC_LOWER$IMEI", "$MAC_COLON$IMEI",
    "${IMEI}:${MAC}", "${IMEI}-${MAC}", "${IMEI}+${MAC}",
    "${MAC}:${IMEI}", "${MAC}-${IMEI}"
)

Write-Host "Testing HMAC-SHA256..." -ForegroundColor Yellow

$found = $false
foreach ($key in $keys) {
    foreach ($data in $datas) {
        $result = Try-HMAC-SHA256 $key $data
        if ($result) {
            Write-Host "FOUND! Key: '$key', Data: '$data', Method: $result" -ForegroundColor Green
            $found = $true
        }
        # Also try reversed
        $result = Try-HMAC-SHA256 $data $key
        if ($result) {
            Write-Host "FOUND! Key: '$data', Data: '$key', Method: $result" -ForegroundColor Green
            $found = $true
        }
    }
}

# Also try pure SHA256 with the data, then pick bytes by specific offsets
Write-Host "Testing SHA256 with different byte selection..." -ForegroundColor Yellow

foreach ($inp in $datas) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $hash = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($inp))
    
    # Try skipping bytes
    for ($skip = 0; $skip -lt 4; $skip++) {
        for ($step = 1; $step -le 3; $step++) {
            $pw = ""
            for ($i = 0; $i -lt 8; $i++) {
                $idx = $skip + $i * $step
                if ($idx -lt $hash.Length) {
                    $pw += $charset[$hash[$idx] % 62]
                }
            }
            if ($pw -eq $TARGET) {
                Write-Host "FOUND! Input: '$inp', Skip: $skip, Step: $step" -ForegroundColor Green
                $found = $true
            }
        }
    }
}

# Try MD5 with different byte selection
Write-Host "Testing MD5 with different byte selection..." -ForegroundColor Yellow

foreach ($inp in $datas) {
    $md5 = [System.Security.Cryptography.MD5]::Create()
    $hash = $md5.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($inp))
    
    $pw = ""
    for ($i = 0; $i -lt 8; $i++) {
        $pw += $charset[$hash[$i] % 62]
    }
    if ($pw -eq $TARGET) {
        Write-Host "FOUND (MD5)! Input: '$inp'" -ForegroundColor Green
        $found = $true
    }
    
    # reverse hash bytes
    [array]::Reverse($hash)
    $pw = ""
    for ($i = 0; $i -lt 8; $i++) {
        $pw += $charset[$hash[$i] % 62]
    }
    if ($pw -eq $TARGET) {
        Write-Host "FOUND (MD5 rev)! Input: '$inp'" -ForegroundColor Green
        $found = $true
    }
}

if (-not $found) {
    Write-Host "No HMAC/hash match found." -ForegroundColor Red
}
