// Comprehensive brute force to find what produces "dA5nzSYa"
// from IMEI 862624055623767 and MAC D842F7B23A8C

const IMEI = "862624055623767";
const MAC_RAW = "D842F7B23A8C";
const MAC_FORMATTED = "D8:42:F7:B2:3A:8C";
const MAC_LOWER = "d842f7b23a8c";
const MAC_FORMATTED_LOWER = "d8:42:f7:b2:3a:8c";
const TARGET = "dA5nzSYa";

function alphabetChar0(m) {
  // mapping 0: 0-9, A-Z, a-z
  if (m < 10) return 48 + m;
  if (m < 36) return 55 + m;
  return 61 + m;
}

function alphabetChar1(m) {
  // mapping 1: 0-9, a-z, A-Z
  if (m < 10) return 48 + m;
  if (m < 36) return 87 + m;
  return 29 + m;
}

function generateStandard(data, mod, seedStart, charMapper) {
  const len = data.length;
  const out = new Array(8);
  for (let i = 0; i < 8; i++) {
    let seed = seedStart;
    for (let j = 0; j < len; j++) {
      while (seed > 0xffffff) seed = ~seed & 0xffffff;
      const idx = (i + j) % len;
      const product = ((i + 1) * (j + 1)) & 0xff;
      seed = seed + data[idx] * product;
    }
    while (seed > 0xffffff) seed = ~seed & 0xffffff;
    out[i] = charMapper(seed % mod);
  }
  return String.fromCharCode(...out);
}

function toBytes(str) {
  return Array.from(str).map(c => c.charCodeAt(0));
}

// All possible input combinations
const salts = ["", "zlt", "tozed", "dialog", "admin", "s50", "ZLT", "TOZED", "DIALOG", "ADMIN", "S50",
  "dialog@123", "Dialog", "Dialog@123", "SZ", "sz", "smartzone", "SMARTZONE"];

const baseInputs = {
  "IMEI": IMEI,
  "MAC_RAW": MAC_RAW,
  "MAC_FORMATTED": MAC_FORMATTED,
  "MAC_LOWER": MAC_LOWER,
  "MAC_FORMATTED_LOWER": MAC_FORMATTED_LOWER,
  "IMEI_REV": [...IMEI].reverse().join(''),
  "MAC_RAW_REV": [...MAC_RAW].reverse().join(''),
};

// Concatenation combinations
const combos = {};
for (const [k, v] of Object.entries(baseInputs)) {
  combos[k] = v;
}

// IMEI + MAC combos
combos["IMEI+MAC_RAW"] = IMEI + MAC_RAW;
combos["MAC_RAW+IMEI"] = MAC_RAW + IMEI;
combos["IMEI+MAC_LOWER"] = IMEI + MAC_LOWER;
combos["MAC_LOWER+IMEI"] = MAC_LOWER + IMEI;
combos["IMEI+MAC_FORMATTED"] = IMEI + MAC_FORMATTED;
combos["MAC_FORMATTED+IMEI"] = MAC_FORMATTED + IMEI;
combos["IMEI+MAC_FORMATTED_LOWER"] = IMEI + MAC_FORMATTED_LOWER;
combos["MAC_FORMATTED_LOWER+IMEI"] = MAC_FORMATTED_LOWER + IMEI;

