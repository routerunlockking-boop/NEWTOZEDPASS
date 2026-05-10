# Test: What does IMEI + MAC formatted colon lowercase produce?
$IMEI = "862624055623767"
$MAC = "D842F7B23A8C"

# Format MAC as d8:42:f7:b2:3a:8c
$macPairs = @()
for ($i = 0; $i -lt $MAC.Length; $i += 2) {
    $macPairs += $MAC.Substring($i, 2)
}
$macFormatted = ($macPairs -join ":").ToLower()
$combined = $IMEI + $macFormatted

Write-Host "Combined input: '$combined'" -ForegroundColor Cyan
Write-Host "Length: $($combined.Length)"

function Get-Char0([int]$m) {
    if ($m -lt 10) { return [char](48 + $m) }
    if ($m -lt 36) { return [char](55 + $m) }
    return [char](61 + $m)
}

function Gen($dataStr, $mod, $seedStart) {
    $data = [System.Text.Encoding]::ASCII.GetBytes($dataStr)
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

$result = Gen $combined 52 1
Write-Host "IMEI+MAC_colon_lower (mod 52, seed 1, no filter): $result"

$TARGET = "dA5nzSYa"
Write-Host "Target: $TARGET"
Write-Host "Match: $($result -eq $TARGET)"
