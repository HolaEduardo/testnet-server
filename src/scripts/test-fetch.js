const crypto = require("crypto");

function generateSalt() {
  return "0x" + crypto.randomBytes(32).toString("hex");
}

const salt = generateSalt();
console.log(salt);