// With salts
for (const salt of salts) {
  if (!salt) continue;
  combos[`IMEI+${salt}`] = IMEI + salt;
  combos[`${salt}+IMEI`] = salt + IMEI;
  combos[`MAC_RAW+${salt}`] = MAC_RAW + salt;
  combos[`${salt}+MAC_RAW`] = salt + MAC_RAW;
  combos[`MAC_LOWER+${salt}`] = MAC_LOWER + salt;
  combos[`${salt}+MAC_LOWER`] = salt + MAC_LOWER;
  combos[`IMEI+MAC_RAW+${salt}`] = IMEI + MAC_RAW + salt;
  combos[`${salt}+IMEI+MAC_RAW`] = salt + IMEI + MAC_RAW;
  combos[`IMEI+MAC_LOWER+${salt}`] = IMEI + MAC_LOWER + salt;
  combos[`${salt}+IMEI+MAC_LOWER`] = salt + IMEI + MAC_LOWER;
  combos[`MAC_RAW+IMEI+${salt}`] = MAC_RAW + IMEI + salt;
  combos[`MAC_LOWER+IMEI+${salt}`] = MAC_LOWER + IMEI + salt;
  // reversed IMEI
  combos[`IMEI_REV+${salt}`] = [...IMEI].reverse().join('') + salt;
  combos[`${salt}+IMEI_REV`] = salt + [...IMEI].reverse().join('');
}

// Also try using MAC bytes (raw hex values) instead of ASCII chars of hex string
const macHexBytes = [];
for (let i = 0; i < MAC_RAW.length; i += 2) {
  macHexBytes.push(parseInt(MAC_RAW.slice(i, i + 2), 16));
}
// IMEI ASCII + MAC hex bytes
const imeiBytes = toBytes(IMEI);
const imeiPlusMacHex = [...imeiBytes, ...macHexBytes];
const macHexPlusImei = [...macHexBytes, ...imeiBytes];

console.log("Searching standard algorithm with various inputs...");
console.log("Total input combinations:", Object.keys(combos).length);

let found = false;

const mods = [52, 62];
const seeds = [0, 1, 2, 3, 4, 5];
const mappers = [
  { name: "0-9,A-Z,a-z", fn: alphabetChar0 },
  { name: "0-9,a-z,A-Z", fn: alphabetChar1 }
];

for (const [inputName, inputStr] of Object.entries(combos)) {
  const data = toBytes(inputStr);
  for (const mod of mods) {
    for (const seedVal of seeds) {
      for (const mapper of mappers) {
        const res = generateStandard(data, mod, seedVal, mapper.fn);
        if (res === TARGET) {
          console.log(`FOUND! Input: ${inputName} = "${inputStr}", Mod: ${mod}, Seed: ${seedVal}, Mapper: ${mapper.name}`);
          found = true;
        }
      }
    }
  }
}

// Also try with raw MAC hex bytes
for (const mod of mods) {
  for (const seedVal of seeds) {
    for (const mapper of mappers) {
      let res = generateStandard(imeiPlusMacHex, mod, seedVal, mapper.fn);
      if (res === TARGET) {
        console.log(`FOUND! Input: IMEI_ASCII+MAC_HEX_BYTES, Mod: ${mod}, Seed: ${seedVal}, Mapper: ${mapper.name}`);
        found = true;
      }
      res = generateStandard(macHexPlusImei, mod, seedVal, mapper.fn);
      if (res === TARGET) {
        console.log(`FOUND! Input: MAC_HEX_BYTES+IMEI_ASCII, Mod: ${mod}, Seed: ${seedVal}, Mapper: ${mapper.name}`);
        found = true;
      }
      res = generateStandard(macHexBytes, mod, seedVal, mapper.fn);
      if (res === TARGET) {
        console.log(`FOUND! Input: MAC_HEX_BYTES_ONLY, Mod: ${mod}, Seed: ${seedVal}, Mapper: ${mapper.name}`);
        found = true;
      }
    }
  }
}

// Try XOR variant for product
function generateXor(data, mod, seedStart, charMapper) {
  const len = data.length;
  const out = new Array(8);
  for (let i = 0; i < 8; i++) {
    let seed = seedStart;
    for (let j = 0; j < len; j++) {
      while (seed > 0xffffff) seed = ~seed & 0xffffff;
      const idx = (i + j) % len;
      const product = ((i + 1) ^ (j + 1)) & 0xff;
      seed = seed + data[idx] * product;
    }
    while (seed > 0xffffff) seed = ~seed & 0xffffff;
    out[i] = charMapper(seed % mod);
  }
  return String.fromCharCode(...out);
}

// Try with just IMEI and MAC using XOR variant
for (const [inputName, inputStr] of Object.entries(baseInputs)) {
  const data = toBytes(inputStr);
  for (const mod of mods) {
    for (const seedVal of seeds) {
      for (const mapper of mappers) {
        const res = generateXor(data, mod, seedVal, mapper.fn);
        if (res === TARGET) {
          console.log(`FOUND (XOR)! Input: ${inputName}, Mod: ${mod}, Seed: ${seedVal}, Mapper: ${mapper.name}`);
          found = true;
        }
      }
    }
  }
}

// Try variant where product = (j + 1) only (no i+1)
function generateJonly(data, mod, seedStart, charMapper) {
  const len = data.length;
  const out = new Array(8);
  for (let i = 0; i < 8; i++) {
    let seed = seedStart;
    for (let j = 0; j < len; j++) {
      while (seed > 0xffffff) seed = ~seed & 0xffffff;
      const idx = (i + j) % len;
      const product = (j + 1) & 0xff;
      seed = seed + data[idx] * product;
    }
    while (seed > 0xffffff) seed = ~seed & 0xffffff;
    out[i] = charMapper(seed % mod);
  }
  return String.fromCharCode(...out);
}

for (const [inputName, inputStr] of Object.entries(baseInputs)) {
  const data = toBytes(inputStr);
  for (const mod of mods) {
    for (const seedVal of seeds) {
      for (const mapper of mappers) {
        const res = generateJonly(data, mod, seedVal, mapper.fn);
        if (res === TARGET) {
          console.log(`FOUND (j-only)! Input: ${inputName}, Mod: ${mod}, Seed: ${seedVal}, Mapper: ${mapper.name}`);
          found = true;
        }
      }
    }
  }
}

// Try variant with no inversion loop, just mask at end
function generateNoInvert(data, mod, seedStart, charMapper) {
  const len = data.length;
  const out = new Array(8);
  for (let i = 0; i < 8; i++) {
    let seed = seedStart;
    for (let j = 0; j < len; j++) {
      const idx = (i + j) % len;
      const product = ((i + 1) * (j + 1)) & 0xff;
      seed = (seed + data[idx] * product) & 0xffffff;
    }
    out[i] = charMapper(seed % mod);
  }
  return String.fromCharCode(...out);
}

for (const [inputName, inputStr] of Object.entries(baseInputs)) {
  const data = toBytes(inputStr);
  for (const mod of mods) {
    for (const seedVal of seeds) {
      for (const mapper of mappers) {
        const res = generateNoInvert(data, mod, seedVal, mapper.fn);
        if (res === TARGET) {
          console.log(`FOUND (noInvert)! Input: ${inputName}, Mod: ${mod}, Seed: ${seedVal}, Mapper: ${mapper.name}`);
          found = true;
        }
      }
    }
  }
}

// Try variant: inversion at end only
function generateInvertEnd(data, mod, seedStart, charMapper) {
  const len = data.length;
  const out = new Array(8);
  for (let i = 0; i < 8; i++) {
    let seed = seedStart;
    for (let j = 0; j < len; j++) {
      const idx = (i + j) % len;
      const product = ((i + 1) * (j + 1)) & 0xff;
      seed = (seed + data[idx] * product) & 0xffffff;
    }
    seed = (~seed) & 0xffffff;
    out[i] = charMapper(seed % mod);
  }
  return String.fromCharCode(...out);
}

for (const [inputName, inputStr] of Object.entries(baseInputs)) {
  const data = toBytes(inputStr);
  for (const mod of mods) {
    for (const seedVal of seeds) {
      for (const mapper of mappers) {
        const res = generateInvertEnd(data, mod, seedVal, mapper.fn);
        if (res === TARGET) {
          console.log(`FOUND (invertEnd)! Input: ${inputName}, Mod: ${mod}, Seed: ${seedVal}, Mapper: ${mapper.name}`);
          found = true;
        }
      }
    }
  }
}

// Try IMEI digits as integer values instead of ASCII
const imeiDigits = Array.from(IMEI).map(c => parseInt(c));
for (const mod of mods) {
  for (const seedVal of seeds) {
    for (const mapper of mappers) {
      let res = generateStandard(imeiDigits, mod, seedVal, mapper.fn);
      if (res === TARGET) {
        console.log(`FOUND! Input: IMEI_DIGITS, Mod: ${mod}, Seed: ${seedVal}, Mapper: ${mapper.name}`);
        found = true;
      }
    }
  }
}

// Try IMEI last 8 digits
const imeiLast8 = IMEI.slice(7, 15);
const imeiLast8Bytes = toBytes(imeiLast8);
for (const mod of mods) {
  for (const seedVal of seeds) {
    for (const mapper of mappers) {
      let res = generateStandard(imeiLast8Bytes, mod, seedVal, mapper.fn);
      if (res === TARGET) {
        console.log(`FOUND! Input: IMEI_LAST8="${imeiLast8}", Mod: ${mod}, Seed: ${seedVal}, Mapper: ${mapper.name}`);
        found = true;
      }
    }
  }
}

// Try IMEI first 8 digits
const imeiFirst8 = IMEI.slice(0, 8);
const imeiFirst8Bytes = toBytes(imeiFirst8);
for (const mod of mods) {
  for (const seedVal of seeds) {
    for (const mapper of mappers) {
      let res = generateStandard(imeiFirst8Bytes, mod, seedVal, mapper.fn);
      if (res === TARGET) {
        console.log(`FOUND! Input: IMEI_FIRST8="${imeiFirst8}", Mod: ${mod}, Seed: ${seedVal}, Mapper: ${mapper.name}`);
        found = true;
      }
    }
  }
}

// Try with XOR between IMEI and MAC bytes
const xorBytes = [];
for (let i = 0; i < Math.max(imeiBytes.length, macHexBytes.length); i++) {
  const a = imeiBytes[i % imeiBytes.length];
  const b = macHexBytes[i % macHexBytes.length];
  xorBytes.push(a ^ b);
}

for (const mod of mods) {
  for (const seedVal of seeds) {
    for (const mapper of mappers) {
      let res = generateStandard(xorBytes, mod, seedVal, mapper.fn);
      if (res === TARGET) {
        console.log(`FOUND! Input: IMEI_XOR_MAC, Mod: ${mod}, Seed: ${seedVal}, Mapper: ${mapper.name}`);
        found = true;
      }
    }
  }
}

if (!found) {
  console.log("\nNo match found with standard approaches.");
  console.log("\nLet me check what the current algorithm produces:");
  console.log("IMEI mod 52:", generateStandard(toBytes(IMEI), 52, 1, alphabetChar0));
  console.log("IMEI mod 62:", generateStandard(toBytes(IMEI), 62, 1, alphabetChar0));
  console.log("IMEI+MAC_RAW mod 62:", generateStandard(toBytes(IMEI + MAC_RAW), 62, 1, alphabetChar0));
  console.log("IMEI+MAC_LOWER mod 62:", generateStandard(toBytes(IMEI + MAC_LOWER), 62, 1, alphabetChar0));
  console.log("IMEI+MAC_FORMATTED mod 62:", generateStandard(toBytes(IMEI + MAC_FORMATTED), 62, 1, alphabetChar0));
  console.log("MAC_FORMATTED+IMEI mod 62:", generateStandard(toBytes(MAC_FORMATTED + IMEI), 62, 1, alphabetChar0));
  
  // Let's also try using the MAC formatted with colons as bytes for user pass style but combined with IMEI
  const macFormattedBytes = toBytes(MAC_FORMATTED);
  const combinedFormatted = [...imeiBytes, ...macFormattedBytes];
  console.log("IMEI_bytes+MAC_formatted_bytes mod 62:", generateStandard(combinedFormatted, 62, 1, alphabetChar0));
  
  console.log("\nTarget:", TARGET);
}
